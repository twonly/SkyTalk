import SwiftUI

struct HistoryView: View {
    @ObservedObject var model: Conversation
    let close: () -> Void
    @State private var confirm = false
    @State private var copied: UUID?
    private let highlight = Color(red: 0.46, green: 0.94, blue: 0.77)

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "clock.arrow.circlepath").foregroundStyle(highlight)
                Text("近期回复").font(.system(size: 15, weight: .semibold))
                Text("\(model.recent.count) / \(RecentStore.limit)").font(.system(size: 11)).foregroundStyle(.secondary)
                Spacer()
                if model.busy { Button("停止朗读", action: model.stop).foregroundStyle(highlight) }
                Button(action: close) { Image(systemName: "xmark").frame(width: 22, height: 22) }
                    .accessibilityLabel("关闭历史")
            }
            .padding(.horizontal, 16).frame(height: 51)
            Divider()
            if let error = model.storageIssue {
                Text(error).foregroundStyle(.orange).padding(10)
            }
            if model.recent.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "text.bubble").font(.system(size: 24))
                    Text("暂无回复").font(.system(size: 14))
                    Text("提交给声伴的文字会保存在这里").foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.recent) { entry in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 9) {
                                    Text(entry.date, format: .dateTime.month(.twoDigits).day(.twoDigits).hour().minute())
                                        .monospacedDigit().foregroundStyle(.secondary)
                                    Spacer()
                                    Button {
                                        let board = NSPasteboard.general
                                        board.clearContents()
                                        if board.setString(entry.text, forType: .string) { copied = entry.id }
                                        DispatchQueue.main.asyncAfter(deadline: .now()+1.3) {
                                            if copied == entry.id { copied = nil }
                                        }
                                    } label: { Image(systemName: copied == entry.id ? "checkmark" : "doc.on.doc").frame(width: 21, height: 21) }
                                        .help("复制文字").accessibilityLabel("复制文字")
                                    Button { model.remove(entry) } label: {
                                        Image(systemName: "trash").frame(width: 21, height: 21)
                                    }.help("删除这条回复").accessibilityLabel("删除这条回复")
                                    Button { model.replay(entry) } label: {
                                        Image(systemName: "play.fill").frame(width: 21, height: 21).foregroundStyle(highlight)
                                    }.help("用当前音色重播").accessibilityLabel("重播此条")
                                }
                                Text(entry.text).font(.system(size: 14)).lineSpacing(3)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                            }.padding(.horizontal, 17).padding(.vertical, 12)
                            Divider().padding(.horizontal, 16)
                        }
                    }
                }
            }
            Divider()
            HStack {
                if confirm {
                    Text("删除全部本机记录？")
                    Spacer()
                    Button("取消") { confirm = false }
                    Button("确认删除") { model.eraseHistory(); confirm = false }.foregroundStyle(.orange)
                } else {
                    Text("本机保存 · 重播可能重新合成").foregroundStyle(.secondary)
                    Spacer()
                    if model.storageIssue != nil || !model.recent.isEmpty {
                        Button("清空历史") { confirm = true }
                    }
                }
            }.padding(.horizontal, 16).frame(height: 42)
        }
        .buttonStyle(.plain)
        .font(.system(size: 12))
        .frame(width: 344, height: 398)
        .background(Color(red: 0.105, green: 0.115, blue: 0.13))
        .preferredColorScheme(.dark)
        .onExitCommand(perform: close)
        .onDisappear { confirm = false }
    }
}
