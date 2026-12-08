import SwiftUI
import UIKit

@main
struct iInspectProApp: App {
    @StateObject private var store = InspectionStore()
    @StateObject private var l10n = LocalizationManager()
    @StateObject private var soundHaptics = SoundHapticsManager.shared

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(l10n)
                .environmentObject(soundHaptics)
                .preferredColorScheme(.dark)
        }
    }
}
