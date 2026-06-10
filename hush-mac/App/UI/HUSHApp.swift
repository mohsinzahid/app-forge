import SwiftUI
import HUSHCore

@main
struct HUSHApp: App {
    @StateObject private var coordinator = EngineCoordinator()

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .environmentObject(coordinator)
        } label: {
            Image(systemName: coordinator.state == .running && coordinator.enabled
                  ? "waveform.badge.minus" : "waveform")
        }
        .menuBarExtraStyle(.window)
    }
}
