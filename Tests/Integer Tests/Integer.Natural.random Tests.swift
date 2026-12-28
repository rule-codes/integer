import Integer
import Random
import Testing

@Suite
struct `Integer.Natural.random Tests` {}

extension `Integer.Natural.random Tests` {
    @Test
    func `values below a bound stay below it and reach both ends`() throws {
        var generator = Random.Splitmix64(seed: 3)
        for bound: Integer.Natural in [1, 2, 3, 16, 17] {
            var seen: Set<Integer.Natural> = []
            for _ in 0..<500 {
                let value = try #require(Integer.Natural.random(below: bound, using: &generator))
                #expect(value < bound)
                seen.insert(value)
            }
            #expect(bound == Integer.Natural(UInt(seen.count)))
        }
        for shift in [32, 128, 129, 1000] {
            let bound = Integer.Natural.one << shift
            var longest = 0
            for _ in 0..<50 {
                let value = try #require(Integer.Natural.random(below: bound, using: &generator))
                #expect(value < bound)
                longest = max(longest, value.length)
            }
            #expect(longest == shift)
        }
        #expect(Integer.Natural.random(below: .zero, using: &generator) == nil)
    }

    @Test
    func `each value below a bound is as frequent as the others`() throws {
        var generator = Random.Splitmix64(seed: 4)
        var counts: [Integer.Natural: Int] = [:]
        for _ in 0..<60_000 {
            counts[try #require(Integer.Natural.random(below: 6, using: &generator)), default: 0] += 1
        }

        #expect(counts.count == 6)
        #expect(counts.values.allSatisfy { (9_600...10_400).contains($0) })
    }

    @Test(arguments: [0, 1, 2, 31, 32, 33, 128, 129, 1000])
    func `a value of a given length has that length`(_ length: Int) throws {
        var generator = Random.Splitmix64(seed: 5)
        for _ in 0..<50 {
            #expect(try #require(Integer.Natural.random(length: length, using: &generator)).length == length)
        }
        #expect(Integer.Natural.random(length: -1, using: &generator) == nil)
    }

    @Test
    func `each value of a given length is as frequent as the others`() throws {
        var generator = Random.Splitmix64(seed: 6)
        var counts: [Integer.Natural: Int] = [:]
        for _ in 0..<40_000 {
            counts[try #require(Integer.Natural.random(length: 3, using: &generator)), default: 0] += 1
        }

        #expect(Set(counts.keys) == [4, 5, 6, 7])
        #expect(counts.values.allSatisfy { (9_600...10_400).contains($0) })
    }

    @Test
    func `a length past the machine's integers gives no value`() {
        var generator = Random.Splitmix64(seed: 7)
        #expect(Integer.Natural.random(length: UInt64.max, using: &generator) == nil)
    }
}
