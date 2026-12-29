import Foundation
import AVFoundation

@main struct Probe {
    @MainActor static func main() async {
        guard CommandLine.arguments.count >= 2, CommandLine.arguments[1].hasSuffix(".wav"),
              !FileManager.default.fileExists(atPath: CommandLine.arguments[1]) else {
            print("请传入不存在的输出路径，扩展名为 .wav")
            exit(2)
        }
        let start = Date()
        var pcm = Data()
        let voice: Voice = CommandLine.arguments.contains("--tuanzi") ? .tuanzi : .yichen
        do {
            try await Speech.stream(Doubao.greeting, voice: voice, speed: 1.0) { chunk in
                if pcm.isEmpty { print("首段音频 \(Int(Date().timeIntervalSince(start)*1000)) ms") }
                pcm.append(chunk)
            }
            let fmt = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(Doubao.sampleRate),
                                    channels: 1, interleaved: true)!
            let count = AVAudioFrameCount(pcm.count / 2)
            let buffer = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: count)!
            buffer.frameLength = count
            pcm.copyBytes(to: UnsafeMutableRawBufferPointer(start: buffer.int16ChannelData![0], count: pcm.count))
            let dest = URL(fileURLWithPath: CommandLine.arguments[1])
            let file = try AVAudioFile(forWriting: dest, settings: fmt.settings, commonFormat: .pcmFormatInt16, interleaved: true)
            try file.write(from: buffer)
            print("已验证 \(voice.name)，\(count) 个采样点，\(Double(count)/fmt.sampleRate) 秒")
        } catch {
            print((error as? VoiceIssue ?? .offline).message)
            exit(1)
        }
    }
}
