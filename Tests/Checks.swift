import Foundation

@main struct Checks {
    static func expect(_ expected: VoiceIssue, _ operation: () throws -> Void) {
        do {
            try operation()
            fatalError("unexpected success")
        } catch { precondition(error as? VoiceIssue == expected) }
    }

    static func testTextAndRequest() throws {
        let answer = try Reply.checked("  天空为什么是蓝色的？ \n")
        precondition(answer == "天空为什么是蓝色的？")
        for text in ["", "\n", String(repeating: "音", count: 361), "\u{0}"] {
            expect(.invalidReply) { _ = try Reply.checked(text) }
        }
        for text in ["https://example.org", "验证码是 000000", "API Key=sample", "18600000000", "sk-examplefortests"] {
            expect(.sensitive) { _ = try Reply.checked(text) }
        }
        expect(.sensitive) { _ = try Speech.request("my-placeholder", voice: .yichen, speed: 1, key: "my-placeholder") }
        expect(.noKey) { _ = try Speech.request("你好", voice: .yichen, speed: 1, key: "x\r\n") }
        expect(.invalidReply) { _ = try Speech.request("你好", voice: .yichen, speed: 2.5, key: "test") }
        for voice in Voice.yichen.choices {
            let req = try Speech.request(answer, voice: voice, speed: 1.15, key: "placeholder")
            precondition(req.httpMethod == "POST" && req.url?.scheme == "https")
            precondition(req.url?.host == "voice.cn-beijing.volces.com")
            precondition(req.url!.path == "/api/v3/text-to-speech/\(voice.rawValue)/streaming")
            precondition(req.value(forHTTPHeaderField: "X-Api-Key") == "placeholder")
            precondition(!String(decoding: req.httpBody!, as: UTF8.self).contains("placeholder"))
            let payload = try JSONSerialization.jsonObject(with: req.httpBody!) as! [String:Any]
            precondition(payload["text"] as? String == answer && payload["language_code"] as? String == "zh")
            let config = payload["voice_settings"] as! [String:Any]
            precondition(config["speed"] as? Double == 1.15)
            precondition(config["fidelity_boost"] as? Bool == false)
        }
        print("通过 · 文字与敏感内容校验、请求地址、鉴权和音色")
    }

