import AppKit
import SwiftUI

struct SwitchRequest {
    let destination: Destination
    let prompt: String?
}

@MainActor
private final class PanelDelegate: NSObject, NSWindowDelegate {
    var reply: CheckedContinuation<SwitchRequest?, Never>?

    func finish(_ request: SwitchRequest?) {
        let pending = reply
        reply = nil
        pending?.resume(returning: request)
    }

    func windowWillClose(_ notification: Notification) { finish(nil) }
}

/// A short-lived panel. The user chooses the target, reviews the prompt,
/// and decides whether to paste it into the chosen window.
@MainActor
struct Switcher: View {
    let launcher: Launcher
    let pick: (SwitchRequest?) -> Void
    @State private var address = ""
    @State private var message = ""
    @State private var chrome: ChromeSnapshot
    @State private var firstPID: pid_t?
    @State private var secondPID: pid_t?

    init(launcher: Launcher, pick: @escaping (SwitchRequest?) -> Void) {
        self.launcher = launcher
        self.pick = pick
        let p = launcher.profile
        _chrome = State(initialValue: ChromeSnapshot(profile: p))
        _firstPID = State(initialValue: p.instance(in: p.primaryData)?.processIdentifier)
        _secondPID = State(initialValue: p.instance(in: p.data)?.processIdentifier)
    }

    static func show(_ launcher: Launcher) async -> SwitchRequest? {
        let delegate = PanelDelegate()
        let panel = Switcher(launcher: launcher, pick: delegate.finish)
        let view = NSHostingView(rootView: panel)
        let window = NSWindow(contentRect: .init(origin: .zero, size: view.fittingSize),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Codex 2"
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.delegate = delegate
        window.center()
        installEditMenu()
        // NSWorkspace completions and SwiftUI updates must be able to run
        // while the user is choosing a profile.
        defer { window.orderOut(nil) }
        return await withCheckedContinuation { reply in
            delegate.reply = reply
            NSApp.activate()
            window.makeKeyAndOrderFront(nil)
        }
    }

    private static func installEditMenu() {
        let menu = NSMenu()
        let application = NSMenu(title: "Codex 2")
        let appItem = menu.addItem(withTitle: "Codex 2", action: nil, keyEquivalent: "")
        appItem.submenu = application
        application.addItem(withTitle: localized("Quit Codex 2", "退出 Codex 2"),
                            action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: localized("Edit", "编辑"))
        let item = menu.addItem(withTitle: edit.title, action: nil, keyEquivalent: "")
        item.submenu = edit
        edit.addItem(withTitle: localized("Cut", "剪切"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: localized("Copy", "复制"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: localized("Paste", "粘贴"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: localized("Select All", "全选"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        NSApp.mainMenu = menu
    }

    private var handoff: ChromeHandoff? { ChromeHandoff(address) }
    private var invalid: Bool { !address.isEmpty && handoff == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(localized("Switch profiles", "切换实例")).font(.title2.bold())
                    Text("ChatGPT \(launcher.client.version)  ·  Lunar Society").foregroundStyle(.secondary)
                }
                Spacer()
                Button { refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .help(localized("Refresh status", "刷新状态"))
            }
            VStack(spacing: 0) {
                row(.primary, pid: firstPID)
                Divider().padding(.leading, 56)
                row(.secondary, pid: secondPID)
            }
            .background(.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.quaternary))
            HStack {
                Label(localized("Chrome handoff", "Chrome 接力"), systemImage: "arrow.triangle.swap")
                    .font(.headline)
                Spacer()
                Text(localized("Optional", "可选")).font(.caption).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    TextField(localized("Public HTTPS tab address", "输入要接手的公开 HTTPS 标签网址"), text: $address)
                        .textFieldStyle(.roundedBorder)
                    Button(localized("Open test tab", "打开测试页")) { openTest() }
                }
                Text(instructions).font(.callout).foregroundStyle(invalid || !message.isEmpty ? Color.orange : .secondary)
                    .fixedSize(horizontal: false, vertical: true).frame(height: 48, alignment: .topLeading)
            }
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    let count = chrome.helperCount.map(String.init) ?? "?"
                    Text(localized("Registered path · \(chrome.registration.label)    Helpers · \(count)",
                                   "注册路径 · \(chrome.registration.label)　辅助进程 · \(count)"))
                        .font(.callout.weight(.medium))
                    Text(localized("Neither identifies the account controlling a tab.", "这两项无法判定哪个账号正控制标签页。"))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(localized("Cancel", "取消")) { pick(nil) }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(22).frame(width: 490)
    }

    private var instructions: String {
        if !message.isEmpty { return message }
        if invalid {
            return localized("Use a plain public HTTPS address. Omit query strings, private paths and login links.",
                             "请使用普通的公开 HTTPS 网址，避免查询参数、私密路径或登录链接。")
        }
        if let handoff {
            return handoff.marker == nil
                ? localized("Finish the previous task first. Choose A or B to copy a read-only @Chrome prompt. Review and paste it yourself.",
                            "等上一项操作结束再选 A 或 B。启动器只复制读取标题的 @Chrome 指令，请核对后自行粘贴发送。")
                : localized("Choose A or B, then paste the copied @Chrome prompt. For the next step, paste the updated test URL here.",
                            "选 A 或 B，粘贴并发送复制好的 @Chrome 指令。接力时，把测试页更新后的网址粘回这里。")
        }
        return localized("Both plugins can stay on. Finish work in one window before handing the tab to the other. Enter a public URL to copy a prompt.",
                         "两边插件都可以保留。等上一个任务结束，再交给另一个实例。填入公开网址可复制接力指令。")
    }

    private func row(_ target: Destination, pid: pid_t?) -> some View {
        let isA = target == .primary
        let button = handoff != nil ? localized("Copy & switch", "复制并切换") :
            (pid == nil ? localized("Open", "打开") : localized("Switch", "切换"))
        return HStack(spacing: 12) {
            Text(isA ? "①" : "②").font(.system(size: 15, weight: .bold, design: .rounded))
                .frame(width: 30, height: 30)
                .foregroundStyle(isA ? Color.blue : Color.teal)
                .background((isA ? Color.blue : Color.teal).opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(isA ? localized("Primary · A", "1 号 · 主实例 A") : localized("Second · B", "2 号 · 第二实例 B")).font(.headline)
                Text(pid.map { "PID \($0)" } ?? localized("Not detected", "未检测到")).font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(button) { pick(.init(destination: target, prompt: handoff?.prompt(for: target))) }
                .disabled(invalid || (isA && pid == nil))
                .accessibilityLabel(button + " " + target.rawValue.uppercased())
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
    }

    private func refresh() {
        let profile = launcher.profile
        firstPID = profile.instance(in: profile.primaryData)?.processIdentifier
        secondPID = profile.instance(in: profile.data)?.processIdentifier
        chrome = ChromeSnapshot(profile: profile)
        message = ""
    }

    private func openTest() {
        let link = ChromeHandoff.testAddress()
        guard let chrome = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.google.Chrome"),
              let url = URL(string: link) else {
            message = localized("Google Chrome was not found.", "未找到 Google Chrome。")
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        NSWorkspace.shared.open([url], withApplicationAt: chrome, configuration: configuration) { _, error in
            Task { @MainActor in
                message = error?.localizedDescription ?? ""
                if error == nil { address = link }
            }
        }
    }
}
