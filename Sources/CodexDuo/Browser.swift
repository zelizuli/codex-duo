import AppKit
import Darwin
import Foundation

/// The manifest selects an executable for a *new* connection. It says
/// nothing about an open messaging port or which account can use a tab.
enum ChromeHost: String {
    case primary, secondary, missing, unknown

    private struct Manifest: Decodable {
        let path: String
        let name: String
        let type: String
    }

    static func inspect(_ profile: Profile) -> ChromeHost {
        let manifest = profile.user.appendingPathComponent(
            "Library/Application Support/Google/Chrome/NativeMessagingHosts/com.openai.codexextension.json"
        )
        do {
            guard let text = try readConfig(manifest) else { return .missing }
            let entry = try JSONDecoder().decode(Manifest.self, from: Data(text.utf8))
            guard entry.name == "com.openai.codexextension", entry.type == "stdio",
                  entry.path.hasPrefix("/"), !entry.path.contains("\0") else { return .unknown }
            let path = URL(fileURLWithPath: entry.path).standardizedFileURL.resolvingSymlinksInPath()
            guard path.lastPathComponent == "ChatGPT for Chrome" else { return .unknown }
            for (home, host) in [(profile.primaryHome, Self.primary), (profile.home, Self.secondary)] {
                let plugins = home.appendingPathComponent("plugins/cache/openai-bundled/chrome")
                if path.path.hasPrefix(plugins.path + "/") { return host }
            }
        } catch {
            return .unknown
        }
        return .unknown
    }

    var label: String {
        switch self {
        case .primary: localized("A folder", "A 目录")
        case .secondary: localized("B folder", "B 目录")
        case .missing: localized("Not registered", "未发现注册")
        case .unknown: localized("Unknown", "无法识别")
        }
    }
}

struct ChromeSnapshot {
    let registration: ChromeHost
    let helperCount: Int?

    @MainActor
    init(profile: Profile) {
        registration = .inspect(profile)
        helperCount = Self.countHelpers()
    }

    // Look only at immediate children of Chrome. Do not read their
    // arguments, environment, traffic or the contents of any browser tab.
    @MainActor
    static func countHelpers() -> Int? {
        var result = 0
        for chrome in NSRunningApplication.runningApplications(withBundleIdentifier: "com.google.Chrome") {
            var children = [pid_t](repeating: 0, count: 2048)
            let count = children.withUnsafeMutableBytes {
                proc_listchildpids(chrome.processIdentifier, $0.baseAddress, Int32($0.count))
            }
            guard count >= 0, count < children.count else { return nil }
            for child in children where child > 0 {
                var name = [UInt8](repeating: 0, count: 256)
                let length = name.withUnsafeMutableBytes { proc_name(child, $0.baseAddress, UInt32($0.count)) }
                guard length > 0 else { continue }
                if String(decoding: name.prefix(Int(length)), as: UTF8.self) == "ChatGPT for Chrome" {
                    result += 1
                }
            }
        }
        return result
    }
}

/// Only include a deliberately supplied plain page address in a prompt.
/// The browser extension, not this launcher, performs the actual operation.
struct ChromeHandoff {
    static let repository = "https://github.com/zelizuli/codex-duo"
    static func testAddress() -> String {
        repository + "#duo-" + UUID().uuidString.lowercased() + "-ready"
    }

    let address: String
    let marker: String?

    init?(_ input: String) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~:/#")
        guard text.utf8.count <= 1024, text.unicodeScalars.allSatisfy(safe.contains),
              text.hasPrefix("https://"), let parts = URLComponents(string: text),
              let host = parts.host, host.contains("."), parts.user == nil, parts.password == nil,
              parts.query == nil, parts.port == nil, parts.string == text,
              host.split(separator: ".", omittingEmptySubsequences: false).allSatisfy({
                  !$0.isEmpty && $0.first != "-" && $0.last != "-" &&
                  $0.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
              }), host.last?.isLetter == true else { return nil }
        address = text
        if let fragment = parts.fragment {
            guard text.hasPrefix(Self.repository + "#duo-"),
                  let stage = fragment.split(separator: "-").last.map(String.init),
                  ["ready", "a", "b"].contains(stage) else { return nil }
            let id = String(fragment.dropFirst(4).dropLast(stage.count + 1))
            guard let uuid = UUID(uuidString: id), uuid.uuidString.lowercased() == id,
                  fragment == "duo-\(id)-\(stage)" else { return nil }
            marker = id
        } else {
            marker = nil
        }
    }

    func prompt(for target: Destination) -> String {
        let action: String
        if let marker {
            let next = Self.repository + "#duo-" + marker + "-" + target.rawValue
            action = localized("Change only this test tab's URL to \(next) and confirm the final URL.",
                               "只将此测试标签改到 \(next) 并核对最终网址。")
        } else {
            action = localized("Read its title and stop. Do not change the page.",
                               "只读取标题并停下，保持网页原样。")
        }
        return localized(
            "@Chrome Use the real Chrome extension. Find exactly one existing tab matching \(address) . If it is missing, ambiguous or busy, stop. \(action) Leave it open. Do not open or interact with other tabs.",
            "@Chrome 请用真实 Chrome 扩展，精确找到网址为 \(address) 的现有标签页。找不到、匹配多页或仍被占用时请停下。\(action)请保留此页，不新建或操作其他标签页。"
        )
    }
}

enum Destination: String {
    case primary = "a"
    case secondary = "b"
}
