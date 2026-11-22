import SwiftUI
import AppKit

struct DashboardView: View {
    @ObservedObject var store: VitalsStore
    @AppStorage("showCPUInMenuBar") private var showCPU = true

    private var sample: Snapshot { store.snapshot }
    private static let hostName = Host.current().localizedName ?? "This Mac"

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            VStack(spacing: 9) {
                usage
                swap
            }
            Rectangle().fill(.primary.opacity(0.12)).frame(height: 1)
            activity
            Rectangle().fill(.primary.opacity(0.12)).frame(height: 1)
            storage
        }
        .padding(18)
        .frame(width: 396)
        .task { store.start() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Vitals").font(.system(size: 19, weight: .semibold))
                Text(Self.hostName + " · Up " + Format.uptime(ProcessInfo.processInfo.systemUptime))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            HStack(spacing: 5) {
                Circle()
                    .fill(store.paused ? Color.orange : store.history.isEmpty ? Color.secondary : Color.green)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
                Text(store.paused ? "Paused" : store.history.isEmpty ? "Sampling" : "Live")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
            options
        }
    }

    private var options: some View {
        Menu {
            Button(store.paused ? "Resume Monitoring" : "Pause Monitoring") { store.paused.toggle() }
            Toggle("Show CPU in Menu Bar", isOn: $showCPU)
            Divider()
            Button("Open Activity Monitor") {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
            }
            Divider()
            Button("Quit Vitals") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 28, height: 28)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Vitals Options")
        .help("Vitals Options")
    }

    private var usage: some View {
        HStack(spacing: 0) {
            UsageReadout(title: "CPU", value: Format.percent(sample.cpu),
                         detail: "\(ProcessInfo.processInfo.activeProcessorCount) logical cores",
                         trace: SignalTrace(history: store.history, ceiling: 1, value: { $0.cpu }))
            Rectangle().fill(.primary.opacity(0.12)).frame(width: 1).padding(.vertical, 13)
            UsageReadout(title: "Memory", value: Format.bytes(sample.memoryUsed),
                         detail: "of " + Format.bytes(sample.memoryTotal) + " RAM",
                         trace: SignalTrace(history: store.history, ceiling: 1, value: { $0.memoryFraction }))
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 11))
    }

    private var swap: some View {
        HStack(spacing: 7) {
            Text("Swap").fontWeight(.medium)
            Text(sample.swapUsed.map { Format.bytes($0) + " used" } ?? "—")
                .monospacedDigit()
            Spacer(minLength: 4)
            if let compressed = sample.compressed {
                Text(Format.bytes(compressed) + " compressed")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .font(.caption)
        .padding(.horizontal, 2)
        .accessibilityElement(children: .combine)
        .help(sample.swapTotal.map { Format.bytes($0) + " allocated for swap" } ?? "Swap allocation unavailable")
    }

    private var activity: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Activity").font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("Last 2 min").font(.caption).foregroundStyle(.secondary)
            }
            TransferRow(title: "Network", labels: ("Down", "Up"), history: store.history, traffic: \.network)
            TransferRow(title: "Disk I/O", labels: ("Read", "Write"), history: store.history, traffic: \.disk)
        }
    }

    private var storage: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Storage").font(.system(size: 12, weight: .semibold))
            if sample.volumes.isEmpty {
                Text(store.history.isEmpty ? "Checking mounted volumes…" : "Volume information unavailable")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if sample.volumes.count > 3 {
                ScrollView { volumeRows.padding(.trailing, 8) }
                    .frame(height: 126)
            } else {
                volumeRows
            }
        }
    }

    private var volumeRows: some View {
        VStack(spacing: 10) {
            ForEach(sample.volumes) { volume in
                VolumeMeter(volume: volume)
            }
        }
    }
}

private struct UsageReadout: View {
    let title: String
    let value: String
    let detail: String
    let trace: SignalTrace

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 29, weight: .medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(detail).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            trace.frame(height: 29).padding(.top, 5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .accessibilityElement(children: .combine)
    }
}

private struct TransferRow: View {
    let title: String
    let labels: (String, String)
    let history: [Snapshot]
    let traffic: KeyPath<Snapshot, Traffic?>

    var body: some View {
        let current = history.last?[keyPath: traffic]
        HStack(spacing: 9) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 58, alignment: .leading)
            VStack(spacing: 5) {
                reading(labels.0, rate: current?.incoming, dashed: false)
                reading(labels.1, rate: current?.outgoing, dashed: true)
            }
            .frame(width: 132)
            SignalTrace(history: history,
                        value: { $0[keyPath: traffic]?.incoming },
                        secondary: { $0[keyPath: traffic]?.outgoing })
                .frame(height: 30)
        }
        .accessibilityElement(children: .combine)
    }

    private func reading(_ label: String, rate: Double?, dashed: Bool) -> some View {
        HStack(spacing: 5) {
            Canvas { context, size in
                var line = Path()
                line.move(to: CGPoint(x: 1, y: size.height / 2))
                line.addLine(to: CGPoint(x: size.width - 1, y: size.height / 2))
                context.stroke(line, with: .color(dashed ? .secondary : .accentColor),
                               style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: dashed ? [2, 3] : []))
            }
            .frame(width: 12, height: 6)
            .accessibilityHidden(true)
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 2)
            Text(Format.rate(rate))
                .fontWeight(.medium)
                .monospacedDigit()
                .fixedSize()
        }
        .font(.caption)
    }
}

private struct VolumeMeter: View {
    let volume: Volume

    private var usedFraction: Double { min(1, volume.used / volume.total) }
    private var fill: Color { usedFraction >= 0.95 ? .red : usedFraction >= 0.9 ? .orange : .primary.opacity(0.35) }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(volume.name)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(Format.bytes(volume.free) + " free of " + Format.bytes(volume.total))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .fixedSize()
            }
            GeometryReader { geometry in
                Capsule().fill(.primary.opacity(0.08))
                    .overlay(alignment: .leading) {
                        Capsule().fill(fill).frame(width: geometry.size.width * usedFraction)
                    }
            }
            .frame(height: 4)
            .accessibilityHidden(true)
        }
        .help(volume.name + " · " + volume.id)
        .accessibilityElement(children: .combine)
    }
}
