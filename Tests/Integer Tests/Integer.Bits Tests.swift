import Integer
import Testing

@Suite struct `Integer.Bits Tests` {
    private static let machines: [Int128] = {
        let values = Samples.machines.map { Int128(truncatingIfNeeded: $0) }
        return values + values.map { 0 &- $0 } + [.min, .min + 1, .max]
    }()

    private static let integers: [Integer] = Samples.naturals.flatMap { [Integer($0), -Integer($0)] }

    @Test func `bit operations agree with Int128`() {
        for a in Self.machines {
            let x = Integer(a)
            #expect(~x == Integer(~a))
            for b in Self.machines {
                let y = Integer(b)
                #expect(x & y == Integer(a & b))
                #expect(x | y == Integer(a | b))
                #expect(x ^ y == Integer(a ^ b))
            }
        }
    }

    @Test func `shifts to the right and single bits agree with Int128`() {
        for a in Self.machines {
            let x = Integer(a)
            for count in 0..<140 {
                #expect(x >> count == Integer(a >> count))
                #expect(x << -count == Integer(a >> count))
                #expect(x.bit(at: count) == ((a >> count) & 1 != 0))
            }
            #expect(!x.bit(at: -1))
            #expect(x.bit(at: UInt64.max) == x.isNegative)
        }
    }

    @Test func `shifts to the left multiply by a power of two`() {
        for x in Self.integers {
            for count in [0, 1, 32, 95, 128, 161] {
                let power = Integer(Integer.Natural.one << count)
                #expect(x << count == x * power)
                #expect(x >> -count == x * power)
                #expect((x << count) >> count == x)
            }
            #expect(x >> UInt64.max == (x.isNegative ? -1 : 0))
        }
    }

    @Test func `bit operations of any size hold at each index`() {
        for x in Self.integers {
            #expect(~x == -x - 1)
            #expect(~(~x) == x)
            for y in Self.integers {
                let (both, either, one) = (x & y, x | y, x ^ y)
                #expect(both + either == x + y)
                #expect(either - both == one)
                let indices = [0, 31, 32, 63, 64, 127, 128, 129, 159, 160, 192, 300]
                #expect(indices.allSatisfy { both.bit(at: $0) == (x.bit(at: $0) && y.bit(at: $0)) })
                #expect(indices.allSatisfy { either.bit(at: $0) == (x.bit(at: $0) || y.bit(at: $0)) })
                #expect(indices.allSatisfy { one.bit(at: $0) == (x.bit(at: $0) != y.bit(at: $0)) })
            }
        }
    }

    @Test func `compound assignments change the value in place`() {
        var value: Integer = -6
        value &= 0b1111
        #expect(value == 10)
        value |= -16
        #expect(value == -6)
        value ^= -1
        #expect(value == 5)
        value <<= 130
        #expect(value == Integer(Integer.Natural(5) << 130))
        value >>= 129
        #expect(value == 10)
    }

    @Test func `the magnitude and a sign give the value back`() {
        for x in Self.integers {
            #expect(Integer(sign: x.isNegative ? .minus : .plus, magnitude: x.magnitude) == x)
            #expect(Integer(x.magnitude) == x.absolute)
        }
        #expect(!Integer(sign: .minus, magnitude: .zero).isNegative)
    }

    @Test func `signed text in every radix gives the value back`() throws {
        for radix in 2...36 {
            for a in Self.machines {
                #expect(Integer(a).description(radix: radix) == String(a, radix: radix))
            }
            for x in Self.integers {
                #expect(Integer(try #require(x.description(radix: radix)), radix: radix) == x)
            }
        }
        #expect(Integer("-FF", radix: 16) == -255)
        #expect(Integer("-+1", radix: 16) == nil)
    }
}
