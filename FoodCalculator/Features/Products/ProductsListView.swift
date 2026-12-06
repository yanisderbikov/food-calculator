import SwiftData
import SwiftUI

/// Справочник продуктов.
struct ProductsListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Product.name) private var products: [Product]

    @State private var editing: Product?
    @State private var isCreating = false
    @State private var blockedDeletion: Product?
    @State private var search = ""

    var body: some View {
        List {
            ForEach(filtered) { product in
                Button {
                    editing = product
                } label: {
                    ProductRow(product: product)
                }
                .tint(.primary)
                .swipeActions {
                    DeleteSwipeButton { delete(product) }
                }
            }
        }
        .overlay {
            if products.isEmpty {
                ContentUnavailableView(
                    "Нет продуктов",
                    systemImage: "carrot",
                    description: Text("Добавь продукт и укажи его БЖУ на 100 г.")
                )
            } else if filtered.isEmpty {
                ContentUnavailableView.search(text: trimmedSearch)
            }
        }
        .searchable(text: $search, prompt: "Поиск продукта")
        .navigationTitle("Продукты")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Новый продукт", systemImage: "plus") { isCreating = true }
            }
        }
        .sheet(isPresented: $isCreating) {
            ProductFormView(product: nil, initialName: trimmedSearch)
        }
        .sheet(item: $editing) { product in
            ProductFormView(product: product)
        }
        .alert(
            "Продукт используется в рецептах",
            isPresented: Binding(get: { blockedDeletion != nil }, set: { if !$0 { blockedDeletion = nil } }),
            presenting: blockedDeletion
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { product in
            Text("Сначала убери «\(product.name)» из рецептов: \(recipeNames(for: product)).")
        }
    }

    private var trimmedSearch: String {
        search.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var filtered: [Product] {
        products.filter { $0.matches(search: trimmedSearch) }
    }

    private func delete(_ product: Product) {
        if product.usages.isEmpty {
            context.delete(product)
        } else {
            blockedDeletion = product
        }
    }

    private func recipeNames(for product: Product) -> String {
        Set(product.usages.compactMap { $0.recipe?.name }).sorted().joined(separator: ", ")
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        ProductsListView()
    }
    .modelContainer(SampleData.previewContainer)
}
#endif
