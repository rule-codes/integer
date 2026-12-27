import Integer
import Testing

@Suite
struct `Integer.Primality Tests` {}

extension `Integer.Primality Tests` {
    @Test
    func `the test agrees with a sieve`() {
        let limit = 10_000
        var isPrime = [Bool](repeating: true, count: limit)
        isPrime[0] = false
        isPrime[1] = false
        for factor in 2..<100 where isPrime[factor] {
            for multiple in stride(from: factor * factor, to: limit, by: factor) { isPrime[multiple] = false }
        }
        for value in isPrime.indices {
            #expect(Integer.Natural(UInt(value)).primality == (isPrime[value] ? .prime : .rejected))
        }
    }

    @Test(
        arguments: [
            (2047, 1), (1_373_653, 2), (25_326_001, 3), (3_215_031_751, 4), (2_152_302_898_747, 5),
            (318_665_857_834_031_151_167_461, 12), (3_317_044_064_679_887_385_961_981, 13),
        ] as [(Integer.Natural, Int)]
    )
    func `a strong pseudoprime passes its bases and fails a later one`(_ value: Integer.Natural, _ count: Int) {
        let bases: [Integer.Natural] = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43]

        #expect(value.primality(bases: bases.prefix(count)) == .probable)
        #expect(value.primality(bases: bases.prefix(count + 1)) == .rejected)
    }

    @Test
    func `the bound is the least value that passes the fixed bases`() {
        #expect(Integer.Primality.bound == 3_317_044_064_679_887_385_961_981)
        #expect(Integer.Primality.bound.primality == .probable)
    }

    @Test(arguments: [561, 1105, 1729, 41_041, 825_265, 321_197_185] as [Integer.Natural])
    func `Carmichael numbers are rejected`(_ value: Integer.Natural) {
        #expect(value.primality == .rejected)
        #expect(value.primality(bases: [2]) == .rejected)
    }

    @Test
    func `large primes are probable and their products rejected`() throws {
        let curve = Integer.Natural.one << 255
        let primes = [
            try (Integer.Natural.one << 127) - 1, try (Integer.Natural.one << 521) - 1, try curve - 19,
        ]

        for prime in primes {
            #expect(prime.primality == .probable)
            #expect((prime * prime).primality == .rejected)
            #expect((prime * primes[0]).primality == .rejected)
        }
        #expect(try ((Integer.Natural.one << 67) - 1).primality == .rejected)
        #expect(try ((Integer.Natural.one << 61) - 1).primality == .prime)
    }

    @Test
    func `a base that says nothing of the value is passed over`() {
        #expect(Integer.Natural(9).primality(bases: [9, 1, 8, 0]) == .probable)
        #expect(Integer.Natural(9).primality(bases: []) == .probable)
        #expect(Integer.Natural(9).primality(bases: [11]) == .rejected)
        #expect(Integer.Natural(8).primality(bases: []) == .rejected)
        #expect(Integer.Natural(5).primality(bases: []) == .probable)
        for value: Integer.Natural in [2, 3] { #expect(value.primality(bases: []) == .prime) }
    }
}
