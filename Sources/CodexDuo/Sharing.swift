import AppKit
import Darwin

/// A deliberately small TOML subset. A single unsupported construct rejects
/// the whole import. Never splice arbitrary bytes from the primary config.
private struct Tables {
    var entries: [[String]: [String: String]] = [:]

    init(_ text: String) throws {
        var section: [String] = []
        for raw in text.components(separatedBy: "\n") {
            var cursor = Line(text: raw[...])
            cursor.space()
            if cursor.end { continue }
            if cursor.take("[") {
                section = [try cursor.key()]
                while cursor.take(".") { section.append(try cursor.key()) }
                guard cursor.take("]"), cursor.end, entries[section] == nil else { throw Sharing.unsupported }
                entries[section] = [:]
            } else {
                let name = try cursor.key()
                guard cursor.take("="), entries[section]?[name] == nil else { throw Sharing.unsupported }
                let value = try cursor.value()
                guard cursor.end else { throw Sharing.unsupported }
                entries[section, default: [:]][name] = value
            }
        }
        // Reject table/value collisions (including inline or dotted ambiguity).
        for path in entries.keys {
            for i in path.indices where entries[Array(path.prefix(i))]?[path[i]] != nil {
                throw Sharing.unsupported
            }
        }
    }

    func service(_ name: String) -> [String: String]? {
        let section = ["mcp_servers", name]
        if entries[[]]?["mcp_servers"] != nil || entries[["mcp_servers"]]?[name] != nil ||
            entries.keys.contains(where: { $0.count > 2 && $0.starts(with: section) }) {
            return [:] // occupied or nested, never eligible
        }
        return entries[section]
    }

    private struct Line {
        var text: Substring
        var end: Bool { text.isEmpty || text.first == "#" }

        mutating func space() {
            while text.first == " " || text.first == "\t" || text.first == "\r" { text.removeFirst() }
        }

        mutating func take(_ character: Character) -> Bool {
            guard text.first == character else { return false }
            text.removeFirst()
            space()
            return true
        }

        mutating func key() throws -> String {
            if text.first == "\"" || text.first == "'" { return try quoted() }
            let prefix = text.prefix { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
            guard !prefix.isEmpty else { throw Sharing.unsupported }
            text.removeFirst(prefix.count)
            space()
            return String(prefix)
        }

        mutating func quoted() throws -> String {
            let quote = text.removeFirst()
            let body = text.prefix { $0 != quote }
            guard !body.contains("\r"), quote == "'" || !body.contains("\\") else { throw Sharing.unsupported }
            text.removeFirst(body.count)
            guard take(quote) else { throw Sharing.unsupported }
            return String(body)
        }

        mutating func value(arrayAllowed: Bool = true) throws -> String {
            if text.first == "\"" || text.first == "'" { return try quoted() }
            if arrayAllowed && take("[") {
                if !take("]") {
                    repeat { _ = try value(arrayAllowed: false) } while take(",") && text.first != "]"
                    guard take("]") else { throw Sharing.unsupported }
                }
                return "[array]"
            }
            let token = try key()
            guard token == "true" || token == "false" || Int(token).map(String.init) == token else {
                throw Sharing.unsupported
            }
            return token
        }
    }
}

struct Sharing {
    static let unsupported = DuoError(
        "MCP import skipped. Unsupported TOML, an invalid allowlist or a conflicting table was found. Your settings were kept.",
        "已跳过 MCP 导入。发现暂不支持的 TOML、无效白名单或冲突的配置表，原设置保持不变。"
    )
    struct Plan {
        let before: String?
        let after: String
        let additions: [String]
        let skipped: [String]
    }

    static func plan(allowlist: String, primary: String, secondary: String?) throws -> Plan {
        guard let allowed = try? JSONDecoder().decode([String: String].self, from: Data(allowlist.utf8)),
              !allowed.isEmpty, allowed.count <= 20 else { throw unsupported }
        let source = try Tables(primary)
        let target = try Tables(secondary ?? "")
        var after = secondary ?? ""
        var additions: [String] = [], skipped: [String] = []
        for name in allowed.keys.sorted() {
            guard let url = allowed[name], valid(name: name, url: url) else { throw unsupported }
            let pinned = ["url": url]
            guard source.service(name) == pinned else { skipped.append(name); continue }
            if let existing = target.service(name) {
                if existing != pinned { skipped.append(name) }
                continue
            }
            // Emit only the separately approved name and URL, with no raw
            // source values, comments, authentication data or tool arguments.
            if !after.isEmpty && !after.hasSuffix("\n") { after += "\n" }
            after += "\n[mcp_servers.\(name)]\nurl = \"\(url)\"\n"
            additions.append("\(name)  →  \(url)")
        }
        _ = try Tables(after)
        return Plan(before: secondary, after: after, additions: additions, skipped: skipped)
    }

