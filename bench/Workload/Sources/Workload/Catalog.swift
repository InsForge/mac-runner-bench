import Algorithms
import Collections
import Foundation

public struct Item: Codable, Hashable, Sendable {
    public var id: Int
    public var name: String
    public var price: Double
    public var tags: [String]
    public init(id: Int, name: String, price: Double, tags: [String]) {
        self.id = id; self.name = name; self.price = price; self.tags = tags
    }
}

/// An in-memory catalog: ordered by insertion, indexed by tag, with a price heap.
public struct Catalog: Sendable {
    public private(set) var items: OrderedDictionary<Int, Item> = [:]
    private var byTag: [String: OrderedSet<Int>] = [:]
    private var recent = Deque<Int>()
    public let recentLimit: Int

    public init(recentLimit: Int = 16) { self.recentLimit = recentLimit }

    public mutating func add(_ item: Item) {
        if let old = items[item.id] { for t in old.tags { byTag[t]?.remove(old.id) } }
        items[item.id] = item
        for t in item.tags { byTag[t, default: []].append(item.id) }
        recent.append(item.id)
        while recent.count > recentLimit { recent.removeFirst() }
    }

    public func tagged(_ tag: String) -> [Item] { (byTag[tag] ?? []).compactMap { items[$0] } }
    public var recentItems: [Item] { recent.compactMap { items[$0] } }

    public func cheapest(_ n: Int) -> [Item] {
        var heap = Heap<Priced>(items.values.map(Priced.init))
        var out: [Item] = []
        while out.count < n, let p = heap.popMin() { out.append(p.item) }
        return out
    }

    public func pages(of size: Int) -> [[Item]] { items.values.chunks(ofCount: size).map(Array.init) }
    public func pairsSharingATag() -> Int {
        items.values.combinations(ofCount: 2).filter { !Set($0[0].tags).isDisjoint(with: $0[1].tags) }.count
    }
    public func json() throws -> Data {
        let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
        return try enc.encode(Array(items.values))
    }
    public static func from(json: Data) throws -> Catalog {
        var c = Catalog()
        for i in try JSONDecoder().decode([Item].self, from: json) { c.add(i) }
        return c
    }
}

struct Priced: Comparable {
    let item: Item
    static func < (a: Priced, b: Priced) -> Bool { (a.item.price, a.item.id) < (b.item.price, b.item.id) }
    static func == (a: Priced, b: Priced) -> Bool { a.item.id == b.item.id && a.item.price == b.item.price }
}
