import XCTest
@testable import SimCore

final class SimCoreTests: XCTestCase {
    func testFib() {
        XCTAssertEqual(fib(0), 0)
        XCTAssertEqual(fib(10), 55)
        XCTAssertEqual(fib(50), 12586269025)
    }
}
