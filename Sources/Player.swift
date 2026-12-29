import Foundation
import AVFoundation

/// All device operations run on the main actor. Each answer owns a fresh queue.
/// A cancelled queue can never advance the next answer's playback state.
@MainActor final class Speaker {
    private let engine = AVAudioEngine()
    private let node = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: Double(Doubao.sampleRate), channels: 1)!
    private var pending = 0
    private var ended = false
    private var stopped = false
    private var started = false
    private var deviceWatch: NSObjectProtocol?
    private let completion: (VoiceIssue?) -> Void
    private let onLevel: (Float) -> Void

    init(silent: Bool = false, onLevel: @escaping (Float) -> Void, completion: @escaping (VoiceIssue?) -> Void) {
        self.completion = completion
        self.onLevel = onLevel
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        node.volume = silent ? 0 : 1
    }

    func push(_ data: Data) throws {
        guard !ended, !stopped, !data.isEmpty, data.count.isMultiple(of: 2) else { throw VoiceIssue.output }
        let frames = AVAudioFrameCount(data.count / 2)
        guard let audio = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let samples = audio.floatChannelData?[0] else { throw VoiceIssue.output }
        audio.frameLength = frames
        var peak: Float = 0
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            for i in 0..<Int(frames) {
                let signed = raw.loadUnaligned(fromByteOffset: i * 2, as: Int16.self)
                let value = Float(Int16(littleEndian: signed)) / 32768
                samples[i] = value
                peak = max(peak, abs(value))
            }
        }
        if !started {
            guard engine.outputNode.outputFormat(forBus: 0).channelCount > 0 else { throw VoiceIssue.output }
            do { try engine.start() } catch { throw VoiceIssue.output }
            deviceWatch = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange,
                object: engine, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, !self.stopped else { return }
                    self.stop()
                    self.completion(.output)
                }
            }
        }
        pending += 1
        let level = peak
        node.scheduleBuffer(audio, completionCallbackType: .dataPlayedBack) { @Sendable [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.stopped else { return }
                self.pending -= 1
                self.onLevel(level)
                self.checkDone()
            }
        }
        if !started {
            started = true
            node.play()
            onLevel(peak)
        }
    }

    func end() {
        ended = true
        checkDone()
    }

    private func checkDone() {
        if ended && pending == 0 && !stopped {
            stop()
            completion(nil)
        }
    }

    func pause() { node.pause() }
    func resume() throws {
        guard engine.isRunning, !stopped else { throw VoiceIssue.output }
        node.play()
    }

    func stop() {
        guard !stopped else { return }
        stopped = true
        if let deviceWatch { NotificationCenter.default.removeObserver(deviceWatch) }
        deviceWatch = nil
        node.stop()
        engine.stop()
    }
}
