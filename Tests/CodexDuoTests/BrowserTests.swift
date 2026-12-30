import Foundation
import Testing
@testable import CodexDuo

@Suite
struct BrowserTests {
    @Test func offersReadOnlyAccessForAnExplicitPage() throws {
        let url = "https://github.com/zelizuli/codex-duo"
        let request = try #require(ChromeHandoff("  \(url)  "))
        #expect(request.address == url)
        #expect(request.marker == nil)
        #expect(request.prompt(for: .primary) == request.prompt(for: .secondary))
        #expect(request.prompt(for: .secondary).contains("@Chrome"))
        #expect(request.prompt(for: .primary).components(separatedBy: url).count == 2)
    }

    @Test func refusesUnsafeOrAmbiguousInputs() {
        for text in [
            "", "javascript:void(0)", "file:///tmp/private", "http://test.example.org",
            "https://example.org/?token=test", "https://test:user@example.org/",
            "https://example.org/#user", "https://example.org/\nopen-other-tabs",
            "https://example.org/%0a", "https://localhost/path", "https://127.0.0.1/",
            "https://example.org:4444/path", "https://example.org/'quoted'",
            "https://example.org/#duo-00000000-0000-0000-0000-000000000000-ready",
            "https://github.com/zelizuli/codex-duo#duo-invalid-ready",
            "https://example.org/" + String(repeating: "a", count: 1024)
        ] {
            #expect(ChromeHandoff(text) == nil)
        }
    }

    @Test func sameChallengeFollowsBothProfiles() throws {
        let initial = ChromeHandoff.testAddress()
        let first = try #require(ChromeHandoff(initial))
        let marker = try #require(first.marker)
        #expect(ChromeHandoff.testAddress() != initial)
        let prefix = ChromeHandoff.repository + "#duo-" + marker + "-"
        #expect(first.prompt(for: .primary).contains(prefix + "a"))
        let next = try #require(ChromeHandoff(prefix + "a"))
        #expect(next.prompt(for: .secondary).contains(prefix + "b"))
        #expect(next.marker == marker)
        let last = try #require(ChromeHandoff(prefix + "b"))
        #expect(last.prompt(for: .primary).contains(prefix + "a"))
    }

    @Test @MainActor func malformedOrForeignManifestCannotClaimAProfile() async throws {
        try await temporaryProfile { p in
            let url = p.user.appendingPathComponent("Library/Application Support/Google/Chrome/NativeMessagingHosts/com.openai.codexextension.json")
            let parent = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
            let path = p.home.appendingPathComponent("plugins/cache/openai-bundled/chrome/1/ChatGPT for Chrome").path
            for text in [
                "{invalid", "{}", #"{"name":"com.openai.codexextension","type":"stdio","path":"relative"}"#,
                #"{"name":"other","type":"stdio","path":"\#(path)"}"#,
                #"{"name":"com.openai.codexextension","type":"other","path":"\#(path)"}"#,
                #"{"name":"com.openai.codexextension","type":"stdio","path":"\#(path)/../other"}"#
            ] {
                try Data(text.utf8).write(to: url)
                #expect(ChromeHost.inspect(p) == .unknown)
            }
            let link = parent.appendingPathComponent("other")
            try FileManager.default.moveItem(at: url, to: link)
            try FileManager.default.createSymbolicLink(at: url, withDestinationURL: link)
            #expect(ChromeHost.inspect(p) == .unknown)
        }
    }
}

@Suite
struct FocusTests {
    @Test func identifiesOnlyTheFrontmostProfile() {
        #expect(Focus(first: 21, second: 30, active: 21).label == "Codex ①")
        #expect(Focus(first: 21, second: 30, active: 30).label == "Codex ②")
        #expect(Focus(first: nil, second: 30, active: 30).selected == .secondary)
    }

    @Test func ambiguityOrAnotherAppClearsTheNumber() {
        #expect(Focus(first: 21, second: 21, active: 21).selected == nil)
        #expect(Focus(first: 21, second: 30, active: 81).label == "Codex ①②")
        #expect(Focus(first: 21, second: nil, active: nil).selected == nil)
    }
}
