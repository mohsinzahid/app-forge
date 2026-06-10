import SwiftUI
import ServiceManagement
import HUSHCore

struct MenuView: View {
    @EnvironmentObject var coordinator: EngineCoordinator
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var installing = false
    @State private var installMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("HUSH").font(.headline)
                Spacer()
                Toggle("", isOn: $coordinator.enabled).toggleStyle(.switch).labelsHidden()
            }

            statusRow

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Strength")
                    Spacer()
                    Text("\(Int(coordinator.strength))").monospacedDigit().foregroundStyle(.secondary)
                }
                Slider(value: $coordinator.strength, in: 0...100, step: 1)
            }

            Picker("Microphone", selection: Binding(
                get: { coordinator.selectedMicUID ?? "" },
                set: { coordinator.selectedMicUID = $0.isEmpty ? nil : $0 }
            )) {
                Text("System Default").tag("")
                ForEach(coordinator.inputDevices) { dev in
                    Text(dev.name).tag(dev.uid)
                }
            }

            Toggle("Monitor (hear yourself)", isOn: $coordinator.monitor)

            meter

            Divider()

            Toggle("Launch at Login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, on in
                    do {
                        if on { try SMAppService.mainApp.register() }
                        else { try SMAppService.mainApp.unregister() }
                    } catch { launchAtLogin = SMAppService.mainApp.status == .enabled }
                }

            HStack {
                Button(coordinator.state == .running ? "Restart Engine" : "Start Engine") {
                    coordinator.start()
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(14)
        .frame(width: 280)
        .onAppear { coordinator.start() }
    }

    @ViewBuilder private var statusRow: some View {
        switch coordinator.state {
        case .running:
            Label("Active — select “HUSH 2ch” as mic in your call app",
                  systemImage: "checkmark.circle.fill")
                .font(.caption).foregroundStyle(.green)
        case .stopped:
            Label("Stopped", systemImage: "pause.circle").font(.caption)
        case .driverMissing:
            VStack(alignment: .leading, spacing: 6) {
                Label("Virtual mic driver not installed", systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.orange)
                Button(installing ? "Installing…" : "Install Driver…") {
                    installing = true
                    DriverInstaller.install { result in
                        installing = false
                        installMessage = result
                        coordinator.start()
                    }
                }.disabled(installing)
                if let msg = installMessage {
                    Text(msg).font(.caption2).foregroundStyle(.secondary)
                }
            }
        case .failed(let why):
            Label(why, systemImage: "xmark.octagon").font(.caption).foregroundStyle(.red)
        }
    }

    @ViewBuilder private var meter: some View {
        if let m = coordinator.metrics, coordinator.state == .running {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("Noise removed").font(.caption2).foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%.0f dB · voice %.0f%%", m.reductionDB, m.vad * 100))
                        .font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                }
                ProgressView(value: min(max(Double(m.reductionDB) / 40.0, 0), 1))
            }
        }
    }
}
