import SwiftUI

/// Настройки ассистента: офлайн-модель Whisper, озвучка ответов, что умеет этот iPhone.
struct AssistantSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var whisper = WhisperModelStore.shared
    @State private var variant: WhisperModelStore.Variant = WhisperModelStore.shared.variant
    @State private var speakAnswers = Speaker.shared.isEnabled

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    whisperStatus
                } header: {
                    Text("Распознавание речи")
                } footer: {
                    Text("По умолчанию работает распознавание Apple. Модель Whisper (WhisperKit, open source) точнее понимает названия еды. Скачивается бесплатно один раз и дальше работает на iPhone без интернета.")
                }

                Section {
                    Toggle("Озвучивать ответы", isOn: $speakAnswers)
                        .onChange(of: speakAnswers) { _, value in Speaker.shared.isEnabled = value }
                }

                Section("Что работает на этом iPhone") {
                    capability("Apple Intelligence", isOn: OnDeviceAI.isAvailable,
                               detail: OnDeviceAI.isAvailable
                                   ? "Понимает свободные фразы и оценивает незнакомые блюда"
                                   : "Нет — фразы разбираются правилами, блюда ищутся во встроенном справочнике")
                    capability("Распознавание фото", isOn: true, detail: "Vision: штрихкод, текст упаковки, блюдо на тарелке")
                    capability("Open Food Facts", isOn: true, detail: "Бесплатная открытая база продуктов по штрихкоду (нужен интернет)")
                }
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private var whisperStatus: some View {
        switch whisper.state {
        case .notDownloaded, .failed:
            Picker("Модель Whisper", selection: $variant) {
                ForEach(WhisperModelStore.Variant.allCases) { Text($0.title).tag($0) }
            }
            Button("Скачать модель", systemImage: "arrow.down.circle") {
                Task { await whisper.download(variant) }
            }
            if case let .failed(message) = whisper.state {
                Text(message).font(.footnote).foregroundStyle(.red)
            }
        case let .downloading(progress):
            ProgressView("Скачиваю модель…", value: progress)
        case .loading:
            HStack {
                ProgressView()
                Text("Загружаю модель…")
            }
        case .ready:
            LabeledContent("Whisper", value: whisper.variant.title)
            Button("Удалить модель", role: .destructive) { whisper.remove() }
        }
    }

    private func capability(_ title: String, isOn: Bool, detail: String) -> some View {
        HStack(alignment: .top) {
            Image(systemName: isOn ? "checkmark.circle.fill" : "minus.circle")
                .foregroundStyle(isOn ? .green : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
