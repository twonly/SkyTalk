import AppKit
import SwiftUI
import Combine

@main @MainActor final class Application: NSObject, NSApplicationDelegate {
    private var panel: FloatingPanel!
    private var item: NSStatusItem!
    private var phaseWatch: AnyCancellable?
    private var history: FloatingPanel?
    private var options: SettingsWindow?
    private var initialProvider: Provider?
    private let model = Conversation(store: .local)
    private lazy var receiver = MenuReceiver { [weak self] text in self?.model.receive(text) }

    static func main() {
        let args = CommandLine.arguments
        if args.contains("--doctor") {
            let provider = Provider(rawValue: UserDefaults.standard.string(forKey: "provider") ?? "") ?? .doubao
            let voice = Voice.saved(provider, .standard)
            print("SkyTalk", Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev",
                  "provider=" + provider.rawValue, "key=" + (Credential.exists(voice) ? "saved" : "missing"))
            return
        }
        if args.contains("--instructions") { print(Conversation.instructions); return }
        let app = NSApplication.shared
        let delegate = Application()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        let content = NSHostingView(rootView: VoicePanel(model: model, fold: { [weak self] in self?.fold() },
                                                         showSettings: { [weak self] in self?.showSettings() },
                                                         showHistory: { [weak self] in self?.showHistory() }))
        content.safeAreaRegions = []
        panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: content.fittingSize),
                              styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "声伴 · Skydive 回复框"
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.isRestorable = false
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.level = .floating
        panel.contentView = content
        panel.stopPlayback = { [weak self] in self?.model.stop() }

        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "VoiceBar"
        if let button = item.button {
            phaseWatch = model.$phase.removeDuplicates().sink { [weak self] phase in
                self?.updateStatus(phase)
            }
            button.target = self
            button.action = #selector(statusAction)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        if UserDefaults.standard.bool(forKey: "preferMenuBar") { fold() } else { showBar() }
        let arguments = CommandLine.arguments
        if let i = arguments.firstIndex(of: "--provider"), i+1 < arguments.count {
            initialProvider = Provider(rawValue: arguments[i+1])
        }
        if arguments.contains("--setup") || !Credential.exists(model.voice) { showSettings() }
        for event in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(clear), name: event, object: nil)
        }
    }

    private func updateStatus(_ phase: Conversation.Phase) {
        guard let button = item.button else { return }
        let symbol: String
        switch phase {
        case .loading: symbol = "ellipsis.circle"
        case .playing: symbol = "waveform.circle.fill"
        case .paused: symbol = "pause.circle"
        case .error: symbol = "exclamationmark.circle"
        default: symbol = "waveform"
        }
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "声伴")
        image?.isTemplate = true
        image?.size = NSSize(width: 16, height: 16)
        button.image = image
        let action = model.folded ? "点文字输入，回车朗读 · 点波形展开" : "点击收起"
        button.toolTip = (model.issue?.message ?? "声伴 · " + phase.rawValue) + " · " + action + " · 右键查看近期回复"
    }

    private func position(on screen: NSScreen?) {
        guard let area = (screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame else { return }
        panel.setFrameTopLeftPoint(NSPoint(x: max(area.minX, area.maxX - panel.frame.width - 14),
                                           y: area.maxY - 8))
    }

    func applicationDidChangeScreenParameters(_ note: Notification) {
        if panel?.isVisible == true { position(on: panel.screen) }
        if item != nil { receiver.dismiss() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if panel != nil { showBar() }
        return true
    }

    func applicationWillTerminate(_ note: Notification) { model.clear() }

    private func showBar() {
        receiver.dismiss()
        history?.orderOut(nil)
        model.folded = false
        UserDefaults.standard.set(false, forKey: "preferMenuBar")
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        position(on: screen)
        panel.orderFrontRegardless()
        item.button?.title = item.button?.image == nil ? "声" : ""
        item.button?.imagePosition = .imageOnly
        item.length = NSStatusItem.squareLength
        item.button?.setAccessibilityLabel("声伴")
        updateStatus(model.phase)
    }

    private func fold() {
        history?.orderOut(nil)
        panel.makeFirstResponder(nil)
        panel.orderOut(nil)
        model.folded = true
        UserDefaults.standard.set(true, forKey: "preferMenuBar")
        item.button?.title = "声伴回复框"
        item.button?.imagePosition = .imageLeading
        item.length = NSStatusItem.variableLength
        item.button?.setAccessibilityLabel("声伴回复框")
        updateStatus(model.phase)
    }

    @objc private func showSettings() {
        receiver.dismiss()
        if let options, options.isVisible {
            NSApp.activate(ignoringOtherApps: true)
            options.makeKeyAndOrderFront(nil)
            return
        }
        let provider = initialProvider
        initialProvider = nil
        let root = VoiceSettings(model: model, provider: provider) { [weak self] in self?.options?.close() }
        let controller = NSHostingController(rootView: root)
        controller.sizingOptions = [.preferredContentSize]
        let win = SettingsWindow(contentViewController: controller)
        win.styleMask = [.titled, .closable]
        win.title = "语音设置"
        win.isRestorable = false
        win.isReleasedWhenClosed = false
        win.appearance = NSAppearance(named: .darkAqua)
        win.setContentSize(NSSize(width: 440, height: 458))
        win.center()
        options = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    @objc private func showHistory() {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        receiver.dismiss()
        history?.orderOut(nil)
        let content = NSHostingView(rootView: HistoryView(model: model) { [weak self] in self?.history?.orderOut(nil) })
        content.safeAreaRegions = []
        let win = FloatingPanel(contentRect: NSRect(origin: .zero, size: content.fittingSize),
                                styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
                                backing: .buffered, defer: false)
        win.title = "声伴 · 近期回复"
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.appearance = NSAppearance(named: .darkAqua)
        win.isFloatingPanel = true
        win.isReleasedWhenClosed = false
        win.isRestorable = false
        win.hidesOnDeactivate = false
        win.level = .floating
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        win.contentView = content
        win.stopPlayback = { [weak win] in win?.orderOut(nil) }
        let area = screen.visibleFrame
        win.setFrameTopLeftPoint(NSPoint(x: area.maxX - win.frame.width - 14,
            y: area.maxY - (model.folded ? 8 : panel.frame.height + 14)))
        history = win
        win.makeKeyAndOrderFront(nil)
    }

    @objc private func clear() {
        receiver.dismiss()
        options?.close()
        history?.orderOut(nil)
        model.clear()
    }

    @objc private func copyInstructions() {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(Conversation.instructions, forType: .string)
    }

    @objc private func stop() { model.stop() }
    @objc private func pause() { model.togglePause() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func toggle() { panel.isVisible ? fold() : showBar() }

    @objc private func statusAction() {
        let event = NSApp.currentEvent
        guard event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true else {
            guard model.folded, let button = item.button, let window = button.window else { toggle(); return }
            let anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
            if let event, event.type == .leftMouseUp, event.window === window,
               button.convert(event.locationInWindow, from: nil).x < 22 { showBar(); return }
            history?.orderOut(nil)
            receiver.begin(at: anchor)
            return
        }
        let menu = NSMenu()
        func entry(_ name: String, _ action: Selector) {
            menu.addItem(withTitle: name, action: action, keyEquivalent: "").target = self
        }
        entry(panel.isVisible ? "收起到菜单栏" : "展开声伴", #selector(toggle))
        entry("近期回复（\(model.recent.count)）", #selector(showHistory))
        entry("语音设置", #selector(showSettings))
        entry("复制对话指令", #selector(copyInstructions))
        if model.phase == .playing || model.phase == .paused {
            entry(model.phase == .paused ? "继续朗读" : "暂停朗读", #selector(pause))
        }
        if model.busy { entry("停止朗读", #selector(stop)) }
        if let issue = model.issue {
            menu.addItem(withTitle: issue.message, action: nil, keyEquivalent: "").isEnabled = false
        }
        if model.last != nil || model.issue != nil || !model.draft.isEmpty { entry("清除当前内容", #selector(clear)) }
        menu.addItem(.separator())
        entry("退出声伴", #selector(quit))
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }
}
