import Foundation

enum Provider: String, CaseIterable, Codable, Identifiable {
    case doubao, qwen, minimax, openai, elevenlabs, compatible

    var id: String { rawValue }
    var title: String {
        switch self {
        case .doubao: "豆包语音"
        case .qwen: "阿里云百炼 · 千问"
        case .minimax: "MiniMax 中国"
        case .openai: "OpenAI Realtime"
        case .elevenlabs: "ElevenLabs"
        case .compatible: "OpenAI 兼容接口"
        }
    }

    var models: [String] {
        switch self {
        case .doubao: ["doubao-seed-tts-3.0"]
        case .qwen: ["qwen3-tts-flash"]
        case .minimax: ["speech-2.8-turbo", "speech-2.8-hd", "speech-2.6-turbo", "speech-2.6-hd"]
        case .openai: ["gpt-realtime-2.1-mini", "gpt-realtime-2.1"]
        case .elevenlabs: ["eleven_flash_v2_5", "eleven_multilingual_v2"]
        case .compatible: []
        }
    }

    var presets: [(id: String, label: String)] {
        switch self {
        case .doubao:
            return [
                ("male_ruyayichen", "儒雅逸辰"), ("female_tuanzi", "团子"),
                ("female_zhixingnv", "知性女声"), ("male_m191", "云舟"),
                ("female_wenrouxiaoya", "温柔小雅"), ("male_taocheng", "小天"),
                ("male_yangguangqingnian", "阳光青年"), ("male_shenyeboke", "深夜播客"),
                ("female_xiaoxue", "儿童绘本"), ("female_shaoergushi", "少儿故事"),
                ("male_liangsangmengzai", "亮嗓萌仔"), ("female_yingyujiaoxue", "Tina 老师")
            ].map { ("multi_" + $0.0 + "_v3_uranus_bigtts", $0.1) }
        case .qwen:
            return [("Cherry", "芊悦"), ("Serena", "苏瑶"), ("Ethan", "晨煦"),
                    ("Momo", "茉兔"), ("Vivian", "十三"), ("Bella", "萌宝")]
        case .minimax:
            return [("male-qn-qingse", "青涩青年"), ("male-qn-jingying", "精英青年"),
                    ("female-tianmei", "甜美女声"), ("female-chengshu", "成熟女声"),
                    ("Chinese (Mandarin)_Male_Announcer", "播报男声"),
                    ("Chinese (Mandarin)_Warm_Girl", "温暖少女")]
        case .openai:
            return ["marin", "cedar", "alloy", "ash", "ballad", "coral", "echo",
                    "sage", "shimmer", "verse"].map { ($0, $0.capitalized) }
        case .elevenlabs:
            return [("OZ0L6eISlOejga3XjDFt", "Talia"), ("gOupLcAkjEnguROwi4oS", "Darian"),
                    ("6WwXjDDEMyNmFG95zycZ", "Eldrin"), ("WQP7cQUF5aAS6Axh5yaa", "Elara")]
        case .compatible: return []
        }
    }

    var rates: [Double] {
        switch self {
        case .qwen: [1]
        case .elevenlabs: [0.7, 0.85, 1, 1.15, 1.2]
        default: [0.7, 0.85, 1, 1.15, 1.3, 1.5]
        }
    }
    var help: String {
        switch self {
        case .doubao: "开通豆包语音合成 3.0，粘贴语音控制台的 API Key。"
        case .qwen: "使用百炼北京地域的 Key。此接口使用模型默认语速。"
        case .minimax: "使用 MiniMax 中国站语音 API Key。"
        case .openai: "Realtime 为生成式语音，偶尔会改词。请告知听众声音由 AI 合成。"
        case .elevenlabs: "需要支持 PCM 24 kHz 和所选音色的套餐。"
        case .compatible: "填写可信的 HTTPS 完整地址。需返回 24 kHz 单声道 PCM。每个地址单独保存 Key。"
        }
    }
    var guide: String? {
        switch self {
        case .doubao: "https://docs.volcengine.com/docs/doubao-voice/quick-start-new-console?lang=zh"
        case .qwen: "https://help.aliyun.com/zh/model-studio/qwen-tts-api"
        case .minimax: "https://platform.minimax.cn/docs/api-reference/speech-t2a-http"
        case .openai: "https://developers.openai.com/api/docs/guides/text-to-speech"
        case .elevenlabs: "https://elevenlabs.io/docs/api-reference/text-to-speech/stream"
        case .compatible: nil
        }
    }

    var initial: Voice {
        Voice(provider: self, rawValue: presets.first?.id ?? "", model: models.first ?? "", endpoint: "")
    }
}

struct Voice: Hashable, Codable, Identifiable {
    let provider: Provider
    var rawValue: String
    var model: String
    var endpoint: String
    var id: String { rawValue }
    static let yichen = Provider.doubao.initial
    static let tuanzi = Provider.doubao.initial.choices[1]
    var choices: [Voice] {
        provider.presets.map { pair in
            var v = self
            v.rawValue = pair.id
            return v
        }
    }
    var name: String { provider.presets.first { $0.id == rawValue }?.label ?? "自定义" }
    var hasPreset: Bool { provider.presets.contains { $0.id == rawValue } }
    var defaultsKey: String { "profile." + provider.rawValue }

    static func saved(_ provider: Provider, _ defaults: UserDefaults) -> Voice {
        guard let data = defaults.data(forKey: provider.initial.defaultsKey),
              let value = try? JSONDecoder().decode(Voice.self, from: data),
              value.provider == provider, (try? value.url()) != nil else { return provider.initial }
        return value
    }

    func url() throws -> URL {
        func matches(_ field: String, _ pattern: String) -> Bool {
            !field.isEmpty && field.utf8.count <= 160 && !field.contains(where: { $0.isNewline }) &&
            field.range(of: pattern, options: .regularExpression) != nil
        }
        guard matches(model, #"^[A-Za-z0-9][A-Za-z0-9_./:-]*$"#),
              matches(rawValue, #"^[A-Za-z0-9][A-Za-z0-9_ .():/-]*$"#) else { throw VoiceIssue.badSettings }
        if provider == .doubao || provider == .elevenlabs {
            guard matches(rawValue, #"^[A-Za-z0-9_-]+$"#) else { throw VoiceIssue.badSettings }
        }
        if provider != .compatible, !endpoint.isEmpty { throw VoiceIssue.badSettings }
        let address: String
        switch provider {
        case .doubao: address = "https://voice.cn-beijing.volces.com/api/v3/text-to-speech/\(rawValue)/streaming"
        case .qwen: address = "https://dashscope.aliyuncs.com/api/v1/services/aigc/multimodal-generation/generation"
        case .minimax: address = "https://api.minimax.cn/v1/t2a_v2"
        case .openai:
            guard provider.models.contains(model) else { throw VoiceIssue.badSettings }
            address = "wss://api.openai.com/v1/realtime?model=\(model)"
        case .elevenlabs:
            address = "https://api.elevenlabs.io/v1/text-to-speech/\(rawValue)/stream?output_format=pcm_24000"
        case .compatible:
            guard endpoint.utf8.count <= 512, let target = URL(string: endpoint, encodingInvalidCharacters: false),
                  target.scheme == "https", let host = target.host, !host.isEmpty, target.user == nil,
                  target.password == nil, target.query == nil, target.fragment == nil,
                  !target.path.isEmpty, target.path != "/", !endpoint.contains("\\") else { throw VoiceIssue.badEndpoint }
            return target
        }
        guard let url = URL(string: address) else { throw VoiceIssue.badSettings }
        return url
    }
}
