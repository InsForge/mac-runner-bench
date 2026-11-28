import Foundation

/// Small, deterministic work so the build and test do something real.
public enum BenchKit {
    public static func primes(upTo n: Int) -> [Int] {
        guard n >= 2 else { return [] }
        var sieve = [Bool](repeating: true, count: n + 1)
        sieve[0] = false; sieve[1] = false
        var i = 2
        while i * i <= n {
            if sieve[i] { stride(from: i * i, through: n, by: i).forEach { sieve[$0] = false } }
            i += 1
        }
        return sieve.indices.filter { sieve[$0] }
    }

    public static func fib(_ n: Int) -> Int {
        var (a, b) = (0, 1)
        for _ in 0..<n { (a, b) = (b, a &+ b) }
        return a
    }

    public static func sha(_ s: String) -> String {
        // FNV-1a 64, no CryptoKit dependency
        var h: UInt64 = 0xcbf29ce484222325
        for byte in s.utf8 { h ^= UInt64(byte); h = h &* 0x100000001b3 }
        return String(h, radix: 16)
    }
}
