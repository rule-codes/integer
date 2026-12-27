import Integer
import Testing

@Suite struct `Integer.Division Tests` {
    static func value(_ words: [UInt32]) -> Integer {
        words.reversed().reduce(Integer.zero) { $0 * Integer(UInt64(1) << 32) + Integer($1) }
    }

    static func divides(_ dividend: [UInt32], by divisor: [UInt32]) throws {
        let number = Self.value(dividend)
        let by = Self.value(divisor)
        let result = try number.quotientAndRemainder(dividingBy: by)
        #expect(result.quotient * by + result.remainder == number)
        #expect(result.remainder >= .zero)
        #expect(result.remainder < by)
    }

    @Test(
        arguments: [
            ([0, 0, 0, 0xffff_fffe, 0, 0x8000_0000], [0, 0, 0xffff_ffff, 0, 0x8000_0000]),
            ([0, 0, 3, 0, 0x8000_0000], [0, 0, 1, 0, 0x2000_0000]),
            ([0, 0, 0, 0x7fff_ffff, 0x8000_0000], [1, 0, 0x8000_0000]),
            ([0xffff_ffff, 0xffff_ffff, 0xffff_ffff, 0xffff_ffff, 0xffff_ffff, 0xffff_ffff], [0xffff_ffff, 0xffff_ffff]),
            ([1, 2, 3, 4, 5, 6, 7, 8], [1, 2, 3, 4, 5, 6, 7, 8]),
            ([1, 2, 3, 4, 5], [0, 1]),
        ] as [([UInt32], [UInt32])]
    )
    func `a value above 2^128 is the quotient times the divisor plus a smaller remainder`(
        dividend: [UInt32],
        divisor: [UInt32]
    ) throws {
        try Self.divides(dividend, by: divisor)
    }

    @Test func `words of all shapes divide exactly`() throws {
        var state: UInt64 = 1
        func word() -> UInt32 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            switch state >> 61 {
            case 0: return 0
            case 1: return .max
            case 2: return 0x8000_0000
            case 3: return 1
            default: return UInt32(truncatingIfNeeded: state >> 24)
            }
        }
        for round in 0..<2_000 {
            let dividend = (0..<(5 + round % 6)).map { _ in word() } + [1]
            let divisor = (0..<(1 + round % 7)).map { _ in word() } + [1 + word() % 3]
            try Self.divides(dividend, by: divisor)
        }
    }

    @Test func `floored division leaves a remainder from zero up to the divisor, below zero too`() throws {
        for divisor in 1...13 as ClosedRange<Int> {
            for value in -40...40 {
                let result = try Integer(value).quotientAndRemainder(flooredBy: UInt(divisor))
                let remainder = (value % divisor + divisor) % divisor
                #expect(result.remainder == UInt(remainder))
                #expect(result.quotient == Integer((value - remainder) / divisor))
            }
        }
        #expect(throws: Integer.Error.zeroDivisor) { try Integer(5).quotientAndRemainder(flooredBy: 0) }
    }

    @Test func `floored division is exact at the widest divisor and above 2^128`() throws {
        let wide = Self.value([1, 2, 3, 4, 5, 6])
        for value in [wide, -wide, Integer(Int.min), Integer(Int.max), -Integer(UInt.max), -Integer(UInt.max) - 1] {
            for divisor in [1, 12, UInt(Int.max), .max] as [UInt] {
                let result = try value.quotientAndRemainder(flooredBy: divisor)
                #expect(result.quotient * Integer(divisor) + Integer(result.remainder) == value)
                #expect(result.remainder < divisor)
            }
        }
    }
}
