import SwiftUI

@main
struct VitalsApp: App {
    @StateObject private var store = VitalsStore()
    @AppStorage("showCPUInMenuBar") private var showCPU = true

    var body: some Scene {
        MenuBarExtra {
            DashboardView(store: store)
        } label: {
            // MenuBarExtra renders a Label icon-only; HStack shows both.
            HStack(spacing: 4) {
                Image(systemName: "waveform.path.ecg")
                if showCPU { Text(Format.percent(store.snapshot.cpu)).monospacedDigit() }
            }
                .task { store.start() }
                .accessibilityLabel("Vitals, CPU " + Format.percent(store.snapshot.cpu))
        }
        .menuBarExtraStyle(.window)
    }
}
