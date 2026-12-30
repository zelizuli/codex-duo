import AppKit

struct Focus {
    let first: pid_t?
    let second: pid_t?
    let active: pid_t?

    var selected: Destination? {
        guard let active, active > 0, first != second else { return nil }
        if first == active { return .primary }
        if second == active { return .secondary }
        return nil
    }

    var label: String {
        switch selected {
        case .primary: "Codex ①"
        case .secondary: "Codex ②"
        case nil: "Codex ①②"
        }
    }
}

@main
@MainActor
final class DuoApp: NSObject, NSApplicationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = DuoApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    private var item: NSStatusItem?
    private var busy = false
    private let profile = Profile()
    private var focus: Focus {
        Focus(first: profile.instance(in: profile.primaryData)?.processIdentifier,
              second: profile.instance(in: profile.data)?.processIdentifier,
              active: NSWorkspace.shared.frontmostApplication?.processIdentifier)
    }

    @objc private func refresh() {
        let current = focus
        item?.button?.title = current.label
        item?.button?.toolTip = localized("Switch Codex profiles", "切换 Codex 实例")
    }

    @objc private func first() { perform(.primary) }
    @objc private func second() { perform(.secondary) }
    @objc private func panel() { perform(.secondary, options: true) }

    private func installMenu() {
        let entry = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item = entry
        let menu = NSMenu()
        menu.delegate = self
        func add(_ title: String, _ action: Selector) {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        add("①", #selector(first))
        add("②", #selector(second))
        menu.addItem(.separator())
        add(localized("Switch profiles & Chrome…", "切换实例与 Chrome 接力…"), #selector(panel))
        menu.addItem(.separator())
        menu.addItem(withTitle: localized("Quit switcher only", "仅退出切换器"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "").target = NSApp
        entry.menu = menu
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(changed(_:)), name: name, object: nil)
        }
        refresh()
    }

    @objc private func changed(_ notification: Notification) { refresh() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if flag { NSApp.activate() }
        else { perform(.secondary, options: NSEvent.modifierFlags.contains(.option)) }
        return false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let status = CommandLine.arguments.contains("--status")
        let options = NSEvent.modifierFlags.contains(.option) || CommandLine.arguments.contains("--options")
        if !status { installMenu() }
        perform(.secondary, options: options, status: status)
    }

    private func perform(_ destination: Destination, options: Bool = false, status: Bool = false) {
        guard !busy else { return }
        busy = true
        Task {
            defer {
                busy = false
                if status { NSApp.terminate(nil) } else { refresh() }
            }
            do {
                let client = try Client.find()
                let launcher = Launcher(profile: profile, client: client)
                if status {
                    let first = profile.instance(in: profile.primaryData)?.processIdentifier
                    let second = profile.instance(in: profile.data)?.processIdentifier
                    let chrome = ChromeSnapshot(profile: profile)
                    let helpers = chrome.helperCount.map(String.init) ?? "unknown"
                    print("client=\(client.version) primary=\(first ?? 0) secondary=\(second ?? 0) chrome_registration=\(chrome.registration.rawValue) chrome_helpers=\(helpers) focus=\(focus.selected?.rawValue ?? "other")")
                    return
                }
                var request = SwitchRequest(destination: destination, prompt: nil)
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

extension DuoApp: NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
        let f = focus
        menu.items[0].title = f.first == nil ? localized("①  Open ChatGPT first", "①  请先打开 ChatGPT") : localized("①  Primary", "①  主实例")
        menu.items[1].title = f.second == nil ? localized("②  Open second profile", "②  打开第二实例") : localized("②  Second", "②  第二实例")
        menu.items[0].state = f.selected == .primary ? .on : .off
        menu.items[1].state = f.selected == .secondary ? .on : .off
        menu.autoenablesItems = false
        menu.items[0].isEnabled = !busy && f.first != nil
        menu.items[1].isEnabled = !busy
        menu.items[3].isEnabled = !busy
    }
}
