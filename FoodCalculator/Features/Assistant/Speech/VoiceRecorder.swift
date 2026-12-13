import AVFoundation
import Observation
import Speech

/// Слушает микрофон и сразу показывает распознанный текст. Всё на iPhone и бесплатно:
/// - iOS 26+: новый движок Apple `SpeechAnalyzer` + `SpeechTranscriber` (модель скачивается
///   системой один раз и работает офлайн; на устройствах без него — `DictationTranscriber`,
///   движок клавиатурной диктовки);
/// - iOS 18–25: `SFSpeechRecognizer`.
/// Параллельно звук пишется в файл: если в настройках скачан Whisper, итоговый текст уточняется им.
@MainActor
@Observable
final class VoiceRecorder {
    enum State: Equatable {
        case idle
        case preparing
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
    private var audioFile: AVAudioFile?
    private var fileURL: URL?

    // iOS 26+
    private var modern: AnyObject?
    // iOS 18–25
    private var legacyRequest: SFSpeechAudioBufferRecognitionRequest?
    private var legacyTask: SFSpeechRecognitionTask?
    private var legacyFinal = false

    /// Заранее скачать модель речи, чтобы первая запись не ждала.
    func prepare() async {
        if #available(iOS 26.0, *) {
            _ = try? await ModernSpeechSession.makeModule()
        }
    }

    func start() async throws {
        guard state == .idle else { return }
        guard await AVAudioApplication.requestRecordPermission() else { throw VoiceError.notAuthorized }
        transcript = ""
        state = .preparing

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            let url = FileManager.default.temporaryDirectory.appending(path: "voice-\(UUID().uuidString).caf")
            fileURL = url
            audioFile = try? AVAudioFile(forWriting: url, settings: format.settings)

            var feed: ((AVAudioPCMBuffer) -> Void)?
            if #available(iOS 26.0, *), let session = try? await ModernSpeechSession.start(inputFormat: format, onText: { [weak self] text in
                self?.transcript = text
            }) {
                modern = session
                feed = session.feeder()
            } else {
                feed = try await startLegacy()
            }

            let file = audioFile
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 4096, format: format) { [weak self] buffer, _ in
                feed?(buffer)
                try? file?.write(from: buffer)
                let level = VoiceRecorder.rms(buffer)
                Task { @MainActor in self?.level = level }
            }

            engine.prepare()
            try engine.start()
            state = .listening
        } catch {
            cancel()
            throw error
        }
    }

    /// Останавливает запись и возвращает итоговый текст.
    func stop() async -> String {
        guard state == .listening else { return transcript }
        state = .finishing
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        level = 0

        if #available(iOS 26.0, *), let session = modern as? ModernSpeechSession {
            transcript = await session.finish()
        } else {
            await finishLegacy()
        }
        modern = nil
        audioFile = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        if let url = fileURL {
            if WhisperModelStore.shared.isReady,
               let refined = await WhisperModelStore.shared.transcribe(fileAt: url), !refined.isEmpty {
                transcript = refined
            }
            try? FileManager.default.removeItem(at: url)
        }
        fileURL = nil
        state = .idle
        return transcript
    }

    func cancel() {
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        if #available(iOS 26.0, *), let session = modern as? ModernSpeechSession {
            Task { await session.cancel() }
        }
        modern = nil
        legacyTask?.cancel()
        legacyTask = nil
        legacyRequest = nil
        audioFile = nil
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
        fileURL = nil
        transcript = ""
        level = 0
        state = .idle
    }

    // MARK: - iOS 18–25: SFSpeechRecognizer

    private func startLegacy() async throws -> (AVAudioPCMBuffer) -> Void {
        let authorized = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard authorized else { throw VoiceError.notAuthorized }
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ru-RU")), recognizer.isAvailable else {
            throw VoiceError.unavailable
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.addsPunctuation = true
        // Серверное распознавание Apple (бесплатно) заметно точнее старой офлайн-модели;
        // без сети система сама переключится на устройство.
        request.requiresOnDeviceRecognition = false
        request.contextualStrings = Self.contextualStrings
        legacyRequest = request
        legacyFinal = false

        legacyTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            Task { @MainActor in
                if let text { self?.transcript = text }
                if isFinal || error != nil { self?.legacyFinal = true }
            }
        }
        return { buffer in request.append(buffer) }
    }

    private func finishLegacy() async {
        legacyRequest?.endAudio()
        // Ждём финальный результат, но не дольше 2 секунд.
        for _ in 0..<20 where !legacyFinal {
            try? await Task.sleep(for: .milliseconds(100))
        }
        legacyTask?.finish()
        legacyTask = nil
        legacyRequest = nil
    }

    // MARK: - Общее

    /// Подсказки распознаванию: слова, которые часто говорят в дневнике еды.
    static let contextualStrings = [
        "грамм", "граммов", "килограмм", "миллилитров", "ккал", "гречка", "гречки", "овсянка", "овсянки",
        "творог", "творога", "куриная грудка", "курица", "рис", "макароны", "яйца", "банан", "яблоко",
        "кефир", "йогурт", "сырники", "капучино", "латте", "протеин", "булгур", "киноа", "авокадо",
    ]

    nonisolated static func rms(_ buffer: AVAudioPCMBuffer) -> Double {
        guard let data = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<Int(buffer.frameLength) { sum += data[i] * data[i] }
        let rms = sqrt(sum / Float(buffer.frameLength))
        return min(1, Double(rms) * 12)
    }
}

