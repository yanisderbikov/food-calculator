import SwiftUI

struct RootView: View {
    enum AppTab: Hashable {
        case diary, progress, recipes, quickAdd
    }

    @State private var selection: AppTab = .diary
    @State private var isQuickAdding = false

    var body: some View {
        TabView(selection: tabSelection) {
            Tab("Дневник", systemImage: "fork.knife", value: .diary) {
                DiaryView()
            }
            Tab("Прогресс", systemImage: "chart.bar.xaxis", value: .progress) {
                ProgressTabView()
            }
            Tab("Рецепты", systemImage: "book.closed", value: .recipes) {
                RecipesView()
            }
            // До iOS 26 «+» — обычная вкладка: отдельной кнопки рядом с таб-баром там нет.
            if !Self.hasFloatingQuickAdd {
                Tab("Быстро добавить", systemImage: "plus", value: .quickAdd) {
                    Color.clear
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if #available(iOS 26, *) {
                QuickAddFloatingButton { isQuickAdding = true }
            }
        }
        .sheet(isPresented: $isQuickAdding) {
            AddMealView(day: .now)
        }
    }

    /// На iOS 26 таб-бар — плавающая капсула, справа от неё есть место для круглой кнопки.
    private static var hasFloatingQuickAdd: Bool {
        if #available(iOS 26, *) { true } else { false }
    }

    /// Выбор «вкладки» быстрого добавления не переключает экран, а открывает шит.
    private var tabSelection: Binding<AppTab> {
        Binding {
            selection
        } set: { newValue in
            if newValue == .quickAdd {
                isQuickAdding = true
            } else {
                selection = newValue
            }
        }
    }
}

/// Круглая стеклянная «+» того же размера, что кнопки в навбаре (44 pt),
/// по центру высоты таб-бара справа.
@available(iOS 26, *)
private struct QuickAddFloatingButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Быстро добавить")
        // Капсула таб-бара (~62 pt) чуть заходит за нижнюю безопасную зону:
        // сдвигаем кнопку 44 pt так, чтобы их центры совпали по высоте.
        .padding(.trailing, 10)
        .offset(y: 4)
    }
}

#if DEBUG
#Preview {
    RootView()
        .modelContainer(SampleData.previewContainer)
}
#endif
