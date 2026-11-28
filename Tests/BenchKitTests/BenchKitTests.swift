import XCTest
@testable import BenchKit

final class BenchKitTests: XCTestCase {
    func testPrimes() {
        XCTAssertEqual(BenchKit.primes(upTo: 30), [2, 3, 5, 7, 11, 13, 17, 19, 23, 29])
        XCTAssertEqual(BenchKit.primes(upTo: 1_000_000).count, 78_498)
    }

    func testFib() {
        XCTAssertEqual(BenchKit.fib(10), 55)
        XCTAssertEqual(BenchKit.fib(90), 2_880_067_194_370_816_120)
    }

    func testHash() {
        XCTAssertEqual(BenchKit.sha(""), "cbf29ce484222325")
        XCTAssertNotEqual(BenchKit.sha("a"), BenchKit.sha("b"))
    }

    #if os(iOS)
    func testRunsOnSimulator() {
        XCTAssertNotNil(ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"])
    }
    #endif
}
