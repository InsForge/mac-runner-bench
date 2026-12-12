import XCTest
@testable import Workload

final class CatalogTests: XCTestCase {
    func make(_ n: Int) -> Catalog {
        var c = Catalog()
        for i in 0..<n {
            c.add(Item(id: i, name: "item \(i)", price: Double((i * 7919) % 1000) / 10,
                       tags: ["t\(i % 5)", "u\(i % 7)"]))
        }
        return c
    }
    func testOrderIsInsertion() { XCTAssertEqual(make(50).items.keys.elements, Array(0..<50)) }
    func testTagIndex() { XCTAssertEqual(make(100).tagged("t3").map(\.id), stride(from: 3, to: 100, by: 5).map { $0 }) }
    func testReplaceMovesTags() {
        var c = make(10); c.add(Item(id: 3, name: "x", price: 1, tags: ["new"]))
        XCTAssertFalse(c.tagged("t3").contains { $0.id == 3 }); XCTAssertEqual(c.tagged("new").map(\.id), [3])
    }
    func testRecentIsBounded() { let c = make(100); XCTAssertEqual(c.recentItems.map(\.id), Array(84..<100)) }
    func testCheapest() {
        let c = make(200), got = c.cheapest(10)
        XCTAssertEqual(got.count, 10); XCTAssertEqual(got.map(\.price), got.map(\.price).sorted())
        XCTAssertEqual(got.first?.price, c.items.values.map(\.price).min())
    }
    func testPages() { let p = make(95).pages(of: 10); XCTAssertEqual(p.count, 10); XCTAssertEqual(p.last?.count, 5) }
    func testPairsSharingATag() { XCTAssertEqual(make(35).pairsSharingATag(), 35 * 34 / 2 - make(35).items.values.combinationsDisjoint()) }
    func testJSONRoundTrip() throws {
        let c = make(300), back = try Catalog.from(json: try c.json())
        XCTAssertEqual(Array(back.items.values), Array(c.items.values))
    }
    func testJSONIsStable() throws { XCTAssertEqual(try make(40).json(), try make(40).json()) }
    func testLargeCatalog() { let c = make(20_000); XCTAssertEqual(c.tagged("u6").count, 2857); XCTAssertEqual(c.cheapest(500).count, 500) }
}

extension Collection where Element == Item {
    func combinationsDisjoint() -> Int {
        var n = 0; let a = Array(self)
        for i in a.indices { for j in a.indices where j > i { if Set(a[i].tags).isDisjoint(with: a[j].tags) { n += 1 } } }
        return n
    }
}

final class StatsTests: XCTestCase {
    func testMeanMedian() { XCTAssertEqual(Stats.mean([1, 2, 3, 4]), 2.5); XCTAssertEqual(Stats.median([5, 1, 3]), 3); XCTAssertEqual(Stats.median([4, 1, 3, 2]), 2.5) }
    func testPercentile() { let xs = (1...100).map(Double.init); XCTAssertEqual(Stats.percentile(xs, 95), 95); XCTAssertEqual(Stats.percentile(xs, 50), 50); XCTAssertEqual(Stats.percentile([7], 95), 7) }
    func testStddev() { XCTAssertEqual(Stats.stddev([2, 4, 4, 4, 5, 5, 7, 9]), 2, accuracy: 1e-12) }
    func testMovingAverage() { XCTAssertEqual(Stats.movingAverage([1, 2, 3, 4, 5], window: 3), [2, 3, 4]) }
    func testPrimes() { XCTAssertEqual(Stats.primes(upTo: 30), [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]); XCTAssertEqual(Stats.primes(upTo: 2_000_000).count, 148_933) }
    func testDFTOfASine() {
        let n = 2048, xs = (0..<n).map { Double.sin(2 * Double.pi * 5 * Double($0) / Double(n)) }
        let mags = Stats.dft(xs).map(\.length)
        XCTAssertEqual(mags[5], Double(n) / 2, accuracy: 1e-6); XCTAssertEqual(mags[6], 0, accuracy: 1e-6)
    }
    func testDFTEnergy() {
        let n = 1500, xs = (0..<n).map { Double(($0 * 37) % 11) - 5 }
        let e = Stats.dft(xs).map { $0.lengthSquared }.reduce(0, +) / Double(n)
        XCTAssertEqual(e, xs.map { $0 * $0 }.reduce(0, +), accuracy: 1e-5)
    }
    func testSortManyTimes() {
        var x: UInt64 = 88172645463325252
        for _ in 0..<40 {
            let xs = (0..<50_000).map { _ -> Double in x ^= x << 13; x ^= x >> 7; x ^= x << 17; return Double(x % 100_000) }
            XCTAssertLessThanOrEqual(Stats.percentile(xs, 50), Stats.percentile(xs, 95))
        }
    }
}

final class APITests: XCTestCase {
    let api = API(base: URL(string: "https://example.invalid/v1")!)
    func testListRequest() throws {
        let r = try api.listRequest(tag: "a b", page: 2)
        XCTAssertEqual(r.httpMethod, "GET")
        let q = URLComponents(url: r.url!, resolvingAgainstBaseURL: false)!.queryItems!
        XCTAssertEqual(Set(q.map(\.name)), ["page", "per_page", "tag"]); XCTAssertEqual(q.first { $0.name == "tag" }?.value, "a b")
        XCTAssertEqual(r.value(forHTTPHeaderField: "Accept"), "application/json")
    }
    func testListRequestWithoutTag() throws { XCTAssertFalse(try api.listRequest(tag: nil, page: 1).url!.absoluteString.contains("tag=")) }
    func testCreateRequest() throws {
        let item = Item(id: 1, name: "n", price: 2.5, tags: ["x"])
        let r = try api.createRequest(item)
        XCTAssertEqual(r.httpMethod, "POST"); XCTAssertEqual(try JSONDecoder().decode(Item.self, from: r.httpBody!), item)
    }
    func testBatches() async throws {
        let pages = (0..<10).map { p in (0..<7).map { Item(id: p * 7 + $0, name: "", price: 0, tags: []) } }
        let got = try await API.batches(pages.async, of: 20)
        XCTAssertEqual(got.map(\.count), [20, 20, 20, 10]); XCTAssertEqual(got.flatMap { $0 }.map(\.id), Array(0..<70))
    }
    func testMerged() async { let got = await API.merged(Array(0..<500), Array(500..<1000)); XCTAssertEqual(got, Array(0..<1000)) }
}
