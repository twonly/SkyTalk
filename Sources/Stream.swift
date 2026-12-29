import Foundation

/// Frame and validate audio before sending it to the player. All adapters
/// deliver little-endian signed 16-bit 24 kHz mono, with a bounded reply size.
struct PCMBuffer {
    private var residual = Data()
    private(set) var total = 0
    private(set) var finished = false

    mutating func add(_ bytes: Data) throws -> Data? {
        guard !finished, total + bytes.count <= 12 * 1024 * 1024 else { throw VoiceIssue.invalidStream }
        total += bytes.count
        residual.append(bytes)
        let count = residual.count - residual.count % 2
        guard count > 0 else { return nil }
        let result = Data(residual.prefix(count))
        residual = Data(residual.dropFirst(count))
        return result
    }
    mutating func end() throws {
        guard !finished, total > 0, residual.isEmpty else { throw VoiceIssue.invalidStream }
        finished = true
    }
}

struct EventStream {
    let provider: Provider
    private var pcm = PCMBuffer()
    private var doubao = AudioStream()
    init(_ provider: Provider) { self.provider = provider }
    var finished: Bool { provider == .doubao ? doubao.finished : pcm.finished }

    mutating func line(_ original: String) throws -> Data? {
        guard !finished, original.utf8.count < 2_097_152 else { throw VoiceIssue.invalidStream }
        if provider == .doubao { return try doubao.consume(original) }
        var text = original.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty || text.hasPrefix(":") || ["event:", "id:", "retry:"].contains(where: text.hasPrefix) { return nil }
        if text.hasPrefix("data:") { text.removeFirst(5) }
        guard let event = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else {
            throw VoiceIssue.invalidStream
        }
        switch provider {
        case .qwen:
            if let code = event["code"] as? String, !code.isEmpty { throw VoiceIssue.synthesis }
            guard let output = event["output"] as? [String: Any] else { throw VoiceIssue.synthesis }
            let audio = output["audio"] as? [String: Any]
            var data: Data?
            if let value = audio?["data"] as? String, !value.isEmpty {
                guard let chunk = Data(base64Encoded: value) else { throw VoiceIssue.invalidStream }
                data = try pcm.add(chunk)
            }
            if output["finish_reason"] as? String == "stop" { try pcm.end() }
            return data
        case .minimax:
            if let base = event["base_resp"] as? [String: Any], base["status_code"] as? Int != 0 {
                throw VoiceIssue.synthesis
            }
            guard let data = event["data"] as? [String: Any] else { throw VoiceIssue.invalidStream }
            switch data["status"] as? Int {
            case 1:
                guard let hex = data["audio"] as? String else { throw VoiceIssue.invalidStream }
                return try pcm.add(Self.decodeHex(hex))
            case 2:
                // The last event may repeat all prior chunks. Never play it twice.
                try pcm.end()
                return nil
            default: throw VoiceIssue.invalidStream
            }
        case .openai:
            switch event["type"] as? String {
            case "response.output_audio.delta":
                guard let value = event["delta"] as? String, let chunk = Data(base64Encoded: value) else {
                    throw VoiceIssue.invalidStream
                }
                return try pcm.add(chunk)
            case "error": throw VoiceIssue.synthesis
            case "response.done":
                guard let result = event["response"] as? [String: Any],
                      result["status"] as? String == "completed" else { throw VoiceIssue.synthesis }
                try pcm.end()
                return nil
            default: return nil
            }
        default: throw VoiceIssue.invalidStream
        }
    }
    static func decodeHex(_ s: String) throws -> Data {
        func nibble(_ c: UInt8) throws -> UInt8 {
            switch c {
            case 48...57: c - 48
            case 65...70: c - 55
            case 97...102: c - 87
            default: throw VoiceIssue.invalidStream
            }
        }
        var data = Data(capacity: s.utf8.count / 2)
        var input = s.utf8.makeIterator()
        while let first = input.next() {
            guard let second = input.next() else { throw VoiceIssue.invalidStream }
            data.append(try nibble(first) << 4 | nibble(second))
        }
        return data
    }
}
