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
            defer { NSApp.terminate(nil) }
            do {
                let profile = Profile()
                let client = try Client.find()
                let launcher = Launcher(profile: profile, client: client)
                if status {
                    let first = profile.instance(in: profile.primaryData)?.processIdentifier
                    let second = profile.instance(in: profile.data)?.processIdentifier
                    let chrome = ChromeSnapshot(profile: profile)
                    let helpers = chrome.helperCount.map(String.init) ?? "unknown"
                    print("client=\(client.version) primary=\(first ?? 0) secondary=\(second ?? 0) chrome_registration=\(chrome.registration.rawValue) chrome_helpers=\(helpers)")
                    return
                }
                var request = SwitchRequest(destination: .secondary, prompt: nil)
                if options {
                    guard let choice = await Switcher.show(launcher) else { return }
                    request = choice
                }
                switch request.destination {
                case .primary:
                    guard let primary = profile.instance(in: profile.primaryData),
                          primary.processIdentifier != profile.owner(of: profile.data),
                          primary.bundleURL?.resolvingSymlinksInPath().path == client.url.path else {
                        throw DuoError("Open the primary app first.", "请先打开主实例。")
                    }
                    _ = try launcher.activate(primary)
                case .secondary:
                    let pid = try await launcher.launch()
                    print("secondary=\(pid)")
                }
                if let prompt = request.prompt {
                    NSPasteboard.general.clearContents()
                    guard NSPasteboard.general.setString(prompt, forType: .string) else {
                        throw DuoError("Could not copy the handoff prompt.", "未能复制接力指令。")
                    }
                }
            } catch {
                if status {
                    FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
                    exit(1)
                }
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = "Codex 2"
                alert.informativeText = error.localizedDescription
                NSApp.activate()
                alert.runModal()
            }
        }
    }
}
