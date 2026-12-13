import SwiftUI

/// Карточка распознанного приёма пищи: позиции с весом, БЖУ, степенью обработки и оценкой.
/// Вес меняется кнопками ±, тап по позиции — подробности и правка, долгое нажатие — убрать.
/// После записи карточку можно так же править и удалять — изменения сразу уходят в дневник.
struct DraftCard: View {
    let draft: AssistantModel.Draft
    var onChange: ([FoodCandidate]) -> Void
    var onSave: () -> Void
    var onDiscard: () -> Void
    var onSaveToProducts: (FoodCandidate) -> Void

    @State private var editingIndex: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(methodTitle, systemImage: methodIcon)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let score = draft.items.averageScore {
                    ScoreBadge(score: score, size: 30)
                }
            }

            ForEach(Array(draft.items.enumerated()), id: \.element.id) { index, item in
                itemRow(item, index: index)
                if index < draft.items.count - 1 { Divider() }
            }

            let total = draft.items.totalNutrition
            HStack {
                Text("Итого \(total.kcal.formattedKcal) ккал").font(.headline).monospacedDigit()
                Spacer()
                Text(total.macrosLine).font(.footnote).foregroundStyle(.secondary).monospacedDigit()
            }

            if draft.isSaved {
                HStack {
                    Label("Записано в дневник", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Button("Удалить", systemImage: "trash", role: .destructive, action: onDiscard)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            } else {
                HStack {
                    Button("Убрать", role: .destructive, action: onDiscard)
                        .buttonStyle(.bordered)
                    Spacer()
                    Button("Записать", systemImage: "checkmark", action: onSave)
                        .buttonStyle(.borderedProminent)
                        .disabled(draft.items.allSatisfy { $0.grams <= 0 })
                }
            }
        }
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
        .sheet(item: Binding(
            get: { editingIndex.map(EditingIndex.init) },
            set: { editingIndex = $0?.value }
        )) { editing in
            NavigationStack {
                FoodDetailView(candidate: itemBinding(editing.value), onSaveToProducts: onSaveToProducts) {
                    editingIndex = nil
                    remove(at: editing.value)
                }
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Готово") { editingIndex = nil }
                        }
                    }
            }
        }
    }

    private func itemRow(_ item: FoodCandidate, index: Int) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Button {
                editingIndex = index
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(item.displayName).font(.subheadline.weight(.semibold)).lineLimit(2)
                        if item.source.isApproximate, !item.needsReview {
                            Image(systemName: "sparkles").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    if item.needsReview {
                        Label(reviewHint(item), systemImage: "exclamationmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    HStack(spacing: 6) {
                        NovaBadge(nova: item.nova)
                        Text("\(item.nutrition.kcal.formattedKcal) ккал · \(item.nutrition.macrosLine)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            HStack(spacing: 4) {
                stepButton("minus", delta: -step(item), index: index)
                Text("\(item.grams.formattedAmount) г")
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .frame(minWidth: 52)
                stepButton("plus", delta: step(item), index: index)
            }
        }
        .contextMenu {
            Button("Изменить", systemImage: "pencil") { editingIndex = index }
            Button("Убрать", systemImage: "trash", role: .destructive) { remove(at: index) }
        }
    }

    private func reviewHint(_ item: FoodCandidate) -> String {
        let heard = item.heardAs.map { "«\($0)»" } ?? "это"
        if item.per100g.kcal <= 0 { return "Не нашёл \(heard) — нажми, чтобы ввести БЖУ" }
        return "Услышал \(heard) — проверь, \(item.source.title)"
    }

    private func remove(at index: Int) {
        var items = draft.items
        guard items.indices.contains(index) else { return }
        items.remove(at: index)
        onChange(items)
    }

    private func step(_ item: FoodCandidate) -> Double {
        item.grams >= 200 ? 50 : (item.grams >= 50 ? 25 : 10)
    }

    private func stepButton(_ symbol: String, delta: Double, index: Int) -> some View {
        Button {
            var items = draft.items
            // Меньше шага не опускаемся: чтобы убрать позицию — долгое нажатие → «Убрать».
            items[index].grams = max(step(items[index]), items[index].grams + delta)
            onChange(items)
        } label: {
            Image(systemName: symbol)
                .font(.caption.weight(.bold))
                .frame(width: 28, height: 28)
                .background(.background.tertiary, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(delta > 0 ? "Больше" : "Меньше")
    }

    private func itemBinding(_ index: Int) -> Binding<FoodCandidate> {
        Binding(
            get: { draft.items.indices.contains(index) ? draft.items[index] : draft.items[0] },
            set: { newValue in
                var items = draft.items
                guard items.indices.contains(index) else { return }
                items[index] = newValue
                onChange(items)
            }
        )
    }

    private var methodTitle: String {
        switch draft.method {
        case .voice: "Голосом"
        case .photo: "По фото"
        case .barcode: "По штрихкоду"
        case .manual: "Вручную"
        }
    }

    private var methodIcon: String {
        switch draft.method {
        case .voice: "waveform"
        case .photo: "camera"
        case .barcode: "barcode.viewfinder"
        case .manual: "hand.tap"
        }
    }
}

private struct EditingIndex: Identifiable {
    let value: Int
    var id: Int { value }
}
