import SwiftData
import SwiftUI

/// Выбор продукта для рецепта с поиском. Если продукта нет — можно сразу создать.
struct ProductPickerView: View {
    let onPick: (Product) -> Void

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Product.name) private var products: [Product]

    @State private var search = ""
    @State private var isCreating = false

    var body: some View {
        NavigationStack {
            List {
                if !trimmedSearch.isEmpty, !hasExactMatch {
                    Section {
                        Button("Создать «\(trimmedSearch)»", systemImage: "plus") {
                            isCreating = true
                        }
                    }
                }

                Section {
                    ForEach(filtered) { product in
                        Button {
                            pick(product)
                        } label: {
                            ProductRow(product: product)
                        }
                        .tint(.primary)
                    }
                }
            }
            .overlay {
                if products.isEmpty, trimmedSearch.isEmpty {
                    ContentUnavailableView(
                        "Справочник пуст",
                        systemImage: "carrot",
                        description: Text("Введи название в поиске или нажми «+», чтобы добавить продукт.")
                    )
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Рис, курица…")
            .navigationTitle("Продукт")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Новый продукт", systemImage: "plus") { isCreating = true }
                }
            }
            .sheet(isPresented: $isCreating) {
                ProductFormView(product: nil, initialName: trimmedSearch) { product in
                    pick(product)
                }
            }
        }
    }

    private var trimmedSearch: String {
        search.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filtered: [Product] {
        guard !trimmedSearch.isEmpty else { return products }
        return products.filter { $0.name.localizedStandardContains(trimmedSearch) }
    }

    private var hasExactMatch: Bool {
        products.contains { $0.name.compare(trimmedSearch, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
    }

    private func pick(_ product: Product) {
        onPick(product)
        dismiss()
    }
}

struct ProductRow: View {
    let product: Product

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(product.name)
                Spacer()
                Text("\(product.kcalPer100g.formattedKcal) ккал")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Text("на 100 г: \(product.nutritionPer100g.macrosLine)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .contentShape(Rectangle())
    }
}

#if DEBUG
#Preview {
    ProductPickerView { _ in }
        .modelContainer(SampleData.previewContainer)
}
#endif
