import Foundation
import Testing
@testable import CodexDuo

@MainActor
func temporaryProfile(_ test: @MainActor (Profile) async throws -> Void) async throws {
    // Use a short path, like the real profile. Never touch the developer's home.
    let url = URL(fileURLWithPath: "/private/tmp/duo-" + UUID().uuidString.prefix(8) + " 中文")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false,
                                            attributes: [.posixPermissions: 0o700])
    defer { try? FileManager.default.removeItem(at: url) }
    try await test(Profile(user: url))
}

@Suite @MainActor
struct ProfileTests {
    @Test func createsAndReusesPrivateProfile() async throws {
        try await temporaryProfile { p in
            let fm = FileManager.default
            try await p.withLaunchLock {
                for url in [p.root, p.home, p.data] {
                    let mode = try fm.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
                    #expect(mode == 0o700)
                }
                #expect(!fm.fileExists(atPath: p.primaryHome.path))
                #expect(!fm.fileExists(atPath: p.home.appendingPathComponent("auth.json").path))
                #expect(p.environment == [
                    "CODEX_HOME": p.home.path, "CODEX_SQLITE_HOME": p.home.path,
                    "CODEX_ELECTRON_USER_DATA_PATH": p.data.path, "CODEX_SPARKLE_ENABLED": "false"
                ])
                #expect(p.arguments == ["--user-data-dir=" + p.data.path])
                try "model = \"example\"\n".write(to: p.config, atomically: true, encoding: .utf8)
            }
            try await p.withLaunchLock {
                let current = try readConfig(p.config)
                #expect(current == "model = \"example\"\n")
            }
        }
    }

    @Test func concurrentStartsDoNotRace() async throws {
        try await temporaryProfile { p in
            try await p.withLaunchLock {
                do {
                    try await p.withLaunchLock { _ = Issue.record("Acquired a second lock") }
                    Issue.record("Expected lock contention")
                } catch is DuoError {}
            }
        }
    }

    @Test func unknownDirectoryIsUntouched() async throws {
        try await temporaryProfile { p in
            let fm = FileManager.default
            try fm.createDirectory(at: p.root, withIntermediateDirectories: false,
                                   attributes: [.posixPermissions: 0o755])
            await #expect(throws: DuoError.self) { try await p.withLaunchLock {} }
            #expect(try fm.contentsOfDirectory(atPath: p.root.path).isEmpty)
            #expect(try fm.attributesOfItem(atPath: p.root.path)[.posixPermissions] as? Int == 0o755)
        }
    }

    @Test func linksCannotRedirectCredentialsOrState() async throws {
        try await temporaryProfile { p in
            let fm = FileManager.default
            try await p.withLaunchLock {}
            for file in ["auth.json", "config.toml", "state_5.sqlite", "sessions"] {
                let link = p.home.appendingPathComponent(file)
                try fm.createSymbolicLink(at: link, withDestinationURL: p.primaryHome.appendingPathComponent(file))
                #expect(throws: DuoError.self) { try p.checkFiles() }
                try fm.removeItem(at: link)
            }
            let original = p.user.appendingPathComponent("private")
            try "fake".write(to: original, atomically: true, encoding: .utf8)
            try fm.linkItem(at: original, to: p.config)
            #expect(throws: DuoError.self) { try p.checkFiles() }
        }
    }

    @Test func rootAndNestedLinksAreRejected() async throws {
        try await temporaryProfile { p in
            let fm = FileManager.default
            try fm.createDirectory(at: p.primaryHome, withIntermediateDirectories: false)
            try fm.createSymbolicLink(at: p.root, withDestinationURL: p.primaryHome)
            await #expect(throws: DuoError.self) { try await p.withLaunchLock {} }
            try fm.removeItem(at: p.root)
            try await p.withLaunchLock {}
            try fm.removeItem(at: p.data)
            try fm.createSymbolicLink(at: p.data, withDestinationURL: p.primaryHome)
            await #expect(throws: DuoError.self) { try await p.withLaunchLock {} }
            #expect(try fm.contentsOfDirectory(atPath: p.primaryHome.path).isEmpty)
        }
    }

    @Test func rejectsInheritedOverlapAndLongSocketPaths() throws {
        let p = Profile(user: URL(fileURLWithPath: "/Users/test"))
        for key in ["CODEX_HOME", "CODEX_SQLITE_HOME", "CODEX_ELECTRON_USER_DATA_PATH"] {
            #expect(throws: DuoError.self) { try p.checkLocations(environment: [key: p.home.path]) }
        }
        #expect(!Profile.overlap(p.primaryHome.path, p.root.path))
        #expect(Profile.overlap(p.data.path, p.root.path))
        let long = Profile(user: URL(fileURLWithPath: "/Users/" + String(repeating: "名", count: 40)))
        #expect(throws: DuoError.self) { try long.checkLocations(environment: [:]) }
    }

    @Test func databaseOverridesAreRejected() throws {
        try Profile.checkDatabaseSetting("# sqlite_home = '/tmp/foo'\nname = 'sqlite_home'")
        for setting in ["sqlite_home='/tmp'", "'sqlite_home' = '/tmp'", "\"sqlite\\u005Fhome\" = '/tmp'"] {
            #expect(throws: DuoError.self) { try Profile.checkDatabaseSetting(setting) }
        }
    }

    @Test func matchesOnlyWholeLockIdentifiers() {
        #expect(Profile.lockPID("my-mac.local-123") == 123)
        for lock in ["", "-1", "nohost", "test-0", "host-+21", "host-123oops", "/path-87", "a-999999999999999"] {
            #expect(Profile.lockPID(lock) == nil)
        }
    }

    @Test func otherSignaturesAreRejected() {
        #expect(!Client.signedByOpenAI(URL(fileURLWithPath: "/System/Applications/Calculator.app")))
    }
}
