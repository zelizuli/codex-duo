import Darwin
import Foundation

func localized(_ english: String, _ chinese: String) -> String {
    Locale.preferredLanguages.first?.hasPrefix("zh") == true ? chinese : english
}

struct DuoError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
    init(_ english: String, _ chinese: String) {
        message = localized(english, chinese)
    }
}

struct Profile {
    let user: URL

    init(user: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.user = user.resolvingSymlinksInPath()
    }

    var root: URL { user.appendingPathComponent(".codex-b") }
    var home: URL { root.appendingPathComponent("home") }
    var data: URL { root.appendingPathComponent("data") }
    var primaryHome: URL { user.appendingPathComponent(".codex") }
    var primaryData: URL { user.appendingPathComponent("Library/Application Support/Codex") }
    var config: URL { home.appendingPathComponent("config.toml") }

    var environment: [String: String] {
        [
            "CODEX_HOME": home.path,
            "CODEX_SQLITE_HOME": home.path,
            "CODEX_ELECTRON_USER_DATA_PATH": data.path,
            "CODEX_SPARKLE_ENABLED": "false"
        ]
    }

    var arguments: [String] { ["--user-data-dir=\(data.path)"] }

    // A lock on the directory serializes even two different copies of the launcher.
    // The kernel releases it on exit. Chromium owns its own SingletonLock.
    @MainActor
    func withLaunchLock<T>(_ action: @MainActor () async throws -> T) async throws -> T {
        try checkLocations()
        let (fd, created) = try openPrivateDirectory(root)
        defer { close(fd) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            throw DuoError("Another launch is in progress. Try again shortly.", "另一次启动正在进行，请稍后重试。")
        }
        let marker = root.appendingPathComponent(".codex-duo-v1")
        let signature = "Codex Duo profile v1\n"
        if created {
            try Data(signature.utf8).write(to: marker, options: .withoutOverwriting)
        } else if try readConfig(marker) != signature {
            throw DuoError("An unrecognized ~/.codex-b already exists. No changes made.",
                           "已有 ~/.codex-b 目录，无法确认来源，已保持原样。")
        }
        for url in [home, data] {
            close(try openPrivateDirectory(url).0)
        }
        try checkFiles()
        return try await action()
    }

    func checkLocations(environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        let socket = home.appendingPathComponent("app-server-control/app-server-control.sock")
        guard socket.path.utf8.count < MemoryLayout.size(ofValue: sockaddr_un().sun_path) else {
            throw DuoError("The home path is too long for the Codex socket.", "用户目录路径过长，无法创建 Codex 通信套接字。")
        }
        let base = root.path
        let inherited = ["CODEX_HOME", "CODEX_SQLITE_HOME", "CODEX_ELECTRON_USER_DATA_PATH"]
            .compactMap { environment[$0] }.filter { !$0.isEmpty }.map { URL(fileURLWithPath: $0) }
        for url in [primaryHome, primaryData] + inherited {
            let path = url.resolvingSymlinksInPath().path
            guard !Self.overlap(path, base) else { throw unsafePath(root) }
            if let link = try? FileManager.default.destinationOfSymbolicLink(atPath: url.path) {
                let target = URL(fileURLWithPath: link, relativeTo: url.deletingLastPathComponent())
                guard !Self.overlap(target.standardizedFileURL.path, base) else { throw unsafePath(root) }
            }
        }
    }

    static func overlap(_ a: String, _ b: String) -> Bool {
        let a = a.lowercased(), b = b.lowercased()
        return a == b || a.hasPrefix(b + "/") || b.hasPrefix(a + "/")
    }

    private func openPrivateDirectory(_ url: URL) throws -> (Int32, Bool) {
        let created = mkdir(url.path, 0o700) == 0
        guard created || errno == EEXIST else { throw unsafePath(url) }
        let descriptor = open(url.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard descriptor >= 0 else { throw unsafePath(url) }
        var info = stat()
        guard fstat(descriptor, &info) == 0, info.st_uid == geteuid(),
              info.st_mode & 0o777 == 0o700 else {
            close(descriptor)
            throw unsafePath(url)
        }
        return (descriptor, created)
    }

    // Only inspect metadata for credentials and databases. Chromium's own
    // SingletonLock and SingletonSocket are expected to be symbolic links.
    func checkFiles() throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: home.path)
        let databases = files.filter { $0.contains(".sqlite") }
        for name in databases + ["auth.json", ".credentials.json", "config.toml", ".codex-global-state.json"] {
            try checkEntry(home.appendingPathComponent(name))
        }
        for name in ["sessions", "archived_sessions", "sqlite", "log", "app-server-control"] {
            try checkEntry(home.appendingPathComponent(name), directory: true)
        }
        for name in ["Cookies", "Preferences", "Local State"] {
            try checkEntry(data.appendingPathComponent(name))
        }
        for name in ["Local Storage", "Session Storage", "IndexedDB", "Network", "Default"] {
            try checkEntry(data.appendingPathComponent(name), directory: true)
        }
        if let text = try readConfig(config) {
            try Self.checkDatabaseSetting(text)
        }
    }

    static func checkDatabaseSetting(_ text: String) throws {
        // sqlite_home takes precedence over CODEX_SQLITE_HOME. Be conservative
        // about quoted keys, including escaped TOML key names.
        for line in text.split(whereSeparator: \.isNewline) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("#") { continue }
            let key = trimmed.prefix { $0 != "=" && $0 != "#" }
            if key.contains("sqlite_home") || key.contains("\\u") || key.contains("\\U") {
                throw DuoError(
                    "Remove the database override or escaped key from ~/.codex-b/home/config.toml before starting.",
                    "请先移除 ~/.codex-b/home/config.toml 中的数据库重定向或转义键名。"
                )
            }
        }
    }
}

func unsafePath(_ url: URL) -> DuoError {
    DuoError("Check the owner, permissions and links at \(url.path).", "请检查 \(url.path) 的所有者、权限和链接。")
}

func checkEntry(_ url: URL, directory: Bool = false) throws {
    var info = stat()
    if lstat(url.path, &info) != 0 {
        if errno == ENOENT { return }
        throw unsafePath(url)
    }
    let kind = info.st_mode & S_IFMT
    guard info.st_uid == geteuid(),
          directory ? kind == S_IFDIR : (kind == S_IFREG && info.st_nlink == 1)
    else { throw unsafePath(url) }
}

func readConfig(_ url: URL) throws -> String? {
    let fd = open(url.path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
    if fd < 0 && errno == ENOENT { return nil }
    guard fd >= 0 else { throw unsafePath(url) }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    var info = stat()
    let limit = 2 * 1024 * 1024
    guard fstat(fd, &info) == 0, info.st_uid == geteuid(),
          info.st_mode & S_IFMT == S_IFREG, info.st_nlink == 1, info.st_size <= limit
    else { throw unsafePath(url) }
    let data = try file.read(upToCount: limit + 1) ?? Data()
    guard data.count == info.st_size, data.count <= limit,
          let text = String(data: data, encoding: .utf8) else { throw unsafePath(url) }
    return text
}
