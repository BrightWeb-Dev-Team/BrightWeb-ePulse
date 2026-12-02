import SwiftUI
import UserNotifications

@main
struct QuoteTimetableApp: App {
    @StateObject private var bluetooth = BluetoothStore()
    @StateObject private var settings = ScheduleSettingsStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(bluetooth)
                .environmentObject(settings)
        }
    }
}
