import Foundation

enum VoiceIssue: Error, Equatable {
    case noKey, keychain, badSettings, badEndpoint, invalidReply, sensitive, http(Int), synthesis, invalidStream, output, offline

    var message: String {
        switch self {
        case .noKey: return "请到「语音设置」填写有效的 API Key。"
        case .keychain: return "无法访问钥匙串，请解锁后重试。"
        case .badSettings: return "请检查模型和音色 ID。"
        case .badEndpoint: return "请填写完整 HTTPS 接口地址，不含账号、参数或片段。"
        case .invalidReply: return "请输入 1 到 360 字的简短回复。"
        case .sensitive: return "疑似包含凭据、电话或链接，已拦截。请改成口头摘要。"
        case .http(401), .http(403): return "语音服务鉴权失败，请检查 Key 和音色权限。"
        case .http(429): return "语音服务请求过多或额度不足，请稍后再试。"
        case .http(let code): return "语音服务请求失败（HTTP \(code)）。请稍后重试。"
        case .synthesis: return "语音服务合成失败，请检查音色权限或额度。"
        case .invalidStream: return "语音服务返回的音频不完整，请重试。"
        case .output: return "无法播放，请检查 Mac 的声音输出。"
        case .offline: return "无法连接语音服务，请检查网络后重试。"
        }
    }
}

enum Reply {
    static func checked(_ raw: String) throws -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...360).contains(text.count), text.utf8.count <= 2400,
              text.rangeOfCharacter(from: .controlCharacters.subtracting(.whitespacesAndNewlines)) == nil else {
            throw VoiceIssue.invalidReply
        }
        // Defense in depth. This is not a general-purpose personal data detector.
        let markers = #"(?i)https?://|www\.|(?:api[_ -]?key|access[_ -]?token|密码|验证码|口令|密钥)\s*(?:[:：=]|是)|bearer\s+\S+|\bsk-[a-z0-9_-]{10,}|[a-z0-9_\-]{32,}|(?<!\d)1[3-9]\d{9}(?!\d)"#
        guard text.range(of: markers, options: .regularExpression) == nil else { throw VoiceIssue.sensitive }
        return text
    }
}

// A JSONL event may end halfway through a signed 16-bit PCM sample.
struct AudioStream {
    private var ready = false
    private var tail = Data()
    private var size = 0
    private(set) var finished = false

    mutating func consume(_ line: String) throws -> Data? {
        guard !line.isEmpty else { return nil }
        guard !finished, line.utf8.count < 2_097_152,
              let event = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else {
            throw VoiceIssue.invalidStream
        }
        switch event["event"] as? String {
        case "error": throw VoiceIssue.synthesis
        case "ready" where !ready: ready = true
        case "alignment" where ready: break
        case "audio" where ready:
            guard let payload = event["audio"] as? String, let bytes = Data(base64Encoded: payload),
                  !bytes.isEmpty else { throw VoiceIssue.invalidStream }
            size += bytes.count
            guard size <= 12 * 1024 * 1024 else { throw VoiceIssue.invalidStream }
            tail.append(bytes)
            let aligned = tail.count - tail.count % 2
            let pcm = tail.prefix(aligned)
            tail = Data(tail.dropFirst(aligned))
            return pcm.isEmpty ? nil : pcm
        case "final" where ready:
            guard event["reason"] as? String == "TTS_STREAM_FINAL_REASON_CLOSED",
                  event["is_final"] as? Bool == true, size > 0, tail.isEmpty else { throw VoiceIssue.invalidStream }
            finished = true
        default: throw VoiceIssue.invalidStream
        }
        return nil
    }
}

enum Doubao {
    static let sampleRate = 24_000
    static let greeting = "你好，我是声伴。今天想聊点什么？"
}
