import XCTest
@testable import SimApp

final class CounterTests: XCTestCase {
    func testStartsAtZero() {
        XCTAssertEqual(Counter().value, 0)
    }
    func testIncrement() {
        var c = Counter()
        c.increment()
        c.increment(by: 4)
        XCTAssertEqual(c.value, 5)
    }
    func testRunsOnSimulator() {
        #if targetEnvironment(simulator)
        XCTAssertTrue(true)
        #else
        XCTFail("expected to run on the iOS Simulator")
        #endif
    }
}
