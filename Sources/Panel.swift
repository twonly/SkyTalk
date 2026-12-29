import AppKit
import SwiftUI

private let mint = Color(red: 0.46, green: 0.94, blue: 0.77)

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func cancelOperation(_ sender: Any?) { stopPlayback?() }
    var stopPlayback: (() -> Void)?
}

private struct DragArea: NSViewRepresentable {
    final class Handle: NSView {
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }
    func makeNSView(context: Context) -> Handle { Handle() }
    func updateNSView(_ nsView: Handle, context: Context) {}
}

struct ReplyField: NSViewRepresentable {
    @ObservedObject var model: Conversation
    final class Field: NSTextField {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
               let editor = currentEditor() {
                switch event.charactersIgnoringModifiers {
                case "a": editor.selectAll(nil)
                case "x": editor.cut(nil)
                case "c": editor.copy(nil)
                case "v": editor.paste(nil)
                default: return super.performKeyEquivalent(with: event)
                }
                return true
            }
            return super.performKeyEquivalent(with: event)
        }
    }
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var model: Conversation
        init(_ model: Conversation) { self.model = model }
        @MainActor func controlTextDidChange(_ note: Notification) {
            if let field = note.object as? Field { model.draft = field.stringValue }
        }
        @MainActor func controlTextDidBeginEditing(_ note: Notification) {
            if let editor = (note.object as? Field)?.currentEditor() as? NSTextView {
                editor.isAutomaticTextReplacementEnabled = false
                editor.isAutomaticSpellingCorrectionEnabled = false
                editor.isAutomaticQuoteSubstitutionEnabled = false
                editor.isAutomaticTextCompletionEnabled = false
                editor.allowsUndo = false
            }
        }
        @MainActor func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            if command == #selector(NSResponder.insertNewline(_:)) {
                if !textView.hasMarkedText(), !textView.string.isEmpty {
                    model.draft = textView.string
                    model.submit()
                    textView.string = ""
                    control.stringValue = ""
                }
                return true
            }
            if command == #selector(NSResponder.cancelOperation(_:)) {
                model.stop()
                return true
            }
            return false
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(model) }
    func makeNSView(context: Context) -> Field {
        let field = Field()
        field.identifier = NSUserInterfaceItemIdentifier("skydive-reply")
        field.setAccessibilityLabel("Skydive 回复框")
        field.delegate = context.coordinator
        field.bezelStyle = .squareBezel
        field.isBezeled = false
        field.drawsBackground = false
        field.isEditable = true
        field.isSelectable = true
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.lineBreakMode = .byClipping
        field.cell?.isScrollable = true
        field.font = .systemFont(ofSize: 13, weight: .regular)
        field.textColor = .white
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ field: Field, context: Context) {
        if field.stringValue != model.draft && (field.currentEditor() as? NSTextView)?.hasMarkedText() != true {
            field.stringValue = model.draft
        }
    }
}

private struct BarButton: View {
    let icon: String
    let title: String
    var tint: Color = .white.opacity(0.78)
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(.white.opacity(hover ? 0.13 : 0), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(title).accessibilityLabel(title)
        .onHover { hover = $0 }
    }
}

struct VoicePanel: View {
    @ObservedObject var model: Conversation
    let fold: () -> Void
    let showSettings: () -> Void
    let showHistory: () -> Void
    @State private var details = false

    private var mark: some View {
        HStack(spacing: 7) {
            HStack(spacing: 2) {
                ForEach(0..<5) { i in
                    let height: CGFloat = [5, 12, 18, 10, 6][i]
                    let playing = model.phase == .playing
                    Capsule().fill(model.issue == nil ? mint : Color.orange)
                        .frame(width: 2.2, height: height * (playing ? 0.5 + min(0.8, CGFloat(model.level)) : 1))
                }
            }
            .animation(.easeOut(duration: 0.12), value: model.level)
            .accessibilityHidden(true)
            Text("声伴").foregroundStyle(.white).font(.system(size: 13, weight: .semibold))
        }
        .frame(height: 34).fixedSize()
        .overlay(DragArea())
        .help("拖动声伴 · " + model.phase.rawValue)
    }