    static func valid(name: String, url: String) -> Bool {
        guard (1...64).contains(name.count),
              name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "_-".contains($0)) }),
              let parsed = URLComponents(string: url), let host = parsed.host,
              host.count < 254, host.contains("."), host.last?.isLetter == true,
              host.split(separator: ".", omittingEmptySubsequences: false).allSatisfy({ part in
                  (1...63).contains(part.count) && part.first != "-" && part.last != "-" &&
                  part.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
              }) else { return false }
        return ["", "/", "/mcp", "/mcp/"].contains { url == "https://" + host + $0 }
    }

    let profile: Profile

    func proposal() throws -> Plan? {
        guard let allowed = try readConfig(profile.root.appendingPathComponent("mcp-allowlist.json")) else {
            return nil // Never open the primary config by default.
        }
        try checkEntry(profile.primaryHome, directory: true)
        let primary = try readConfig(profile.primaryHome.appendingPathComponent("config.toml")) ?? ""
        return try Self.plan(allowlist: allowed, primary: primary, secondary: readConfig(profile.config))
    }

    /// Call while holding the profile lock. Check the snapshot again after
    /// the user has had time to review the preview.
    func commit(_ plan: Plan, isIdle: () -> Bool) throws {
        guard !plan.additions.isEmpty else { return }
        let changed = DuoError("MCP settings changed or Codex 2 started. Import canceled.",
                               "配置已变化或第二实例已启动，已取消导入。")
        guard isIdle(), try readConfig(profile.config) == plan.before else { throw changed }
        let id = UUID().uuidString
        let backup = profile.root.appendingPathComponent("config-before-\(id).toml")
        let staged = profile.home.appendingPathComponent(".staged-\(id)")
        try writePrivate(plan.before ?? "", to: backup)
        try writePrivate(plan.after, to: staged)
        defer { try? FileManager.default.removeItem(at: staged) }
        guard try readConfig(backup) == (plan.before ?? ""), try readConfig(staged) == plan.after,
              try readConfig(profile.config) == plan.before, isIdle() else { throw changed }
        if plan.before == nil {
            guard link(staged.path, profile.config.path) == 0 else { throw changed }
        } else {
            guard rename(staged.path, profile.config.path) == 0 else { throw unsafePath(profile.config) }
        }
    }

    private func writePrivate(_ value: String, to url: URL) throws {
        let fd = open(url.path, O_CREAT | O_WRONLY | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw unsafePath(url) }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        try handle.write(contentsOf: Data(value.utf8))
        try handle.synchronize()
        try handle.close()
    }

    @MainActor
    func reviewIfNeeded() {
        let alert = NSAlert()
        alert.messageText = localized("Review shared MCP services", "检查要共享的 MCP 服务")
        do {
            guard let plan = try proposal(), !plan.additions.isEmpty || !plan.skipped.isEmpty else { return }
            var detail = plan.additions.joined(separator: "\n")
            if !plan.skipped.isEmpty {
                detail += localized("\nSkipped (missing, extra fields or conflicts)  ", "\n已跳过（缺失、含额外字段或有冲突）　")
                    + plan.skipped.joined(separator: ", ")
            }
            let skip = localized("Continue without importing", "跳过并继续启动")
            if !plan.additions.isEmpty {
                detail += localized("\n\nOnly approve trusted endpoints. A backup stays in ~/.codex-b.",
                                    "\n\n请只批准可信地址。旧配置将备份到 ~/.codex-b。")
                alert.addButton(withTitle: skip)
                alert.addButton(withTitle: localized("Add to Codex 2", "添加到第二实例"))
            } else {
                alert.addButton(withTitle: skip)
            }
            alert.informativeText = detail
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertSecondButtonReturn {
                guard let fresh = try proposal(), fresh.additions == plan.additions,
                      fresh.before == plan.before, fresh.after == plan.after else { throw Self.unsupported }
                try commit(plan) { profile.instance(in: profile.data) == nil }
            }
        } catch {
            let warning = NSAlert()
            warning.messageText = localized("MCP import skipped", "已跳过 MCP 导入")
            warning.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            warning.runModal()
        }
    }
}
