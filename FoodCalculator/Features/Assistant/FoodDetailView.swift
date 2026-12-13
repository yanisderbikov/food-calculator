import SwiftData
import SwiftUI

/// Подробно о распознанном продукте: состав, степень обработки, оценка и из чего она сложилась.
/// Здесь же можно поправить вес и БЖУ и сохранить продукт в свой справочник.
struct FoodDetailView: View {
    @Binding var candidate: FoodCandidate
    var onSaveToProducts: ((FoodCandidate) -> Void)?
    var onRemove: (() -> Void)?

    @State private var savedToProducts = false

    var body: some View {
        Form {
            Section {
                HStack(alignment: .center, spacing: 14) {
                    ScoreBadge(score: candidate.score.value, size: 56)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(candidate.displayName).font(.headline)
                        Text(candidate.score.grade.title)
                            .font(.subheadline)
                            .foregroundStyle(candidate.score.grade.color)
                        Text(candidate.source.title)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                Text(candidate.score.reasons.joined(separator: " · ").capitalizedFirst)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Степень обработки") {
                HStack {
                    NovaBadge(nova: candidate.nova)
                    Text(candidate.nova?.title ?? "Неизвестно")
                }
                if let nova = candidate.nova {
                    Text(nova.explanation).font(.footnote).foregroundStyle(.secondary)
                }
                if !candidate.novaMarkers.isEmpty {
                    LabeledContent("Признаки", value: candidate.novaMarkers.prefix(8).joined(separator: ", "))
                        .font(.footnote)
                }
                if !candidate.additives.isEmpty {
                    LabeledContent("Добавки", value: candidate.additives.prefix(12).joined(separator: ", "))
                        .font(.footnote)
                }
                if let grade = candidate.nutriScore {
                    LabeledContent("Nutri-Score", value: grade.uppercased())
                }
            }

            Section {
                LabeledContent("Съел") {
                    HStack(spacing: 4) {
                        TextField("0", value: $candidate.grams, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                        Text("г").foregroundStyle(.secondary)
                    }
                }
                MacroSummaryView(nutrition: candidate.nutrition)
            } header: {
                Text("Порция")
            } footer: {
                if candidate.source.isApproximate {
                    Text("Значения оценены встроенной моделью на iPhone — это приблизительно. Поправь, если знаешь точнее.")
                }
            }

            Section("На 100 г") {
                NumberFieldRow(title: "Белки", value: binding(\.protein), unit: "г")
                NumberFieldRow(title: "Жиры", value: binding(\.fat), unit: "г")
                NumberFieldRow(title: "Углеводы", value: binding(\.carbs), unit: "г")
                NumberFieldRow(title: "Калории", value: binding(\.kcal), unit: "ккал")
            }

            if let ingredients = candidate.ingredientsText {
                Section("Состав") {
                    Text(ingredients).font(.footnote)
                }
            }

            if let onSaveToProducts, candidate.source != .myProduct, candidate.source != .myRecipe {
                Section {
                    Button(savedToProducts ? "Сохранено в продукты" : "Сохранить в мои продукты",
                           systemImage: savedToProducts ? "checkmark" : "tray.and.arrow.down") {
                        onSaveToProducts(candidate)
                        savedToProducts = true
                    }
                    .disabled(savedToProducts)
                }
            }

            if let onRemove {
                Section {
                    Button("Убрать из приёма пищи", systemImage: "trash", role: .destructive, action: onRemove)
                }
            }
        }
        .navigationTitle(candidate.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func binding(_ keyPath: WritableKeyPath<Nutrition, Double>) -> Binding<Double?> {
        Binding(
            get: { candidate.per100g[keyPath: keyPath] },
            set: { candidate.per100g[keyPath: keyPath] = $0 ?? 0 }
        )
    }
}
