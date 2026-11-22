import SwiftUI

struct SignalTrace: View {
    let history: [Snapshot]
    var ceiling: Double? = nil
    let value: (Snapshot) -> Double?
    var secondary: ((Snapshot) -> Double?)? = nil

    var body: some View {
        Canvas { context, size in
            guard size.width > 4, size.height > 4 else { return }
            let plot = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
            var grid = Path()
            for y in [plot.minY, plot.midY, plot.maxY] {
                grid.move(to: CGPoint(x: plot.minX, y: y))
                grid.addLine(to: CGPoint(x: plot.maxX, y: y))
            }
            context.stroke(grid, with: .color(.primary.opacity(0.09)), lineWidth: 1)

            guard let end = history.last?.timestamp else { return }
            let primaryValues = history.map(value)
            let secondaryValues = secondary.map { history.map($0) }
            let peak = max(primaryValues.compactMap { $0 }.max() ?? 0,
                           secondaryValues?.compactMap { $0 }.max() ?? 0)
            let top = ceiling ?? max(1024, peak * 1.1)

            func draw(_ values: [Double?], color: Color, dash: [CGFloat]) {
                var line = Path()
                var previous: Date?
                var endpoint: CGPoint?
                for (sample, reading) in zip(history, values) {
                    let age = end.timeIntervalSince(sample.timestamp)
                    guard let reading, (0...VitalsStore.historyDuration).contains(age) else {
                        previous = nil
                        endpoint = nil
                        continue
                    }
                    let point = CGPoint(x: plot.maxX - plot.width * age / VitalsStore.historyDuration,
                                        y: plot.maxY - plot.height * min(1, max(0, reading / top)))
                    // Leave a gap where sampling stopped or a reading was unavailable.
                    if let previous, sample.timestamp.timeIntervalSince(previous) <= 6 {
                        line.addLine(to: point)
                    } else {
                        line.move(to: point)
                    }
                    previous = sample.timestamp
                    endpoint = point
                }
                context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round, dash: dash))
                if let endpoint {
                    let dot = CGRect(x: endpoint.x - 2, y: endpoint.y - 2, width: 4, height: 4)
                    context.fill(Path(ellipseIn: dot), with: .color(color))
                }
            }

            if let secondaryValues {
                draw(secondaryValues, color: .secondary, dash: [2, 3])
            }
            draw(primaryValues, color: .accentColor, dash: [])
        }
        .accessibilityHidden(true)
    }
}
