import SwiftUI

@main
struct WatchNetTestApp: App {
    @StateObject private var runner = TestRunner()

    var body: some Scene {
        WindowGroup {
            ContentView(runner: runner)
                .onAppear { runner.loadHistory() }
        }
    }
}
