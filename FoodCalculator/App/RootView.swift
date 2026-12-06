import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            DiaryView()
                .tabItem { Label("Дневник", systemImage: "fork.knife") }

            RecipesView()
                .tabItem { Label("Рецепты", systemImage: "book.closed") }
        }
    }
}

#if DEBUG
#Preview {
    RootView()
        .modelContainer(SampleData.previewContainer)
}
#endif
