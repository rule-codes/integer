import Integer
import Random
import Testing

@Suite struct `Integer.Sum Tests` {
    static func number(_ words: Int, _ chance: inout Random.Splitmix64) -> Integer {
        let value = (0..<words).reduce(Integer.zero) { value, _ in (value << 32) + Integer(UInt32.random(in: .min ... .max, using: &chance)) }
        return Bool.random(using: &chance) ? value : -value
    }

    @Test(arguments: [1, 4, 5, 9, 20, 23, 30] as [Int])
    func `a sum of products is what the operators give, past its own width too`(words: Int) {
        var chance = Random.Splitmix64(seed: UInt64(words))
        for _ in 0..<50 {
            var sum = Integer.Sum()
            var expected = Integer.zero
            for term in 0..<4 {
                let one = Self.number(Int.random(in: 0...words, using: &chance), &chance)
                let other = Self.number(Int.random(in: 0...words, using: &chance), &chance)
                if term.isMultiple(of: 2) {
                    sum.add(one, other)
                    expected += one * other
                } else {
                    sum.subtract(one, other)
                    expected -= one * other
                }
                #expect(sum.value == expected)
                #expect(sum.sign == (expected.isZero ? 0 : expected.isNegative ? -1 : 1))
            }
        }
    }

    @Test
    func `a sum whose terms cancel is zero`() {
        var chance = Random.Splitmix64(seed: 7)
        let (one, other) = (Self.number(8, &chance), Self.number(8, &chance))
        var sum = Integer.Sum()
        sum.add(one, other)
        sum.subtract(other, one)
        #expect(sum.value == .zero)
        #expect(sum.sign == 0)
    }

    @Test(arguments: [0, 1, 63, 64, 65, 127, 128, 129, 300] as [Int])
    func `the leading word is the highest sixty four bits from the first set bit`(shift: Int) {
        let value = (Integer.Natural(0b1011) << shift) | (shift > 0 ? Integer.Natural(1) : 0)
        let width = value.length
        let expected = width > 64 ? value >> (width - 64) : value << (64 - width)
        #expect(Integer.Natural(value.leadingWord) == expected)
        #expect(Integer.Natural.zero.leadingWord == 0)
    }

    @Test
    func `an integer rounds to the nearest floating point number, a tie to the even one`() {
        let base = Integer(1) << 200
        let unit = Integer(1) << 148
        let lower: Double = 0x1p200
        #expect((base + unit >> 1).approximation == lower)
        #expect((base + unit >> 1 + .one).approximation == lower.nextUp)
        #expect((base + unit + unit >> 1).approximation == lower.nextUp.nextUp)
        #expect((-(base + unit >> 1 + .one)).approximation == -lower.nextUp)
    }

    @Test
    func `sums of the largest numbers of every width carry and borrow through all of their words`() {
        for first in 1...24 {
            for second in 1...24 {
                let one = (Integer(1) << (32 * first)) - .one
                let other = (Integer(1) << (32 * second)) - .one
                var sum = Integer.Sum()
                sum.add(one, other)
                sum.add(one, other)
                #expect(sum.value == one * other * Integer(2))
                sum.subtract(one, other)
                sum.subtract(one, other)
                sum.subtract(one, other)
                #expect(sum.value == -(one * other))
                #expect(sum.sign == -1)
            }
        }
    }

    @Test
    func `a product too long for the sum's own words cancels against shorter ones`() {
        let long = Integer(1) << 736
        var sum = Integer.Sum()
        sum.add(long, long)
        #expect(sum.sign == 1)
        let short = Integer(1) << 735
        for _ in 0..<3 { sum.subtract(short, short) }
        #expect(sum.sign == 1)
        #expect(sum.value == short * short)
        sum.subtract(short, short)
        #expect(sum.sign == 0)
        #expect(sum.value == .zero)
        sum.subtract(.one, .one)
        #expect(sum.sign == -1)
    }
}
