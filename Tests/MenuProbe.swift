import AppKit

// Optional integration check. Only these two literals can reach the test transport.
// Drive the editor in-process. Never post key events or read text from other apps.
private let phrases = ["天气不错。", "我们继续聊吧。"]

@main @MainActor final class MenuProbe: NSObject, NSApplicationDelegate {
    private let live = CommandLine.arguments.contains("--live")
    private let model = Conversation(silent: true, fetch: fetchTest)
    private lazy var receiver = MenuReceiver { [weak self] text in
        if phrases.contains(text) { self?.model.receive(text) }
    }

    static func main() {
        let app = NSApplication.shared
        let test = MenuProbe()
        app.setActivationPolicy(.accessory)
        app.delegate = test
        withExtendedLifetime(test) { app.run() }
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        Task { @MainActor in
            model.folded = true
            guard let area = NSScreen.main?.frame else { exit(2) }
            let rect = NSRect(x: area.maxX-160, y: area.maxY-28, width: 93, height: 24)
            for (index, text) in phrases.enumerated() {
                receiver.begin(at: rect)
                guard let field = receiver.contentView?.subviews.first as? NSTextField,
                      let editor = field.currentEditor() as? NSTextView, receiver.isKeyWindow else {
                    print("菜单栏输入框未获得焦点")
                    exit(3)
                }
                editor.string = text
                let handled = receiver.control(field, textView: editor, doCommandBy: #selector(NSResponder.insertNewline(_:)))
                guard handled, !receiver.isVisible, model.folded, model.recent.count == index + 1,
                      model.recent.first?.text == text else { print("收起或入库失败"); exit(4) }
                for _ in 0..<600 {
                    if model.phase == .done || model.issue != nil { break }
                    try? await Task.sleep(for: .milliseconds(50))
                }
                guard model.phase == .done else { print("播放失败", model.issue?.message ?? "超时");exit(5) }
                print("第",index+1,"条通过 · 保持收起、完整接收、播放结束。",live ? "豆包接口" : "离线验证")
            }
            NSApp.terminate(nil)
        }
    }
}


private func fetchTest(_ text: String, _ voice: Voice, _ speed: Double,
                       _ send: @escaping @MainActor (Data) throws -> Void) async throws {
    guard phrases.contains(text) else { throw VoiceIssue.sensitive }
    if CommandLine.arguments.contains("--live") {
        try await Speech.stream(text, voice: voice, speed: speed, onPCM: send)
    } else {
        try await send(Data(repeating: 0, count: 4800))
    }
}
