import SwiftData
import SwiftUI

/// Создание/редактирование продукта: название и БЖУ + ккал на 100 г.
struct ProductFormView: View {
    let product: Product?
    var onSave: (Product) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var protein: Double?
    @State private var fat: Double?
    @State private var carbs: Double?
    @State private var kcal: Double?

    init(product: Product?, initialName: String = "", onSave: @escaping (Product) -> Void = { _ in }) {
        self.product = product
        self.onSave = onSave
        _name = State(initialValue: product?.name ?? initialName)
        _protein = State(initialValue: product?.proteinPer100g)
        _fat = State(initialValue: product?.fatPer100g)
        _carbs = State(initialValue: product?.carbsPer100g)
        _kcal = State(initialValue: product?.kcalPer100g)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название", text: $name)
                }

                Section {
                    NumberFieldRow(title: "Белки", value: $protein, unit: "г")
                    NumberFieldRow(title: "Жиры", value: $fat, unit: "г")
                    NumberFieldRow(title: "Углеводы", value: $carbs, unit: "г")
                    NumberFieldRow(title: "Калории", value: $kcal, unit: "ккал", placeholder: estimatedKcal.formattedKcal)
                } header: {
                    Text("На 100 г")
                } footer: {
                    Text("Если калории не указаны, посчитаем по БЖУ: 4 × Б + 9 × Ж + 4 × У.")
                }
            }
            .navigationTitle(product == nil ? "Новый продукт" : "Продукт")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save)
                        .disabled(!canSave)
                }
            }
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var estimatedKcal: Double {
        Nutrition.estimatedKcal(protein: protein ?? 0, fat: fat ?? 0, carbs: carbs ?? 0)
    }

    private var canSave: Bool {
        let values = [protein, fat, carbs, kcal].compactMap { $0 }
        return !trimmedName.isEmpty && values.allSatisfy { $0 >= 0 } && [protein, fat, carbs].allSatisfy { $0 != nil }
    }

    private func save() {
        let target = product ?? Product(name: trimmedName, proteinPer100g: 0, fatPer100g: 0, carbsPer100g: 0, kcalPer100g: 0)
        if product == nil { context.insert(target) }
        target.name = trimmedName
        target.proteinPer100g = protein ?? 0
        target.fatPer100g = fat ?? 0
        target.carbsPer100g = carbs ?? 0
        target.kcalPer100g = kcal ?? estimatedKcal
        onSave(target)
        dismiss()
    }
}

#if DEBUG
#Preview {
    ProductFormView(product: nil, initialName: "Гречка")
        .modelContainer(SampleData.previewContainer)
}
#endif
