import XCTest
import AppKit
import SwiftUI
@testable import Vitals

@MainActor
final class RenderDashboard: XCTestCase {
    func testRender() throws {
        guard let out = ProcessInfo.processInfo.environment["RENDER_OUT"] else { throw XCTSkip() }
        let now = Date()
        let gb = 1_073_741_824.0
        let volumes = [
            Volume(id: "/", name: "Macintosh HD", total: 994 * gb, free: 412 * gb),
            Volume(id: "/Volumes/Backup", name: "Backup", total: 2000 * gb, free: 150 * gb)
        ]
        let history = (0...60).map { index in
            let i = Double(index)
            return Snapshot(
                cpu: 0.11 + 0.08 * sin(i / 4) + (index % 11 == 0 ? 0.38 : 0),
                memoryUsed: (14.8 + 0.2 * sin(i / 10)) * gb,
                memoryTotal: 24 * gb,
                compressed: 2.1 * gb,
                swapUsed: 9.4 * gb,
                swapTotal: 10 * gb,
                network: Traffic(incoming: 16_000 + 10_000 * sin(i / 3), outgoing: 4_000 + 2_000 * cos(i / 4)),
                disk: Traffic(incoming: 2_400_000 + (index % 10 == 0 ? 5_000_000 : 600_000 * sin(i / 5)),
                              outgoing: 800_000 + 400_000 * cos(i / 4)),
                volumes: volumes,
                timestamp: now.addingTimeInterval(Double(index - 60) * 2)
            )
        }
        for scheme in [ColorScheme.light, .dark] {
            let view = DashboardView(store: VitalsStore(history: history))
                .environment(\.colorScheme, scheme)
                .background(scheme == .dark ? Color(white: 0.16) : Color(white: 0.96))
            // Host native controls in a window without ordering it onto the desktop.
            _ = NSApplication.shared
            let host = NSHostingView(rootView: view)
            let size = host.fittingSize
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                                  styleMask: .borderless, backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
            try png.write(to: URL(fileURLWithPath: out + "-\(scheme == .dark ? "dark" : "light").png"))
        }
    }
}
