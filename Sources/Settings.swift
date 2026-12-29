import SwiftUI
import AppKit

/// The accessory app has no Edit menu. Forward editing shortcuts only to the
/// focused field editor, including paste into the local secure entry field.
final class SettingsWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           let editor = firstResponder as? NSTextView {
            switch event.charactersIgnoringModifiers {
            case "v": editor.paste(nil)
            case "a": editor.selectAll(nil)
            case "c": editor.copy(nil)
            case "x": editor.cut(nil)
            default: return super.performKeyEquivalent(with: event)
            }
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

struct VoiceSettings: View {
    @ObservedObject var model: Conversation
    let close: () -> Void
    @State private var selection: Voice
    @State private var key = ""
    @State private var stored = false
    @State private var custom = false
    @State private var error = ""
    @State private var confirming = false
    @State private var saved = false
    @State private var rate: Double
    private let mint = Color(red: 0.46, green: 0.94, blue: 0.77)

    init(model: Conversation, provider: Provider? = nil, close: @escaping () -> Void) {
        self.model = model
        self.close = close
        let voice = provider.map(model.profile) ?? model.voice
        _selection = State(initialValue: voice)
        _custom = State(initialValue: !voice.hasPreset)
        _rate = State(initialValue: voice.provider.rates.contains(model.speed) ? model.speed : 1)
    }

    private var provider: Provider { selection.provider }
    private var providerBinding: Binding<Provider> {
        Binding(get: { provider }, set: { service in
            guard service != provider else { return }
            key = ""
            selection = model.profile(service)
            custom = !selection.hasPreset
            if !service.rates.contains(rate) { rate = 1 }
            refresh()
        })
    }
    private func refresh() {
        stored = Credential.exists(selection)
        confirming = false
        error = ""
        saved = false
    }
    private func save(play: Bool) {
        do {
            _ = try selection.url()
            let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { try Credential.save(trimmed, for: selection) }
            else if !Credential.exists(selection) { throw VoiceIssue.noKey }
            key = ""
            model.stop()
            model.voice = selection
            model.speed = rate
            refresh()
            saved = true
            if play { model.audition() }
            else { close() }
        } catch let issue as VoiceIssue { error = issue.message }
        catch { self.error = VoiceIssue.keychain.message }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 10) {
                Image(systemName: "waveform").font(.system(size: 23, weight: .medium)).foregroundStyle(mint)
                Text("SkyTalk").font(.system(size: 21, weight: .semibold))
                Text("声伴").font(.system(size: 14)).foregroundStyle(.secondary)
                Spacer()
                if let link = provider.guide, let url = URL(string: link) {
                    Link("获取 Key ↗", destination: url).foregroundStyle(mint)
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 12) {
                GridRow {
                    Text("平台")
                    Picker("平台", selection: providerBinding) {
                        ForEach(Provider.allCases) { Text($0.title).tag($0) }
                    }.labelsHidden()
                }
                if provider == .compatible {
                    GridRow {
                        Text("接口")
                        TextField("https://…/v1/audio/speech", text: $selection.endpoint)
                            .onChange(of: selection.endpoint) { _, _ in key = ""; refresh() }
                    }
                }
                GridRow {
                    Text("模型")
                    if provider.models.isEmpty {
                        TextField("模型 ID", text: $selection.model)
                    } else {
                        Picker("模型", selection: $selection.model) {
                            ForEach(provider.models, id: \.self) { Text($0).tag($0) }
                        }.labelsHidden()
                    }
                }
                GridRow {
                    Text("音色")
                    HStack {
                        if custom {
                            TextField("音色 ID", text: $selection.rawValue)
                            if !provider.presets.isEmpty {
                                Button("用预设") { selection.rawValue = provider.presets[0].id; custom = false }
                            }
                        } else {
                            Picker("音色", selection: $selection.rawValue) {
                                ForEach(selection.choices) { Text($0.name).tag($0.rawValue) }
                            }.labelsHidden()
                            Button("自定义") { selection.rawValue = ""; custom = true }
                        }
                        if provider.rates.count > 1 {
                            Picker("语速", selection: $rate) {
                                ForEach(provider.rates, id: \.self) { Text("\($0.description)×").tag($0) }
                            }.labelsHidden().frame(width: 76)
                        }
                    }
                }
                GridRow {
                    Text("API Key")
                    SecureField(stored ? "已保存 · 留空沿用" : "粘贴到此处，存入 Mac 钥匙串", text: $key)
                        .disableAutocorrection(true)
                }
            }.textFieldStyle(.roundedBorder)
            .onChange(of: selection) { _, _ in refresh() }
            .onChange(of: key) { _, _ in saved = false; error = "" }
            Text(provider.help).foregroundStyle(.secondary).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            Divider()
            Text("提交的文字会发给所选平台，可能计费。本机明文保留 50 条回复。")
                .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Text("右键菜单栏波形，复制对话指令发给 Skydive 即可开聊。")
                .font(.system(size: 12)).foregroundStyle(mint)
            if !error.isEmpty { Text(error).foregroundStyle(.orange) }
            else if saved {
                Text(model.issue?.message ?? "设置已保存 · " + model.phase.rawValue)
                    .foregroundStyle(model.issue == nil ? mint : Color.orange)
            }
            HStack {
                if stored {
                    Button(confirming ? "确认移除 Key" : "移除 Key") {
                        if confirming {
                            do { try Credential.delete(selection); key = ""; model.clear(); refresh() }
                            catch { self.error = VoiceIssue.keychain.message }
                        } else { confirming = true }
                    }.buttonStyle(.plain).foregroundStyle(confirming ? Color.orange : Color.secondary)
                    if confirming { Button("取消") { confirming = false }.buttonStyle(.plain) }
                }
                Spacer()
                if model.busy { Button("停止", action: model.stop) }
                else { Button("保存并试听") { save(play: true) } }
                Button("完成") { save(play: false) }.buttonStyle(.borderedProminent)
            }
        }
        .padding(24).frame(width: 440)
        .font(.system(size: 13)).preferredColorScheme(.dark)
        .tint(Color(red: 0.03, green: 0.47, blue: 0.38))
        .onAppear { refresh() }
        .onDisappear { key = "" }
    }
}
