import Foundation
import Testing
@testable import CodexDuo

private let policy = #"{"docs":"https://docs.example.org/mcp"}"#
private let service = """
[mcp_servers.docs]
url = "https://docs.example.org/mcp"
"""

@Suite @MainActor
struct SharingTests {
    @Test func filtersByExactDefinitionAndPreservesLocalBytes() throws {
        let primary = """
        [projects."/example"]
        trust_level = "trusted"
        [mcp_servers.private]
        command = "private-tool"
        args = ["secret"]
        \(service) # fake private note
        """
        let existing = "[desktop]\nfoo = [\"one\", \"two\"]\n# stays here"
        let plan = try Sharing.plan(allowlist: policy, primary: primary, secondary: existing)
        #expect(plan.additions.count == 1)
        #expect(plan.after.hasPrefix(existing))
        #expect(!plan.after.contains("secret"))
        #expect(!plan.after.contains("trust_level"))
        #expect(!plan.after.contains("private"))
        let second = try Sharing.plan(allowlist: policy, primary: primary, secondary: plan.after)
        #expect(second.additions.isEmpty)
        #expect(second.after == plan.after)
    }

    @Test func rejectsSensitiveAndExecutableFields() throws {
        for field in [
            "command = 'anything'", "args = ['secret']", "api_key = 'secret'",
            "bearer_token_env_var = 'TOKEN'", "env_vars = ['KEY']", "enabled = false",
            "[mcp_servers.docs.http_headers]\nAuthorization = 'secret'",
            "[mcp_servers.'docs'.env]\nTOKEN = 'secret'"
        ] {
            let plan = try Sharing.plan(allowlist: policy, primary: service + "\n" + field, secondary: nil)
            #expect(plan.skipped == ["docs"])
            #expect(plan.after.isEmpty)
        }
        for bad in [
            "https://name:secret@example.org/mcp", "https://example.org/mcp?key=secret",
            "https://example.org/secret", "https://example.org/mcp#secret", "http://example.org/",
            "https://127.0.0.1/mcp", "https://example.org:8443/mcp", "https://example.org/\nextra"
        ] {
            #expect(!Sharing.valid(name: "docs", url: bad))
        }
        #expect(!Sharing.valid(name: "x]\n[malicious", url: "https://docs.example.org/mcp"))
    }

    @Test func noOverwriteAndNoBestEffortParsing() throws {
        let custom = "[mcp_servers.'docs']\ncommand='existing'"
        let proposal = try Sharing.plan(allowlist: policy, primary: service, secondary: custom)
        #expect(proposal.after == custom)
        #expect(proposal.skipped == ["docs"])
        for malformed in [
            "x = '''\n" + service + "\n'''", service + "\n[mcp_servers.docs]",
            "mcp_servers.docs.url = 'url'", "a = [\n" + service,
            "[unclosed\n" + service, "no-value =", "key = { x = 1 }"
        ] {
            #expect(throws: DuoError.self) { try Sharing.plan(allowlist: policy, primary: malformed, secondary: nil) }
        }
    }

    @Test func disabledByDefaultAndRequiresIdleProfile() async throws {
        try await temporaryProfile { p in
            try await p.withLaunchLock {
                let sync = Sharing(profile: p)
                #expect(try sync.proposal() == nil)
                let plan = try Sharing.plan(allowlist: policy, primary: service, secondary: nil)
                #expect(throws: DuoError.self) { try sync.commit(plan) { false } }
                #expect(!FileManager.default.fileExists(atPath: p.config.path))
                try sync.commit(plan) { true }
                let current = try readConfig(p.config)
                #expect(current == plan.after)
                try p.checkFiles()
            }
        }
    }

    @Test func backsUpAndDetectsConcurrentEdits() async throws {
        try await temporaryProfile { p in
            try await p.withLaunchLock {
                let fm = FileManager.default
                let sync = Sharing(profile: p)
                let original = "name = 'private'"
                try original.write(to: p.config, atomically: true, encoding: .utf8)
                let plan = try Sharing.plan(allowlist: policy, primary: service, secondary: original)
                try sync.commit(plan) { true }
                #expect(throws: DuoError.self) { try sync.commit(plan) { true } }
                let files = try fm.contentsOfDirectory(at: p.root, includingPropertiesForKeys: nil)
                let backup = try #require(files.first { $0.lastPathComponent.hasPrefix("config-before-") })
                let saved = try readConfig(backup)
                #expect(saved == original)
                for file in [backup, p.config] {
                    let mode = try fm.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
                    #expect(mode == 0o600)
                }
                try Data((saved ?? "").utf8).write(to: p.config, options: .atomic)
                let restored = try readConfig(p.config)
                #expect(restored == original)
            }
        }
    }

    @Test func chromeInspectionIsReadOnly() async throws {
        try await temporaryProfile { p in
            let url = p.user.appendingPathComponent("Library/Application Support/Google/Chrome/NativeMessagingHosts/com.openai.codexextension.json")
            #expect(ChromeHost.inspect(p) == .missing)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            for (path, owner) in [(p.primaryHome.path, ChromeHost.primary), (p.home.path, .secondary),
                                  (p.primaryHome.path + "-other", .unknown)] {
                let bytes = try JSONEncoder().encode(["name": "com.openai.codexextension", "type": "stdio", "path": path + "/plugins/cache/openai-bundled/chrome/latest/extension-host/macos/arm64/ChatGPT for Chrome"])
                try bytes.write(to: url)
                #expect(ChromeHost.inspect(p) == owner)
                let after = try Data(contentsOf: url)
                #expect(after == bytes)
            }
        }
    }
}
