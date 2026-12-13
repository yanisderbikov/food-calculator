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
            // Модель речи скачивается системой один раз — делаем это заранее, а не на первой фразе.
            .task { await model.recorder.prepare() }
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
                onChange: { model.update(draftID: draft.id, items: $0, context: context) },
                onSave: { model.save(draftID: draft.id, context: context) },
                onDiscard: { withAnimation { model.discard(draftID: draft.id, context: context) } },
                onSaveToProducts: { model.saveToMyProducts($0, context: context) }
            )
        }
    }

    // MARK: - Управление

    private var controls: some View {
        VStack(spacing: 12) {
            if model.recorder.state != .idle {
                Text(transcriptPlaceholder)
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                    .padding(.horizontal, 24)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }

            if isTyping {
                typingBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                voiceBar
                    .transition(.opacity)
            }
        }
        .padding(.top, 12)
        // Нижняя панель вкладок лежит поверх экрана — поднимаем кнопки над ней.
        // С клавиатурой панель вкладок спрятана, поэтому поле садится прямо на клавиатуру.
        .padding(.bottom, typingFocused ? 8 : BottomBar.reservedHeight)
        .frame(maxWidth: .infinity)
        .background {
            // Мягкий переход от ленты к кнопкам вместо серой плашки.
            LinearGradient(
                stops: [
                    .init(color: Color(.systemBackground).opacity(0), location: 0),
                    .init(color: Color(.systemBackground), location: 0.35),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
        .animation(.snappy, value: model.recorder.state)
        .animation(.snappy, value: isTyping)
    }

    /// Клавиатура · микрофон · камера — симметрично вокруг большой кнопки.
    private var voiceBar: some View {
        HStack(spacing: 36) {
            circleButton("keyboard", label: "Ввести текстом") {
                isTyping = true
                typingFocused = true
            }

            Button {
                Task { await model.toggleListening(context: context) }
            } label: {
                MicButtonLabel(state: model.recorder.state, level: model.recorder.level)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.recorder.state == .listening ? "Остановить запись" : "Сказать, что съел")

            circleButton("camera.viewfinder", label: "Снять еду или штрихкод") {
                isCameraPresented = true
            }
        }
    }

    /// Поле ввода как в «Сообщениях»: тонкая рамка-капсула, растёт до 5 строк,
    /// Return отправляет, кнопка ↑ появляется внутри поля, когда есть текст.
    private var typingBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Button {
                typingFocused = false
                isTyping = false
            } label: {
                Image(systemName: "mic.fill")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Color(.secondarySystemFill), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Говорить голосом")

            HStack(alignment: .bottom, spacing: 4) {
                TextField("Что съел?", text: $typedPhrase, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($typingFocused)
                    .submitLabel(.send)
                    .padding(.vertical, 8)
                    .onChange(of: typedPhrase) { _, value in
                        // В многострочном поле Return вставляет перенос — считаем его отправкой.
                        guard value.contains("\n") else { return }
                        typedPhrase = value.replacingOccurrences(of: "\n", with: " ")
                        sendTyped()
                    }
                if !trimmedTyped.isEmpty {
                    Button(action: sendTyped) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(Color.accentColor)
                    }
                    .padding(.bottom, 4)
                    .accessibilityLabel("Отправить")
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 4)
            .frame(minHeight: 36)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color(.separator), lineWidth: 0.5)
            )
            .animation(.snappy(duration: 0.2), value: trimmedTyped.isEmpty)
        }
        .padding(.horizontal, 12)
    }

    private func circleButton(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.medium))
                .foregroundStyle(.primary)
                .frame(width: 56, height: 56)
                .background(.background.secondary, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var trimmedTyped: String {
        typedPhrase.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var transcriptPlaceholder: String {
        let recorder = model.recorder
        if !recorder.transcript.isEmpty { return recorder.transcript }
        return switch recorder.state {
        case .preparing: "Готовлю распознавание…"
        case .finishing: "Дослушиваю…"
        default: "Слушаю…"
        }
    }

    private func sendTyped() {
        guard !trimmedTyped.isEmpty else { return }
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
            if state == .finishing || state == .preparing {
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
