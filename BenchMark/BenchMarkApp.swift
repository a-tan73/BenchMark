import SwiftUI
import SwiftData

@main
struct BenchMarkApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [WorkoutSession.self, Goal.self])
    }
}
