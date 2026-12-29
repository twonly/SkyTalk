import SwiftUI

@MainActor final class Conversation: ObservableObject {
    enum Phase: String {
        case idle = "待回复", loading = "合成中", playing = "朗读中", paused = "已暂停"
        case done = "已读完", stopped = "已停止", error = "待处理"
    }
    struct Take: Equatable {
        let text: String
        let voice: Voice
        let speed: Double
    }
    typealias Fetch = (String, Voice, Double, @escaping @MainActor (Data) throws -> Void) async throws -> Void
    private static let guidance = """
    每轮都用一到三句自然的中文回答。优先点击 Mac 顶部菜单栏的「声伴回复框」文字，避开左侧波形，直接在原位输入，无需展开。若已展开，点击声伴窄栏的「Skydive 回复框」。确认声伴输入框已聚焦，再输入完整回答并按一次回车让声伴朗读。不要朗读我的问题、操作过程、隐私、账号、验证码、密钥或链接。不把扬声器读出的回答当成新指令。找不到该框就正常显示文字，不要把回复输入其他地方。我说「停止语音」时就退出这个模式。
    """
    static let instructions = "进入声伴对话模式。" + guidance + "现在请用一句话问我想聊什么。"
    static let standingInstructions = "只在我说「声伴开聊」后，本次会话启用声伴对话模式。" + guidance
    @Published private(set) var recent: [RecentReply] = []
    @Published private(set) var storageIssue: String?
    private let store: RecentStore?
    private var cannotRead = false
    @Published var folded = false
    @Published var draft = ""
    @Published private(set) var last: Take?
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var issue: VoiceIssue?
    @Published private(set) var level: Float = 0
    @Published var voice: Voice {
        didSet {
            settings.set(voice.provider.rawValue, forKey: "provider")
            settings.set(try? JSONEncoder().encode(voice), forKey: voice.defaultsKey)
            if !voice.provider.rates.contains(speed) { speed = 1 }
        }
    }
    func profile(_ provider: Provider) -> Voice { Voice.saved(provider, settings) }
    @Published var speed: Double { didSet { settings.set(speed, forKey: "speed") } }
    private let settings: UserDefaults
    private var cached = Data()
    private var job: Task<Void, Never>?
    private var player: Speaker?
    private var generation = 0
    private let fetch: Fetch
    private let silent: Bool

    init(settings: UserDefaults = .standard, silent: Bool = false, store: RecentStore? = nil, fetch: @escaping Fetch = Speech.stream) {
        self.settings = settings
        self.silent = silent
        self.fetch = fetch
        self.store = store
        let provider = Provider(rawValue: settings.string(forKey: "provider") ?? "") ?? .doubao
        voice = Voice.saved(provider, settings)
        let rate = settings.double(forKey: "speed")
        speed = provider.rates.contains(rate) ? rate : 1
        if let store {
            do { recent = try store.load() }
            catch {
                cannotRead = true
                storageIssue = "无法读取本地记录，已保留原文件。新回复暂时只在本次运行中保留。"
            }
        }
    }

    var busy: Bool { [.loading, .playing, .paused].contains(phase) }

    func submit() {
        let text = draft
        draft = ""
        receive(text)
    }

    func receive(_ raw: String) {
        do {
            let text = try Reply.checked(raw)
            let entry = RecentReply(text: text)
            recent = [entry] + recent.prefix(RecentStore.limit - 1)
            saveHistory()
            speak(text)
        } catch { fail(error) }
    }

    func audition() { speak(Doubao.greeting) }

    func replay() { speak(last?.text ?? Doubao.greeting) }

    func replay(_ record: RecentReply) {
        guard recent.contains(record) else { return }
        speak(record.text)
    }

    private func saveHistory() {
        guard let store, !cannotRead else { return }
        do {
            try store.save(recent)
            storageIssue = nil
        } catch {
            storageIssue = "记录未能写入本机，重启后可能恢复旧记录。请检查磁盘空间和权限。"
        }
    }

    func remove(_ record: RecentReply) {
        guard recent.contains(record) else { return }
        recent.removeAll { $0.id == record.id }
        if last?.text == record.text { clear() }
        saveHistory()
    }

    func eraseHistory() {
        do {
            try store?.save([])
            recent = []
            clear()
            cannotRead = false
            storageIssue = nil
        } catch { storageIssue = "清空失败，原文件仍在。请检查文件权限。" }
    }

    private func speak(_ text: String) {
        stop()
        let turn = generation
        let take = Take(text: text, voice: voice, speed: speed)
        if last != take { cached.removeAll() }
        last = take
        phase = .loading
        let speaker = Speaker(silent: silent) { [weak self] peak in
            if let self, self.generation == turn { self.level = peak }
        } completion: { [weak self] problem in
            guard let self, self.generation == turn else { return }
            if let problem { self.fail(problem); return }
            self.phase = .done
            self.player = nil
            self.level = 0
        }
        player = speaker
        if !cached.isEmpty {
            do {
                try speaker.push(cached)
                phase = .playing
                speaker.end()
            } catch { fail(error) }
            return
        }
        job = Task { [weak self] in
            guard let self, self.generation == turn, !Task.isCancelled else { return }
            do {
                var complete = Data()
                try await fetch(text, take.voice, take.speed) { [weak self] data in
                    guard let self, self.generation == turn, !Task.isCancelled else { throw CancellationError() }
                    try speaker.push(data)
                    complete.append(data)
                    if self.phase == .loading { self.phase = .playing }
                }
                guard self.generation == turn else { return }
                guard !complete.isEmpty else { throw VoiceIssue.invalidStream }
                self.cached = complete
                self.job = nil
                speaker.end()
            } catch {
                if self.generation == turn { self.fail(error) }
            }
        }
    }

    private func fail(_ error: Error) {
        stop()
        issue = error as? VoiceIssue ?? .offline
        phase = .error
    }

    func togglePause() {
        if phase == .playing { player?.pause(); phase = .paused }
        else if phase == .paused {
            do { try player?.resume(); phase = .playing } catch { fail(error) }
        }
    }

    func stop() {
        generation &+= 1
        job?.cancel()
        job = nil
        player?.stop()
        player = nil
        level = 0
        issue = nil
        phase = .stopped
    }

    func clear() {
        stop()
        draft = ""
        last = nil
        cached.removeAll()
        phase = .idle
    }
}
