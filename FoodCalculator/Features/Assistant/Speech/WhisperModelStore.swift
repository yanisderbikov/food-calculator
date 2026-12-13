import Foundation
import Observation
import WhisperKit

/// Офлайн-распознавание речи Whisper через WhisperKit (github.com/argmaxinc/WhisperKit, MIT).
/// Модель бесплатно скачивается один раз с Hugging Face и дальше работает на iPhone без сети.
/// Пока модель не скачана, работает системное распознавание Apple (тоже бесплатно).
@MainActor
@Observable
final class WhisperModelStore {
    static let shared = WhisperModelStore()

    enum Variant: String, CaseIterable, Identifiable {
        case base = "openai_whisper-base"
        case small = "openai_whisper-small"

        var id: Self { self }

        var title: String {
            switch self {
            case .base: "Быстрая · ~140 МБ, хуже по-русски"
            case .small: "Точная · ~480 МБ"
            }
        }
    }

    enum State: Equatable {
        case notDownloaded
        case downloading(Double)
        case loading
        case ready
        case failed(String)
    }

    private(set) var state: State = .notDownloaded
    private var whisper: WhisperKit?

    private let folderKey = "whisperModelFolder"
    private let variantKey = "whisperModelVariant"

    var variant: Variant {
        UserDefaults.standard.string(forKey: variantKey).flatMap(Variant.init(rawValue:)) ?? .small
    }

    var isReady: Bool { state == .ready }

    private init() {
        if UserDefaults.standard.string(forKey: folderKey) != nil {
            Task { await load() }
        }
    }

    func download(_ variant: Variant) async {
        state = .downloading(0)
        do {
            let folder = try await WhisperKit.download(variant: variant.rawValue) { progress in
                let fraction = progress.fractionCompleted
                Task { @MainActor in self.state = .downloading(fraction) }
            }
            UserDefaults.standard.set(folder.path, forKey: folderKey)
            UserDefaults.standard.set(variant.rawValue, forKey: variantKey)
            await load()
        } catch {
            state = .failed("Не удалось скачать модель: \(error.localizedDescription)")
        }
    }

    func remove() {
        if let path = UserDefaults.standard.string(forKey: folderKey) {
            try? FileManager.default.removeItem(atPath: path)
        }
        UserDefaults.standard.removeObject(forKey: folderKey)
        whisper = nil
        state = .notDownloaded
    }

    private func load() async {
        guard let path = UserDefaults.standard.string(forKey: folderKey),
              FileManager.default.fileExists(atPath: path)
        else {
            state = .notDownloaded
            return
        }
        state = .loading
        do {
            let config = WhisperKitConfig(modelFolder: path, verbose: false, prewarm: true, load: true, download: false)
            whisper = try await WhisperKit(config)
            state = .ready
        } catch {
            state = .failed("Не удалось загрузить модель: \(error.localizedDescription)")
        }
    }

    /// Расшифровка записанного файла на русском. `nil`, если модель не готова.
    func transcribe(fileAt url: URL) async -> String? {
        guard let whisper else { return nil }
        var options = DecodingOptions()
        options.language = "ru"
        options.detectLanguage = false
        options.skipSpecialTokens = true
        options.withoutTimestamps = true
        let results = await whisper.transcribe(audioPaths: [url.path], decodeOptions: options)
        let text = results.first??.map(\.text).joined(separator: " ")
        return text?.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
