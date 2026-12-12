import Algorithms
import ComplexModule
import Foundation
import RealModule

public enum Stats {
    public static func mean(_ xs: [Double]) -> Double { xs.isEmpty ? 0 : xs.reduce(0, +) / Double(xs.count) }
    public static func median(_ xs: [Double]) -> Double {
        let s = xs.sorted(); guard !s.isEmpty else { return 0 }
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }
    public static func percentile(_ xs: [Double], _ p: Double) -> Double {
        let s = xs.sorted(); guard !s.isEmpty else { return 0 }
        let rank = Int((p / 100 * Double(s.count)).rounded(.up))
        return s[min(max(rank, 1), s.count) - 1]
    }
    public static func stddev(_ xs: [Double]) -> Double {
        let m = mean(xs); return Double.sqrt(mean(xs.map { ($0 - m) * ($0 - m) }))
    }
    public static func movingAverage(_ xs: [Double], window: Int) -> [Double] {
        xs.windows(ofCount: window).map { mean(Array($0)) }
    }
    /// A plain discrete Fourier transform; O(n²), which is the point: it is the test suite's CPU work.
    public static func dft(_ xs: [Double]) -> [Complex<Double>] {
        let n = xs.count
        return (0..<n).map { k in
            var acc = Complex<Double>(0, 0)
            for (t, x) in xs.enumerated() {
                let a = -2 * Double.pi * Double(k) * Double(t) / Double(n)
                acc += Complex(x * Double.cos(a), x * Double.sin(a))
            }
            return acc
        }
    }
    public static func primes(upTo n: Int) -> [Int] {
        guard n >= 2 else { return [] }
        var sieve = [Bool](repeating: true, count: n + 1); sieve[0] = false; sieve[1] = false
        var i = 2
        while i * i <= n { if sieve[i] { for j in stride(from: i * i, through: n, by: i) { sieve[j] = false } }; i += 1 }
        return sieve.indices.filter { sieve[$0] }
    }
}