    static func testAudio() throws {
        var stream = AudioStream()
        let ready = #"{"event":"ready"}"#
        let final = #"{"event":"final","is_final":true,"reason":"TTS_STREAM_FINAL_REASON_CLOSED"}"#
        let byte = #"{"event":"audio","audio":"AQ=="}"#
        let more = #"{"event":"audio","audio":"AgME"}"#
        expect(.invalidStream) { _ = try stream.consume(byte) }
        expect(.invalidStream) { _ = try stream.consume("xyz") }
        expect(.synthesis) { _ = try stream.consume(#"{"event":"error","error":{"message":"test-private"}} "#) }
        _ = try stream.consume(ready)
        expect(.invalidStream) { _ = try stream.consume(ready) }
        expect(.invalidStream) { _ = try stream.consume(final) }
        expect(.invalidStream) { _ = try stream.consume(#"{"event":"audio","audio":"!!"}"#) }
        let empty = try stream.consume(byte)
        precondition(empty == nil)
        expect(.invalidStream) { _ = try stream.consume(final) }
        _ = try stream.consume(#"{"event":"alignment"}"#)
        let pcm = try stream.consume(more)
        precondition(pcm == Data([1,2,3,4]) && !stream.finished)
        expect(.invalidStream) { _ = try stream.consume(#"{"event":"final","is_final":true,"reason":"error"}"#) }
        _ = try stream.consume(final)
        precondition(stream.finished)
        expect(.invalidStream) { _ = try stream.consume(more) }
        print("通过 · 音频拼接、空音频、截断、错误帧和终止信号")
    }

    @MainActor static func wait(_ conversation: Conversation, for phase: Conversation.Phase) async throws {
        for _ in 0..<300 {
            if conversation.phase == phase { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        fatalError("状态异常 \(conversation.phase) → \(phase)")
    }

    @MainActor static func testTurns() async throws {
        let id = "local.skydivevoice.tests." + UUID().uuidString
        let config = UserDefaults(suiteName: id)!
        defer { config.removePersistentDomain(forName: id) }
        var requests = 0
        let c = Conversation(settings: config, silent: true) { text, _, _, send in
            requests += 1
            if text == "模拟断网" { throw URLError(.networkConnectionLost) }
            if text == "慢请求" { try? await Task.sleep(for: .seconds(1)) }
            let bytes = Data(repeating: 0, count: 12000)
            try send(bytes)
            try send(bytes)
        }
        c.draft = "密钥：演示"
        c.submit()
        precondition(c.phase == .error && c.issue == .sensitive && requests == 0 && c.draft.isEmpty)
        c.draft = "慢请求"
        c.submit()
        try await Task.sleep(for: .milliseconds(80))
        precondition(c.phase == .loading && requests == 1)
        c.draft = "第二轮"
        c.submit()
        try await wait(c, for: .playing)
        c.togglePause()
        try await Task.sleep(for: .milliseconds(650))
        precondition(c.phase == .paused && c.last?.text == "第二轮" && requests == 2)
        c.togglePause()
        try await wait(c, for: .done)
        c.replay()
        try await wait(c, for: .done)
        precondition(requests == 2)
        c.speed = 1.3
        c.replay()
        try await wait(c, for: .playing)
        precondition(requests == 3)
        c.stop()
        try await Task.sleep(for: .milliseconds(50))
        precondition(!c.busy && c.phase == .stopped)
        c.voice = .tuanzi
        c.replay()
        try await wait(c, for: .done)
        precondition(requests == 4)
        c.draft = "模拟断网"
        c.submit()
        try await wait(c, for: .error)
        precondition(c.issue == .offline)
        c.draft = "立刻清空"
        c.submit()
        c.clear()
        try await Task.sleep(for: .milliseconds(100))
        precondition(c.last == nil && c.draft.isEmpty && c.phase == .idle && requests == 5)
        let restored = Conversation(settings: config)
        precondition(restored.last == nil && restored.voice == .tuanzi && restored.speed == 1.3)
        print("通过 · 取消、打断、暂停、恢复、重播缓存、断网处理、清空与偏好")
    }

    @MainActor static func testRecent() async throws {
        let fs = FileManager.default
        let dir = fs.temporaryDirectory.appendingPathComponent("voice-test-" + UUID().uuidString)
        defer { try? fs.removeItem(at: dir) }
        let store = RecentStore(file: dir.appendingPathComponent("recent.json"))
        let c = Conversation(silent: true, store: store) { _, _, _, send in
            try send(Data(repeating: 0, count: 4800))
        }
        precondition(c.recent.isEmpty && c.storageIssue == nil)
        c.folded = true
        c.receive("  收起时的回答  ")
        try await wait(c, for: .done)
        precondition(c.folded && c.recent.first?.text == "收起时的回答")
        c.draft = "展开后的回答"
        c.submit()
        try await wait(c, for: .done)
        c.replay(c.recent[1])
        try await wait(c, for: .done)
        precondition(c.last?.text == "收起时的回答" && c.recent.count == 2)
        c.receive("密码是 000000")
        precondition(c.issue == .sensitive && c.recent.count == 2)
        c.clear()
        precondition(c.last == nil && c.recent.count == 2)
        let restored = Conversation(store: store)
        precondition(restored.recent == c.recent && restored.last == nil)
        let attrs = try fs.attributesOfItem(atPath: store.file.path)
        let folder = try fs.attributesOfItem(atPath: dir.path)
        precondition(attrs[.posixPermissions] as? Int == 0o600 && folder[.posixPermissions] as? Int == 0o700)
        restored.remove(restored.recent[0])
        let remaining = try store.load()
        precondition(remaining.count == 1 && remaining[0].text == "收起时的回答")
        restored.eraseHistory()
        precondition(restored.recent.isEmpty && !fs.fileExists(atPath: store.file.path))
        try store.save((0..<55).map { RecentReply(text: "第 \($0) 条") })
        let fifty = try store.load()
        precondition(fifty.count == 50 && fifty[49].text == "第 49 条")
        let invalid = Data("corrupt".utf8)
        try invalid.write(to: store.file)
        let damaged = Conversation(silent: true, store: store) { _,_,_,_ in throw VoiceIssue.offline }
        damaged.receive("没保存的回答")
        try await wait(damaged, for: .error)
        let raw = try Data(contentsOf: store.file)
        precondition(raw == invalid && damaged.storageIssue != nil)
        damaged.eraseHistory()
        precondition(damaged.recent.isEmpty && damaged.storageIssue == nil)
        print("通过 · 收起朗读、历史恢复、权限、50 条上限、重播不重复、删除与异常保护")
    }

    static func main() async throws {
        try testTextAndRequest()
        try Adapters.check()
        try testAudio()
        try await testTurns()
        try await testRecent()
    }
}
