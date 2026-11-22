import Foundation

enum Format {
    static func bytes(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "—" }
        return ByteCountFormatter.string(fromByteCount: Int64(max(0, value)), countStyle: .memory)
    }
    static func rate(_ value: Double?) -> String { value.map { bytes($0) + "/s" } ?? "—" }
    static func percent(_ value: Double?) -> String { value.map { String(format: "%.0f%%", $0 * 100) } ?? "—" }
}

extension Format {
    static func uptime(_ seconds: TimeInterval) -> String {
        let m = Int(seconds) / 60, h = m / 60, d = h / 24
        return d > 0 ? "\(d)d \(h % 24)h" : h > 0 ? "\(h)h \(m % 60)m" : "\(m)m"
    }
}
