import SwiftUI

@MainActor
final class VitalsStore: ObservableObject {
    nonisolated static let historyDuration: TimeInterval = 120
    @Published private(set) var history: [Snapshot]
    @Published var paused = false
    var snapshot: Snapshot { history.last ?? initial }

    private let initial = Snapshot()
    private let sampler = SystemSampler()
    private var task: Task<Void, Never>?

    init(history: [Snapshot] = []) {
        self.history = history
    }

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if !self.paused {
                    let sample = await self.sampler.sample()
                    if !self.paused {
                        let cutoff = sample.timestamp.addingTimeInterval(-Self.historyDuration)
                        self.history = self.history.filter { $0.timestamp >= cutoff } + [sample]
                    }
                }
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}
