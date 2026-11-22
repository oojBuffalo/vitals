import XCTest
@testable import Vitals

final class MetricsTests: XCTestCase {
    func testRatesUseElapsedTime() {
        let rate = CounterPair(incoming: 5000, outgoing: 9000).rate(since: CounterPair(incoming: 1000, outgoing: 3000), seconds: 2)
        XCTAssertEqual(rate?.incoming, 2000)
        XCTAssertEqual(rate?.outgoing, 3000)
    }
    func testCounterResetDoesNotProduceSpike() {
        XCTAssertNil(CounterPair(incoming: 1, outgoing: 2).rate(since: CounterPair(incoming: 900, outgoing: 900), seconds: 2))
        XCTAssertNil(CounterPair(incoming: 1, outgoing: 2).rate(since: CounterPair(incoming: 0, outgoing: 0), seconds: 0))
    }
    func testLiveSampling() async throws {
        let sampler = SystemSampler()
        let first = await sampler.sample()
        XCTAssertNil(first.cpu)
        try await Task.sleep(for: .milliseconds(300))
        let second = await sampler.sample()
        let cpu = try XCTUnwrap(second.cpu)
        XCTAssertTrue((0...1).contains(cpu))
        let memory = try XCTUnwrap(second.memoryUsed)
        XCTAssertGreaterThan(memory, 0)
        XCTAssertLessThanOrEqual(memory, second.memoryTotal)
        XCTAssertNotNil(second.swapUsed)
        XCTAssertFalse(second.volumes.isEmpty)
        print("Live sample: CPU \(Format.percent(cpu)), RAM \(Format.bytes(memory)), swap \(Format.bytes(second.swapUsed)), disk \(Format.rate(second.disk?.incoming)) read, network \(Format.rate(second.network?.incoming)) down, \(second.volumes.count) volumes")
    }
}
