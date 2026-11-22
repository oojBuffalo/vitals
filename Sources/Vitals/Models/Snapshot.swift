import Foundation

struct Traffic: Sendable {
    var incoming: Double
    var outgoing: Double
}

struct Volume: Identifiable, Sendable {
    let id: String
    let name: String
    let total: Double
    let free: Double
    var used: Double { max(0, total - free) }
}

struct Snapshot: Sendable {
    var cpu: Double?
    var memoryUsed: Double?
    var memoryTotal = Double(ProcessInfo.processInfo.physicalMemory)
    var compressed: Double?
    var swapUsed: Double?
    var swapTotal: Double?
    var network: Traffic?
    var disk: Traffic?
    var volumes: [Volume] = []
    var timestamp = Date()

    var memoryFraction: Double? { memoryUsed.map { $0 / memoryTotal } }
}

struct CounterPair: Sendable {
    let incoming: UInt64
    let outgoing: UInt64
    func rate(since old: CounterPair, seconds: Double) -> Traffic? {
        guard seconds > 0, incoming >= old.incoming, outgoing >= old.outgoing else { return nil }
        return Traffic(incoming: Double(incoming - old.incoming) / seconds,
                       outgoing: Double(outgoing - old.outgoing) / seconds)
    }
}
