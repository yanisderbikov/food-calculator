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
            // Роль .search ставит кнопку отдельным кружком справа от таб-бара (iOS 26).
            // Это не вкладка: нажатие открывает быстрое добавление на сегодня.
            Tab("Быстро добавить", systemImage: "plus", value: .quickAdd, role: .search) {
                Color.clear
            }
        }
        .sheet(isPresented: $isQuickAdding) {
            AddMealView(day: .now)
        }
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

#if DEBUG
#Preview {
    RootView()
        .modelContainer(SampleData.previewContainer)
}
#endif
