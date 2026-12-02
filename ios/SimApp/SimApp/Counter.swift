struct Counter {
    private(set) var value = 0
    mutating func increment(by step: Int = 1) { value += step }
}
