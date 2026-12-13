import SwiftUI

enum AppTab: Hashable, CaseIterable, Identifiable {
    case assistant, diary, progress, recipes

    var id: Self { self }

    var title: String {
        switch self {
        case .assistant: "Ассистент"
        case .diary: "Дневник"
        case .progress: "Прогресс"
        case .recipes: "Рецепты"
        }
    }

    var systemImage: String {
        switch self {
        case .assistant: "mic"
        case .diary: "fork.knife"
        case .progress: "chart.bar.xaxis"
        case .recipes: "book.closed"
        }
    }
}

/// Корневой экран. `TabView` держит состояние вкладок, а системный таб-бар скрыт:
/// вместо него снизу одна группа «вкладки + «+»», выровненная по центру.
struct RootView: View {
    @State private var selection: AppTab = .assistant
    @State private var isQuickAdding = false
    @State private var isKeyboardVisible = false

    var body: some View {
        TabView(selection: $selection) {
            Tab(value: AppTab.assistant) {
                AssistantView().toolbar(.hidden, for: .tabBar)
            }
            Tab(value: AppTab.diary) {
                DiaryView().toolbar(.hidden, for: .tabBar)
            }
            Tab(value: AppTab.progress) {
                ProgressTabView().toolbar(.hidden, for: .tabBar)
            }
            Tab(value: AppTab.recipes) {
                RecipesView().toolbar(.hidden, for: .tabBar)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // С открытой клавиатурой панель вкладок не нужна и только мешает полю ввода.
            if !isKeyboardVisible {
                BottomBar(selection: $selection) { isQuickAdding = true }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardVisible = false
        }
        .sheet(isPresented: $isQuickAdding) {
            AddMealView(day: .now)
        }
    }
}

/// Нижняя панель во всю ширину: капсула с вкладками растягивается, круглая «+» — справа.
struct BottomBar: View {
    /// Сколько панель занимает над нижней безопасной зоной: 52 кнопка + 2·4 отступ капсулы + 4 снизу
    /// и небольшой зазор. Экраны со своими кнопками внизу поднимают их на эту высоту.
    static let reservedHeight: CGFloat = 72

    @Binding var selection: AppTab
    let onQuickAdd: () -> Void

    @Namespace private var selectionNamespace

    var body: some View {
        GlassGroup {
            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    ForEach(AppTab.allCases) { tab in
                        tabButton(tab)
                    }
                }
                .padding(4)
                .glassBackground(in: Capsule())

                Button(action: onQuickAdd) {
                    Image(systemName: "plus")
                        .font(.system(size: 19, weight: .medium))
                        .foregroundStyle(.primary)
                        .frame(width: 44, height: 44)
                        .contentShape(.circle)
                        .glassBackground(in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Быстро добавить")
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        return Button {
            withAnimation(.snappy) { selection = tab }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 19, weight: .medium))
                    .frame(height: 24)
                Text(tab.title)
                    .font(.caption2.weight(.medium))
            }
            .foregroundStyle(isSelected ? Color.accentColor : .primary)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background {
                if isSelected {
                    Capsule()
                        .fill(.quaternary)
                        .matchedGeometryEffect(id: "selection", in: selectionNamespace)
                }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Liquid Glass с запасным вариантом для iOS 18–25

private struct GlassGroup<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer { content }
        } else {
            content
        }
    }
}

private extension View {
    @ViewBuilder
    func glassBackground(in shape: some Shape) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            background(.bar, in: shape)
                .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
        }
    }
}

#if DEBUG
#Preview {
    RootView()
        .modelContainer(SampleData.previewContainer)
}
#endif
