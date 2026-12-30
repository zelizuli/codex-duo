import AppKit
import Security

struct Client {
    static let bundleID = "com.openai.codex"
    let url: URL
    let version: String

    @MainActor
    static func find() throws -> Client {
        let workspace = NSWorkspace.shared
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .compactMap(\.bundleURL)
        let standard = ["/Applications", FileManager.default.homeDirectoryForCurrentUser.path + "/Applications"]
            .flatMap { base in ["ChatGPT.app", "Codex.app"].map { URL(fileURLWithPath: base + "/" + $0) } }
        let urls = running + standard + workspace.urlsForApplications(withBundleIdentifier: bundleID)
        var seen = Set<String>()
        var match: Client?
        for url in urls.map({ $0.resolvingSymlinksInPath() }) where seen.insert(url.path).inserted {
            if let bundle = Bundle(url: url), bundle.bundleIdentifier == bundleID,
               signedByOpenAI(url) {
                guard match == nil else {
                    throw DuoError("Multiple signed Codex clients found. Keep one installation in Applications.",
                                   "检测到多份已签名的 Codex 客户端，请确认“应用程序”中只保留一份。")
                }
                match = Client(url: url, version: bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")
            }
        }
        if let match { return match }
        throw DuoError(
            "Install the official ChatGPT desktop app with Codex in Applications. Its OpenAI signature must be valid.",
            "请将含 Codex 的官方 ChatGPT 客户端安装到“应用程序”，并检查 OpenAI 签名。"
        )
    }

    static func signedByOpenAI(_ url: URL) -> Bool {
        let rule = """
        identifier "com.openai.codex" and anchor apple generic and
        certificate 1[field.1.2.840.113635.100.6.2.6] exists and
        certificate leaf[field.1.2.840.113635.100.6.1.13] exists and
        certificate leaf[subject.OU] = "2DC432GLL2"
        """
        var code: SecStaticCode?
        var requirement: SecRequirement?
        let flags = SecCSFlags()
        guard SecStaticCodeCreateWithPath(url as CFURL, flags, &code) == errSecSuccess,
              let code,
              SecRequirementCreateWithString(rule as CFString, flags, &requirement) == errSecSuccess,
              let requirement else { return false }
        return SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
    }
}

extension Profile {
    static func lockPID(_ destination: String) -> pid_t? {
        guard !destination.contains("/"), let hyphen = destination.lastIndex(of: "-"),
              hyphen > destination.startIndex else { return nil }
        let tail = destination[destination.index(after: hyphen)...]
        guard tail.allSatisfy(\.isNumber), let number = pid_t(tail), number > 1 else { return nil }
        return number
    }

    func owner(of directory: URL) -> pid_t? {
        let lock = directory.appendingPathComponent("SingletonLock")
        guard let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: lock.path)
        else { return nil }
        return Self.lockPID(destination)
    }

    @MainActor
    func instance(in directory: URL) -> NSRunningApplication? {
        guard let pid = owner(of: directory), let app = NSRunningApplication(processIdentifier: pid),
              !app.isTerminated, app.bundleIdentifier == Client.bundleID else { return nil }
        return app
    }
}

@MainActor
struct Launcher {
    let profile: Profile
    let client: Client

    func launch() async throws -> pid_t {
        try await profile.withLaunchLock {
            let primary = profile.instance(in: profile.primaryData)
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: Client.bundleID)
            if let current = profile.instance(in: profile.data) {
                guard current.processIdentifier != profile.owner(of: profile.primaryData),
                      current.bundleURL?.resolvingSymlinksInPath().path == client.url.path else {
                    throw DuoError("The second profile has an unexpected owner.", "第二实例的目录锁指向了其他客户端。")
                }
                return try activate(current)
            }

            let previous = Set(running.map(\.processIdentifier))
            guard previous.allSatisfy({ $0 == primary?.processIdentifier }) else {
                throw DuoError("An open Codex window could not be matched to a profile. Wait for startup and retry.",
                               "有客户端进程无法匹配到已知目录。请等待它启动完成后再试。")
            }
            Sharing(profile: profile).reviewIfNeeded()
            try profile.checkFiles()
            guard profile.instance(in: profile.data) == nil else {
                throw DuoError("The second instance started during review. Open the launcher again.",
                               "检查期间第二实例已启动，请重新打开启动器。")
            }
            let options = NSWorkspace.OpenConfiguration()
            options.createsNewApplicationInstance = true
            options.activates = true
            options.environment = profile.environment
            options.arguments = profile.arguments
            options.promptsUserIfNeeded = false
            let launched = try await NSWorkspace.shared.openApplication(at: client.url, configuration: options)
            let pid = launched.processIdentifier
            guard !previous.contains(pid), launched.bundleIdentifier == Client.bundleID else {
                throw DuoError("macOS did not create a new instance.", "macOS 没有创建新的客户端进程。")
            }

            // Observe the actual profile lock. A successful Launch Services
            // reply alone does not prove that the new client stayed alive.
            for _ in 0..<150 {
                if launched.isTerminated { break }
                if profile.owner(of: profile.data) == pid, profile.owner(of: profile.primaryData) != pid {
                    try await Task.sleep(for: .milliseconds(600))
                    if !launched.isTerminated, profile.owner(of: profile.data) == pid {
                        return pid
                    }
                }
                try await Task.sleep(for: .milliseconds(200))
            }
            throw DuoError(
                "Could not verify the second profile lock. Check the desktop app version and close any unexpected window before signing in.",
                "未能验证第二实例的独立目录锁。请检查客户端版本，登录前先关闭来源不明的窗口。"
            )
        }
    }

    func activate(_ app: NSRunningApplication) throws -> pid_t {
        if app.isHidden { app.unhide() }
        if !app.isActive {
            NSApp.yieldActivation(to: app)
            guard app.activate(from: .current, options: [.activateAllWindows]) else {
                throw DuoError("Select the requested profile's window in the Dock.", "请在程序坞中选取对应实例的窗口。")
            }
        }
        return app.processIdentifier
    }
}
