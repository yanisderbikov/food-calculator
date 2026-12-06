import SwiftUI

/// Красная кнопка «Удалить» для `.swipeActions` (полный свайп тоже удаляет).
struct DeleteSwipeButton: View {
    let action: () -> Void

    var body: some View {
        Button(role: .destructive) {
            withAnimation { action() }
        } label: {
            Label("Удалить", systemImage: "trash")
        }
    }
}
