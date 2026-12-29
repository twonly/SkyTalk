import Foundation

/// Deterministic fixtures. No network requests and no secrets.
enum Adapters {
    static func check() throws {
        let text = "今天天气不错。"
        let dummy = "not-a-real-secret"
        var ids = Set<String>()
        for p in Provider.allCases {
            let v = p.initial
            if p == .compatible { continue }
            precondition(!v.choices.isEmpty && !p.models.isEmpty)
            for model in p.models {
                for var voice in v.choices {
                    voice.model = model
                    ids.insert(p.id + voice.rawValue)
                    let r = try Speech.request(text, voice: voice, speed: 1, key: dummy)
                    let url = r.url!
                    precondition(!url.absoluteString.contains(dummy))
                    precondition(url.scheme == (p == .openai ? "wss" : "https"))
                    let header = p == .elevenlabs ? "xi-api-key" : (p == .doubao ? "X-Api-Key" : "Authorization")
                    precondition(r.value(forHTTPHeaderField: header) == (header == "Authorization" ? "Bearer " : "") + dummy)
                    if p == .openai {
                        let frames = try Speech.realtimeMessages(text, voice: voice, speed: 1)
                        precondition(frames.count == 2 && frames[0].contains(voice.rawValue) && frames[1].contains(text))
                        precondition(url.host == "api.openai.com" && r.httpBody == nil)
                    } else {
                        precondition(r.httpMethod == "POST")
                        let body = String(decoding: r.httpBody!, as: UTF8.self)
                        precondition(!body.contains(dummy) && body.contains(text) && body.contains(model))
                        if p == .qwen { precondition(r.value(forHTTPHeaderField: "X-DashScope-SSE") == "enable") }
                        if p == .minimax { precondition(body.contains("exclude_aggregated_audio")) }
                        if p == .elevenlabs { precondition(url.query == "output_format=pcm_24000") }
                    }
                }
            }
        }
        precondition(ids.count == 38)
        var voice = Provider.compatible.initial
        voice.rawValue = "test-voice"
        voice.model = "lab/example-v2"
        for bad in ["http://a.invalid/v1", "https://user@a.invalid/s", "https://a.invalid/s?key=x",
                    "https://a.invalid/s#x", "https://a.invalid", "bad"] {
            voice.endpoint = bad
            Checks.expect(.badEndpoint) { _ = try voice.url() }
        }
        voice.endpoint = "https://example.org/v1/audio/speech"
        let original = try Credential.service(for: voice)
        let official = try Credential.service(for: Provider.openai.initial)
        let request = try Speech.request(text, voice: voice, speed: 1, key: dummy)
        let payload = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
        precondition(payload["response_format"] as? String == "pcm")
        voice.endpoint += "/v2"
        let changed = try Credential.service(for: voice)
        precondition(original != changed && original != official)
        voice = Provider.doubao.initial
        voice.rawValue = "../attacker/path"
        Checks.expect(.badSettings) { _ = try voice.url() }

        var q = EventStream(.qwen)
        _ = try q.line("event: result")
        let a = try q.line(#"data: {"output":{"audio":{"data":"AQID"},"finish_reason":"null"}}"#)
        let b = try q.line(#"data: {"output":{"audio":{"data":"BA=="},"finish_reason":"stop"}}"#)
        precondition(a == Data([1,2]) && b == Data([3,4]) && q.finished)
        var m = EventStream(.minimax)
        let c = try m.line(#"data: {"data":{"status":1,"audio":"00aBff09"},"base_resp":{"status_code":0}}"#)
        let d = try m.line(#"data: {"data":{"status":2,"audio":"00aBff09"}}"#)
        precondition(c == Data([0,171,255,9]) && d == nil && m.finished)
        Checks.expect(.invalidStream) { _ = try EventStream.decodeHex("abc") }
        Checks.expect(.invalidStream) { _ = try EventStream.decodeHex("ZZ") }
        var rt = EventStream(.openai)
        _ = try rt.line(#"{"type":"session.created"}"#)
        let bytes = try rt.line(#"{"type":"response.output_audio.delta","delta":"AQI="}"#)
        _ = try rt.line(#"{"type":"response.done","response":{"status":"completed"}}"#)
        precondition(bytes == Data([1,2]) && rt.finished)
        var error = EventStream(.openai)
        Checks.expect(.synthesis) { _ = try error.line(#"{"type":"response.done","response":{"status":"incomplete"}}"#) }
        var raw = PCMBuffer()
        Checks.expect(.invalidStream) { try raw.end() }
        _ = try raw.add(Data([1]))
        Checks.expect(.invalidStream) { try raw.end() }
        let joined = try raw.add(Data([2]))
        precondition(joined == Data([1,2]))
        try raw.end()
        Checks.expect(.invalidStream) { _ = try raw.add(Data([3])) }
        print("通过 · 5 个平台、38 个音色、兼容接口、Key 隔离与分段解码")
    }
}
