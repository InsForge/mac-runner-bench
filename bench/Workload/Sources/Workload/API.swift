import Alamofire
import AsyncAlgorithms
import Foundation

/// Builds the requests the app would send; no test talks to the network.
public struct API: Sendable {
    public let base: URL
    public init(base: URL) { self.base = base }

    public func listRequest(tag: String?, page: Int) throws -> URLRequest {
        var params: Parameters = ["page": page, "per_page": 50]
        if let tag { params["tag"] = tag }
        let req = try URLRequest(url: base.appendingPathComponent("items"), method: .get,
                                 headers: [.accept("application/json"), .userAgent("Workload/1.0")])
        return try URLEncoding.queryString.encode(req, with: params)
    }
    public func createRequest(_ item: Item) throws -> URLRequest {
        let req = try URLRequest(url: base.appendingPathComponent("items"), method: .post,
                                 headers: [.contentType("application/json")])
        return try JSONParameterEncoder.default.encode(item, into: req)
    }
    /// Collects the items of the pages as they arrive, in batches.
    public static func batches<S: AsyncSequence & Sendable>(_ pages: S, of size: Int) async rethrows -> [[Item]]
        where S.Element == [Item] {
        var out: [[Item]] = []; var cur: [Item] = []
        for try await page in pages {
            for i in page { cur.append(i); if cur.count == size { out.append(cur); cur = [] } }
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }
    public static func merged(_ a: [Int], _ b: [Int]) async -> [Int] {
        var out: [Int] = []
        for await x in merge(a.async, b.async) { out.append(x) }
        return out.sorted()
    }
}
