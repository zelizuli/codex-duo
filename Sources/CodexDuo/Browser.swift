import Foundation

// This is a point-in-time observation of a registration, not a guarantee
// about which account will receive the next browser request.
enum ChromeHost: String {
    case primary, secondary, missing, unknown

    private struct Manifest: Decodable {
        let path: String
    }

    static func inspect(_ profile: Profile) -> ChromeHost {
        let manifest = profile.user.appendingPathComponent(
            "Library/Application Support/Google/Chrome/NativeMessagingHosts/com.openai.codexextension.json"
        )
        do {
            guard let text = try readConfig(manifest) else { return .missing }
            let path = try JSONDecoder().decode(Manifest.self, from: Data(text.utf8)).path
            guard path.hasPrefix("/") else { return .unknown }
            let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
            if resolved.hasPrefix(profile.primaryHome.path + "/") { return .primary }
            if resolved.hasPrefix(profile.home.path + "/") { return .secondary }
        } catch {
            return .unknown
        }
        return .unknown
    }

    var label: String {
        switch self {
        case .primary: localized("Primary profile", "指向主实例")
        case .secondary: localized("Second profile", "指向第二实例")
        case .missing: localized("No registration", "未发现注册")
        case .unknown: localized("Unknown host", "无法确认归属")
        }
    }
}
