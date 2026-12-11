import SwiftUI

@main
struct DayNightTimerApp: App {
    @State private var settings = TimerSettings.load()

    var body: some Scene {
        WindowGroup {
            ContentView(settings: $settings)
        }
    }
}
