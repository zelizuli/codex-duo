import AppKit

@main
@MainActor
final class DuoApp: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = DuoApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let status = CommandLine.arguments.contains("--status")
        let options = NSEvent.modifierFlags.contains(.option) || CommandLine.arguments.contains("--options")
        Task {
            do {
                let profile = Profile()
                let client = try Client.find()
                let launcher = Launcher(profile: profile, client: client)
                if status {
                    let first = profile.instance(in: profile.primaryData)?.processIdentifier
                    let second = profile.instance(in: profile.data)?.processIdentifier
                    print("client=\(client.version) primary=\(first ?? 0) secondary=\(second ?? 0) chrome=\(ChromeHost.inspect(profile).rawValue)")
                } else if !options || showOptions(launcher) {
                    let pid = try await launcher.launch()
                    print("secondary=\(pid)")
                }
            } catch {
                if status {
                    FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
                    exit(1)
                }
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = localized("Couldn’t start Codex 2", "无法启动 Codex 2")
                alert.informativeText = error.localizedDescription
                NSApp.activate(ignoringOtherApps: true)
                alert.runModal()
            }
            NSApp.terminate(nil)
        }
    }

    private func showOptions(_ launcher: Launcher) -> Bool {
        let profile = launcher.profile
        let primary = profile.instance(in: profile.primaryData)
        let secondary = profile.instance(in: profile.data)
        let chrome = ChromeHost.inspect(profile).label
        func state(_ app: NSRunningApplication?) -> String {
            app.map { "PID \($0.processIdentifier)" } ?? localized("Not detected", "未检测到")
        }
        let alert = NSAlert()
        alert.messageText = "Codex 2   ·   \(launcher.client.version)"
        alert.informativeText = localized(
            """
            Primary     \(state(primary))
            Second      \(state(secondary))
            Chrome     \(chrome)

            The second profile lives in ~/.codex-b. Sign in there with your other account. Use only one instance at a time for desktop and browser control.
            """,
            """
            主实例　　\(state(primary))
            第二实例　\(state(secondary))
            Chrome　 \(chrome)

            第二实例使用 ~/.codex-b 目录。请在新窗口登录另一个账号。浏览器和电脑控制请一次只在一个实例中使用。
            """
        )
        alert.addButton(withTitle: secondary == nil ? localized("Open Codex 2", "打开 Codex 2") : localized("Show Codex 2", "切换到第二实例"))
        alert.addButton(withTitle: localized("Cancel", "取消"))
        if primary != nil {
            alert.addButton(withTitle: localized("Show Primary", "切换到主实例"))
        }
        NSApp.activate(ignoringOtherApps: true)
        let choice = alert.runModal()
        if choice == .alertThirdButtonReturn, let primary { _ = try? launcher.activate(primary) }
        return choice == .alertFirstButtonReturn
    }
}
