import PhotosUI
import SwiftData
import SwiftUI

/// Главный экран: говоришь или снимаешь — приложение само понимает, что за еда,
/// считает БЖУ, оценивает степень обработки и записывает в дневник одним тапом
/// (или голосом: «да, записывай»).
struct AssistantView: View {
    @Environment(\.modelContext) private var context
    @State private var model = AssistantModel()
    @State private var isCameraPresented = false
    @State private var isSettingsPresented = false
    @State private var photoItem: PhotosPickerItem?
    @State private var typedPhrase = ""
    @State private var isTyping = false
    @FocusState private var typingFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        TodayHeader()
                        if model.turns.isEmpty {
                            hints
                        }
                        ForEach(model.turns) { turn in
                            turnView(turn).id(turn.id)
                        }
                        if model.isThinking {
                            ProgressView("Разбираюсь…")
                                .frame(maxWidth: .infinity)
                                .id("thinking")
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: model.turns.count) {
                    withAnimation { proxy.scrollTo(model.turns.last?.id, anchor: .bottom) }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { controls }
            .navigationTitle("Ассистент")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Настройки", systemImage: "gearshape") { isSettingsPresented = true }
                }
            }
            .fullScreenCover(isPresented: $isCameraPresented) {
                FoodCameraView { barcode in
                    Task { await model.handle(barcode: barcode, context: context) }
                } onPhoto: { image in
                    Task { await model.handle(photo: image) }
                }
            }
            .sheet(isPresented: $isSettingsPresented) {
                AssistantSettingsView()
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        await model.handle(photo: image)
                    }
                    photoItem = nil
                }
            }
        }
    }

    // MARK: - Подсказки

    private var hints: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Скажи, что съел, или сними еду")
                .font(.headline)
            ForEach([
                "«Съел 200 грамм гречки с курицей»",
                "«Два яйца, тост и капучино»",
                "«Сколько я сегодня съел?»",
                "«Удали последнее»",
            ], id: \.self) { example in
                Label(example, systemImage: "quote.bubble")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Label("Камера: штрихкод узнаётся сразу, без штрихкода — по фото блюда или этикетки", systemImage: "camera.viewfinder")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Лента

    @ViewBuilder
    private func turnView(_ turn: AssistantModel.Turn) -> some View {
        switch turn {
        case let .userSaid(_, text):
            Text(text)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 16))
                .frame(maxWidth: .infinity, alignment: .trailing)
        case let .reply(_, text):
            Text(text)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
                .frame(maxWidth: .infinity, alignment: .leading)
        case let .error(_, text):
            Label(text, systemImage: "exclamationmark.triangle")
                .font(.subheadline)
                .foregroundStyle(.orange)
                .padding(12)
                .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
        case let .draft(draft):
            DraftCard(
                draft: draft,
                onChange: { model.update(draftID: draft.id, items: $0) },
                onSave: { model.save(draftID: draft.id, context: context) },
                onDiscard: { withAnimation { model.discard(draftID: draft.id) } },
                onSaveToProducts: { model.saveToMyProducts($0, context: context) }
            )
        }
    }

    // MARK: - Управление

    private var controls: some View {
        VStack(spacing: 8) {
            if model.recorder.state != .idle {
                Text(model.recorder.transcript.isEmpty ? "Слушаю…" : model.recorder.transcript)
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal)
                    .transition(.opacity)
            }

            if isTyping {
                HStack {
                    TextField("Например: 150 г творога и банан", text: $typedPhrase)
                        .textFieldStyle(.roundedBorder)
                        .focused($typingFocused)
                        .submitLabel(.send)
                        .onSubmit(sendTyped)
                    Button("Отправить", systemImage: "arrow.up.circle.fill", action: sendTyped)
                        .labelStyle(.iconOnly)
                        .font(.title2)
                        .disabled(typedPhrase.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .padding(.horizontal)
            }

            HStack(spacing: 28) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.title2)
                        .frame(width: 52, height: 52)
                        .background(.background.secondary, in: Circle())
                }
                .accessibilityLabel("Выбрать фото")

                Button {
                    Task { await model.toggleListening(context: context) }
                } label: {
                    MicButtonLabel(state: model.recorder.state, level: model.recorder.level)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(model.recorder.state == .listening ? "Остановить запись" : "Сказать, что съел")

                Button {
                    isCameraPresented = true
                } label: {
                    Image(systemName: "camera.viewfinder")
                        .font(.title2)
                        .frame(width: 52, height: 52)
                        .background(.background.secondary, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Снять еду или штрихкод")
            }
            .overlay(alignment: .trailing) {
                Button {
                    withAnimation { isTyping.toggle() }
                    typingFocused = isTyping
                } label: {
                    Image(systemName: isTyping ? "keyboard.chevron.compact.down" : "keyboard")
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Ввести текстом")
                .offset(x: 56)
            }
        }
        .padding(.top, 8)
        // Нижняя панель вкладок лежит поверх экрана — поднимаем кнопки над ней.
        .padding(.bottom, BottomBar.reservedHeight)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .animation(.default, value: model.recorder.state)
    }

    private func sendTyped() {
        let phrase = typedPhrase
        typedPhrase = ""
        Task { await model.handle(phrase: phrase, context: context) }
    }
}

/// Большая кнопка микрофона: пульсирует в такт голосу.
private struct MicButtonLabel: View {
    let state: VoiceRecorder.State
    let level: Double

    var body: some View {
        ZStack {
            Circle()
                .fill(state == .listening ? Color.red : Color.accentColor)
                .frame(width: 76, height: 76)
                .scaleEffect(state == .listening ? 1 + level * 0.25 : 1)
                .animation(.easeOut(duration: 0.1), value: level)
            if state == .finishing {
                ProgressView().tint(.white)
            } else {
                Image(systemName: state == .listening ? "stop.fill" : "mic.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: 92, height: 92)
    }
}

/// Сводка за сегодня наверху ассистента: калории и средняя оценка еды.
private struct TodayHeader: View {
    @Query private var entries: [MealEntry]
    @Query(sort: \NutritionGoal.effectiveFrom) private var goals: [NutritionGoal]

    init() {
        let start = Calendar.current.startOfDay(for: .now)
        _entries = Query(filter: #Predicate<MealEntry> { $0.eatenAt >= start })
    }

    var body: some View {
        let nutrition = entries.map(\.nutrition).sum
        let score = QualityAnalytics.weightedScore(entries.map(\.analyticsEntry))
        let goal = goals.goal(on: .now)
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Сегодня").font(.caption).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(nutrition.kcal.formattedKcal)
                        .font(.title.weight(.semibold))
                        .monospacedDigit()
                    if let kcal = goal?.kcal {
                        Text("/ \(kcal.formattedKcal) ккал").foregroundStyle(.secondary)
                    } else {
                        Text("ккал").foregroundStyle(.secondary)
                    }
                }
                Text(nutrition.macrosLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer()
            if let score {
                VStack(spacing: 4) {
                    ScoreBadge(score: score, size: 48)
                    Text("качество").font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
    }
}

#if DEBUG
#Preview {
    AssistantView()
        .modelContainer(SampleData.previewContainer)
}
#endif
