import AVFoundation
import Observation
import Speech

/// Слушает микрофон и сразу показывает распознанный текст (системное распознавание Apple,
/// на устройстве, если iPhone это умеет). Параллельно пишет звук в файл: после остановки,
/// если скачана модель Whisper, итоговый текст уточняется ею — тоже на iPhone.
@MainActor
@Observable
final class VoiceRecorder {
    enum State: Equatable {
        case idle
        case listening
        case finishing
    }

    enum VoiceError: LocalizedError {
        case notAuthorized
        case unavailable

        var errorDescription: String? {
            switch self {
            case .notAuthorized: "Разреши доступ к микрофону и распознаванию речи в Настройках."
            case .unavailable: "Распознавание речи сейчас недоступно."
            }
        }
    }

    private(set) var state: State = .idle
    private(set) var transcript = ""
    /// Уровень громкости 0…1 — для анимации кнопки.
    private(set) var level: Double = 0

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var audioFile: AVAudioFile?
    private var fileURL: URL?
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ru-RU"))

    func start() async throws {
        guard state == .idle else { return }
        guard await Self.requestPermissions() else { throw VoiceError.notAuthorized }
        guard let recognizer, recognizer.isAvailable else { throw VoiceError.unavailable }

        transcript = ""
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        request.contextualStrings = ["грамм", "гречка", "творог", "куриная грудка", "овсянка", "ккал"]
        self.request = request

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)

        let url = FileManager.default.temporaryDirectory.appending(path: "voice-\(UUID().uuidString).caf")
        fileURL = url
        audioFile = try? AVAudioFile(forWriting: url, settings: format.settings)
        let file = audioFile

        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            try? file?.write(from: buffer)
            let level = Self.rms(buffer)
            Task { @MainActor in self?.level = level }
        }

        task = recognizer.recognitionTask(with: request) { [weak self] result, _ in
            guard let result else { return }
            let text = result.bestTranscription.formattedString
            Task { @MainActor in self?.transcript = text }
        }

        engine.prepare()
        try engine.start()
        state = .listening
    }

    /// Останавливает запись и возвращает итоговый текст.
    func stop() async -> String {
        guard state == .listening else { return transcript }
        state = .finishing
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()

        // Даём системному распознаванию дописать последние слова.
        try? await Task.sleep(for: .milliseconds(400))
        task?.finish()
        task = nil
        request = nil
        audioFile = nil
        level = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        var text = transcript
        if let url = fileURL {
            if WhisperModelStore.shared.isReady,
               let refined = await WhisperModelStore.shared.transcribe(fileAt: url), !refined.isEmpty {
                text = refined
                transcript = refined
            }
            try? FileManager.default.removeItem(at: url)
        }
        fileURL = nil
        state = .idle
        return text
    }

    func cancel() {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        task?.cancel()
        task = nil
        request = nil
        audioFile = nil
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
        fileURL = nil
        transcript = ""
        level = 0
        state = .idle
    }

    private static func requestPermissions() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    nonisolated private static func rms(_ buffer: AVAudioPCMBuffer) -> Double {
        guard let data = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<Int(buffer.frameLength) { sum += data[i] * data[i] }
        let rms = sqrt(sum / Float(buffer.frameLength))
        return min(1, Double(rms) * 12)
    }
}
