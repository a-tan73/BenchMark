import SwiftUI
import SwiftData

struct RootView: View {
    @Query private var goals: [Goal]

    var body: some View {
        if goals.isEmpty {
            OnboardingView()
        } else {
            TabView {
                HomeView()
                    .tabItem { Label("ホーム", systemImage: "house.fill") }
                HistoryView()
                    .tabItem { Label("履歴", systemImage: "list.bullet") }
                GoalSettingsView()
                    .tabItem { Label("目標", systemImage: "target") }
            }
        }
    }
}