// MARK: - iOS 26+: SpeechAnalyzer

@available(iOS 26.0, *)
@MainActor
private final class ModernSpeechSession {
    private let analyzer: SpeechAnalyzer
    private let input: AsyncStream<AnalyzerInput>.Continuation
    private let converter: AVAudioConverter?
    private let analyzerFormat: AVAudioFormat
    private var resultsTask: Task<Void, Never>?
    private var finalized = ""
    private var volatile = ""

    private init(analyzer: SpeechAnalyzer, input: AsyncStream<AnalyzerInput>.Continuation, converter: AVAudioConverter?, analyzerFormat: AVAudioFormat) {
        self.analyzer = analyzer
        self.input = input
        self.converter = converter
        self.analyzerFormat = analyzerFormat
    }

    /// Модуль распознавания для русского + поток результатов (текст, финальный ли).
    /// Модель скачивается системой при первом вызове.
    static func makeModule() async throws -> (module: any SpeechModule, results: AsyncThrowingStream<(String, Bool), Error>)? {
        let russian = Locale(identifier: "ru-RU")
        let module: any SpeechModule
        let results: AsyncThrowingStream<(String, Bool), Error>

        if let locale = await SpeechTranscriber.supportedLocale(equivalentTo: russian) {
            let transcriber = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
            module = transcriber
            results = AsyncThrowingStream { continuation in
                let task = Task {
                    do {
                        for try await result in transcriber.results {
                            continuation.yield((String(result.text.characters), result.isFinal))
                        }
                        continuation.finish()
                    } catch {
                        continuation.finish(throwing: error)
                    }
                }
                continuation.onTermination = { _ in task.cancel() }
            }
        } else if let locale = await DictationTranscriber.supportedLocale(equivalentTo: russian) {
            let transcriber = DictationTranscriber(locale: locale, preset: .progressiveShortDictation)
            module = transcriber
            results = AsyncThrowingStream { continuation in
                let task = Task {
                    do {
                        for try await result in transcriber.results {
                            continuation.yield((String(result.text.characters), result.isFinal))
                        }
                        continuation.finish()
                    } catch {
                        continuation.finish(throwing: error)
                    }
                }
                continuation.onTermination = { _ in task.cancel() }
            }
        } else {
            return nil
        }

        if let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
            try await request.downloadAndInstall()
        }
        return (module, results)
    }

    static func start(inputFormat: AVAudioFormat, onText: @escaping @MainActor (String) -> Void) async throws -> ModernSpeechSession? {
        guard let (module, results) = try await makeModule(),
              let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module], considering: inputFormat)
        else { return nil }

        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream()
        let analyzer = SpeechAnalyzer(modules: [module])
        try await analyzer.prepareToAnalyze(in: format)
        let converter = inputFormat == format ? nil : AVAudioConverter(from: inputFormat, to: format)
        let session = ModernSpeechSession(analyzer: analyzer, input: continuation, converter: converter, analyzerFormat: format)

        session.resultsTask = Task { [weak session] in
            do {
                for try await (text, isFinal) in results {
                    guard let session else { return }
                    if isFinal {
                        session.finalized += text
                        session.volatile = ""
                    } else {
                        session.volatile = text
                    }
                    onText(session.text)
                }
            } catch {}
        }
        try await analyzer.start(inputSequence: stream)
        return session
    }

    var text: String {
        (finalized + volatile).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Функция для аудиопотока: переводит буфер микрофона в формат модели и отдаёт анализатору.
    nonisolated func feeder() -> (AVAudioPCMBuffer) -> Void {
        let converter = MainActor.assumeIsolated { self.converter }
        let format = MainActor.assumeIsolated { self.analyzerFormat }
        let input = MainActor.assumeIsolated { self.input }
        return { buffer in
            guard let converter else {
                input.yield(AnalyzerInput(buffer: buffer))
                return
            }
            let ratio = format.sampleRate / buffer.format.sampleRate
            let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 16
            guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return }
            var consumed = false
            var error: NSError?
            converter.convert(to: output, error: &error) { _, status in
                if consumed {
                    status.pointee = .noDataNow
                    return nil
                }
                consumed = true
                status.pointee = .haveData
                return buffer
            }
            if error == nil, output.frameLength > 0 {
                input.yield(AnalyzerInput(buffer: output))
            }
        }
    }

    func finish() async -> String {
        input.finish()
        try? await analyzer.finalizeAndFinishThroughEndOfInput()
        await resultsTask?.value
        return text
    }

    func cancel() async {
        input.finish()
        await analyzer.cancelAndFinishNow()
        resultsTask?.cancel()
    }
}