    var body: some View {
        HStack(spacing: 1) {
            mark
            Capsule().fill(.white.opacity(0.2)).frame(width: 1, height: 14)
                .padding(.leading, 10).padding(.trailing, 8)
            ZStack(alignment: .leading) {
                if model.draft.isEmpty {
                    Text("Skydive 回复框")
                        .font(.system(size: 13)).foregroundStyle(.white.opacity(0.70))
                        .padding(.leading, 4).allowsHitTesting(false).accessibilityHidden(true)
                }
                ReplyField(model: model)
            }
            .frame(minWidth: 96, maxWidth: .infinity).frame(height: 22)
            .help("输入后按回车朗读")
            if !model.draft.isEmpty {
                BarButton(icon: "return", title: "朗读", tint: mint, action: model.submit)
            } else if model.busy {
                if model.phase == .loading {
                    ProgressView().controlSize(.small).frame(width: 28).accessibilityLabel("合成中")
                } else {
                    let paused = model.phase == .paused
                    BarButton(icon: paused ? "play.fill" : "pause.fill", title: paused ? "继续" : "暂停",
                              tint: mint, action: model.togglePause)
                }
                BarButton(icon: "stop.fill", title: "停止朗读", action: model.stop)
            } else if model.issue != nil {
                BarButton(icon: "exclamationmark.circle", title: "查看错误", tint: .orange) { details = true }
            } else if model.last != nil {
                BarButton(icon: "arrow.counterclockwise", title: "重播", action: model.replay)
            }
            BarButton(icon: "ellipsis", title: "选项与回复") { details.toggle() }
                .popover(isPresented: $details, arrowEdge: .bottom) {
                    VoiceOptions(model: model, showSettings: {
                        details = false
                        DispatchQueue.main.async { showSettings() }
                    }) {
                        details = false
                        DispatchQueue.main.async { showHistory() }
                    }
                }
            BarButton(icon: "chevron.up", title: "收起到菜单栏") {
                details = false
                fold()
            }
        }
        .padding(.leading, 15).padding(.trailing, 7)
        .frame(width: 310, height: 42)
        .background(.ultraThinMaterial, in: Capsule())
        .background(Color(red: 0.075, green: 0.086, blue: 0.096).opacity(0.97), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 0.75))
        .tint(mint)
        .preferredColorScheme(.dark)
        .onChange(of: model.issue) { _, issue in if issue != nil && !model.folded { details = true } }
    }
}

private struct VoiceOptions: View {
    @ObservedObject var model: Conversation
    let showSettings: () -> Void
    let showHistory: () -> Void
    @State private var copied: String?
    @State private var help = false

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(model.voice.provider.title).font(.system(size: 13, weight: .semibold))
                Spacer()
                Text(model.phase.rawValue).font(.system(size: 12)).foregroundStyle(.secondary)
                Button { help.toggle() } label: { Image(systemName: "questionmark.circle") }
                    .buttonStyle(.plain).accessibilityLabel("使用帮助")
            }
            HStack(spacing: 8) {
                Picker("音色", selection: $model.voice) {
                    if !model.voice.hasPreset { Text("自定义").tag(model.voice) }
                    ForEach(model.voice.choices) { voice in Text(voice.name).tag(voice) }
                }.labelsHidden().frame(width: 100)
                Picker("语速", selection: $model.speed) {
                    ForEach(model.voice.provider.rates, id: \.self) { rate in
                        Text("\(rate.description)×").tag(rate)
                    }
                }.labelsHidden().frame(width: 77)
                Spacer(minLength: 0)
                if model.busy {
                    Button("停止", action: model.stop)
                } else {
                    Button(model.last == nil ? "试听" : "重播", action: model.replay)
                }
            }
            if let issue = model.issue {
                Text(issue.message).font(.system(size: 12)).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(action: showSettings) {
                HStack {
                    Label("语音设置", systemImage: "slider.horizontal.3")
                    Spacer()
                    Text("平台、模型、Key").foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.system(size: 10))
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button(action: showHistory) {
                HStack {
                    Label("近期回复", systemImage: "clock.arrow.circlepath")
                    Spacer()
                    Text(model.storageIssue == nil ? String(model.recent.count) : "保存异常")
                        .foregroundStyle(model.storageIssue == nil ? Color.secondary : Color.orange)
                    Image(systemName: "chevron.right").font(.system(size: 10))
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            if let take = model.last {
                Divider()
                ScrollView {
                    Text(take.text).frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled).lineSpacing(3).id(take.text)
                }.frame(height: min(90, CGFloat((take.text.count / 19) + 1) * 22))
            }
            if help {
                Divider()
                Text("点「复制指令」，粘贴到 Skydive 并发送。也可把常用指令追加到它的自定义指令，以后说「声伴开聊」。")
                Text("收起后，Skydive 可直接点顶部「声伴回复框」输入并回车。点波形展开，右键可看历史。")
                Text("提交的文字将发给所选平台，可能计费。最近 50 条文字保存在本机。结束收音请在 Skydive 中点停止。")
            }
            Divider()
            HStack(spacing: 12) {
                copyButton("复制指令", Conversation.instructions)
                if help { copyButton("复制常用指令", Conversation.standingInstructions) }
                Spacer()
                if !help && (model.last != nil || model.issue != nil || !model.draft.isEmpty) {
                    Button("清除当前", action: model.clear)
                }
            }.buttonStyle(.plain).foregroundStyle(mint)
        }
        .tint(Color(red: 0.03, green: 0.46, blue: 0.38))
        .font(.system(size: 12)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
        .padding(16).frame(width: 292)
        .preferredColorScheme(.dark)
    }

    private func copyButton(_ title: String, _ value: String) -> some View {
        Button {
            let board = NSPasteboard.general
            board.clearContents()
            if board.setString(value, forType: .string) { copied = title }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { if copied == title { copied = nil } }
        } label: {
            Label(copied == title ? "已复制" : title, systemImage: copied == title ? "checkmark" : "doc.on.doc")
        }
    }
}
