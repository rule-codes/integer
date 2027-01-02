import Byte
import Testing

@testable import Integer

struct Samples {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9e37_79b9_7f4a_7c15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xbf58_476d_1ce4_e5b9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94d0_49bb_1331_11eb
        return mixed ^ (mixed >> 31)
    }

    mutating func machine() -> UInt128 {
        let wide = UInt128(next()) << 64 | UInt128(next())
        return wide >> (next() % 128)
    }

    static let edges: [UInt128] =
        [0, 1, 2, UInt128(1) << 127, .max - 1, .max]
        + [32, 64, 96].flatMap { [(UInt128(1) << $0) - 1, UInt128(1) << $0, (UInt128(1) << $0) + 1] }

    static let machines: [UInt128] = {
        var samples = Samples(seed: 5945)
        return edges + (0..<48).map { _ in samples.machine() }
    }()

    static let naturals: [Integer.Natural] = {
        var samples = Samples(seed: 2)
        let powers = [127, 128, 129, 159, 160, 161, 192, 256].flatMap { index -> [Integer.Natural] in
            let power = Integer.Natural.one << index
            return [power, power + 1, (power | (power >> 1)) ^ 1]
        }
        let below = [128, 160, 192].map { index in
            Integer.Natural(words: [UInt32](repeating: .max, count: index / 32))
        }
        let random = (0..<16).map { index in
            Integer.Natural(words: (0...(index % 6)).map { _ in samples.next() })
        }
        return [0, 1, 2, 0xffff_ffff, 0x1_0000_0000] + powers + below + random
    }()
}

@Suite struct `Integer.Natural Tests` {
    @Test func `arithmetic agrees with UInt128 where the result fits`() throws {
        for a in Samples.machines {
            for b in Samples.machines {
                let (x, y) = (Integer.Natural(a), Integer.Natural(b))
                let sum = a.addingReportingOverflow(b)
                #expect((x + y).exactly(UInt128.self) == (sum.overflow ? nil : sum.partialValue))
                let product = a.multipliedReportingOverflow(by: b)
                #expect((x * y).exactly(UInt128.self) == (product.overflow ? nil : product.partialValue))
                #expect((x < y) == (a < b))
                #expect((x == y) == (a == b))
                #expect((x & y) == Integer.Natural(a & b))
                #expect((x | y) == Integer.Natural(a | b))
                #expect((x ^ y) == Integer.Natural(a ^ b))
                if a >= b {
                    #expect(try x - y == Integer.Natural(a - b))
                } else {
                    #expect(throws: Integer.Error.negativeDifference) { try x - y }
                }
                if b != 0 {
                    let result = try x.quotientAndRemainder(dividingBy: y)
                    #expect(result.quotient == Integer.Natural(a / b))
                    #expect(result.remainder == Integer.Natural(a % b))
                }
            }
        }
    }

    @Test func `sums and products of any size are undone by difference and division`() throws {
        for x in Samples.naturals {
            for y in Samples.naturals {
                #expect(try (x + y) - y == x)
                #expect(x + y == y + x)
                #expect(x * y == y * x)
                #expect((x + 1) * y == x * y + y)
                if !y.isZero {
                    let rest = try y - 1
                    let result = try (x * y + rest).quotientAndRemainder(dividingBy: y)
                    #expect(result.quotient == x)
                    #expect(result.remainder == rest)
                }
                #expect(Integer.Natural.gcd(x, y) * Integer.Natural.lcm(x, y) == x * y)
            }
        }
        #expect(throws: Integer.Error.zeroDivisor) { try Integer.Natural.one.quotientAndRemainder(dividingBy: .zero) }
    }

    @Test func `compound assignments change the value in place`() throws {
        var value: Integer.Natural = 12
        value += 8
        #expect(value == 20)
        try value -= 5
        #expect(value == 15)
        value *= 3
        #expect(value == 45)
        value <<= 2
        #expect(value == 180)
        value >>= 1
        #expect(value == 90)
        value &= 0b1111
        #expect(value == 10)
        value |= 0b101
        #expect(value == 15)
        value ^= 0b110
        #expect(value == 9)
    }

    @Test func `powers and roots are exact`() throws {
        let base: Integer.Natural = 0xffff_ffff_ffff
        let cube = base * base * base
        #expect(cube.root(3) == base)
        #expect((cube + 1).root(3) == nil)
        #expect(cube.root(0) == nil)
        #expect(cube.root(-1) == nil)
        #expect(cube.root(1) == cube)
        #expect(cube.root(UInt64.max) == nil)
        #expect(Integer.Natural.zero.root(7) == .zero)
        #expect((Integer.Natural.one << 300).root(3) == Integer.Natural.one << 100)
        #expect(try Integer.Natural(3).power(5, modulo: 100) == 43)
        #expect(try Integer.Natural(3).power(0, modulo: 1) == 0)
        #expect(throws: Integer.Error.zeroDivisor) { try Integer.Natural(3).power(5, modulo: 0) }
    }

    @Test func `shifts multiply and divide by a power of two`() throws {
        for value in Samples.naturals {
            for count in [0, 1, 31, 32, 33, 64, 127, 128, 129, 200] {
                let power = (0..<count).reduce(Integer.Natural.one) { result, _ in result + result }
                #expect(value << count == value * power)
                #expect(value >> count == (try value.quotientAndRemainder(dividingBy: power).quotient))
                #expect(value << -count == value >> count)
                #expect(value >> -count == value << count)
            }
            #expect(value >> UInt64.max == .zero)
        }
        #expect(Integer.Natural.zero << Int.max == .zero)
    }

    @Test func `bits, length and zeros agree with the shifted value`() {
        for value in Samples.naturals {
            let length = value.length
            #expect(value >> length == .zero)
            #expect(length == 0 || value >> (length - 1) == .one)
            for index in 0..<(length + 40) { #expect(value.bit(at: index) == (value >> index).isOdd) }
            #expect(!value.bit(at: -1))
            #expect(!value.bit(at: UInt64.max))
            let zeros = value.zeros
            #expect((length + zeros.leading) % 32 == 0)
            #expect((0..<32).contains(zeros.leading))
            #expect(value.isZero ? zeros.trailing == 0 : (value >> zeros.trailing).isOdd)
            #expect((value >> zeros.trailing) << zeros.trailing == value)
        }
    }

    @Test func `bit operations hold at each index of values of different lengths`() {
        for x in Samples.naturals {
            for y in Samples.naturals {
                let (both, either, one) = (x & y, x | y, x ^ y)
                let indices = 0..<(max(x.length, y.length) + 1)
                #expect(indices.allSatisfy { both.bit(at: $0) == (x.bit(at: $0) && y.bit(at: $0)) })
                #expect(indices.allSatisfy { either.bit(at: $0) == (x.bit(at: $0) || y.bit(at: $0)) })
                #expect(indices.allSatisfy { one.bit(at: $0) == (x.bit(at: $0) != y.bit(at: $0)) })
            }
        }
    }

    @Test func `words of every width give the value back`() {
        for value in Samples.naturals {
            #expect(Integer.Natural(words: value.words(as: UInt8.self)) == value)
            #expect(Integer.Natural(words: value.words(as: UInt16.self)) == value)
            #expect(Integer.Natural(words: value.words(as: UInt32.self)) == value)
            #expect(Integer.Natural(words: value.words(as: UInt.self)) == value)
            #expect(Integer.Natural(words: value.words(as: UInt128.self)) == value)
            #expect(Integer.Natural(words: value.words(as: UInt64.self) + [0, 0]) == value)
        }
        let value: Integer.Natural = 0x1_2345_6789_abcd_ef01
        #expect(value.words(as: UInt64.self) == [0x2345_6789_abcd_ef01, 1])
        #expect(value.words(as: UInt16.self) == [0xef01, 0xabcd, 0x6789, 0x2345, 1])
        #expect(Integer.Natural.zero.words(as: UInt.self).isEmpty)
        #expect(Integer.Natural(words: [UInt]()) == .zero)
    }

    @Test func `bytes have the most significant first and give the value back`() {
        for value in Samples.naturals {
            let bytes = value.bytes
            #expect(bytes.first?.bitPattern != 0)
            #expect(Integer.Natural(bigEndian: bytes) == value)
            #expect(value.bytes(count: bytes.count) == bytes)
            #expect(value.bytes(count: bytes.count + 3) == [Byte](repeating: Byte(0), count: 3) + bytes)
            #expect(bytes.isEmpty || value.bytes(count: bytes.dropFirst().count) == nil)
            #expect(Integer.Natural(bigEndian: [Byte](repeating: Byte(0), count: 3) + bytes) == value)
        }
        #expect(Integer.Natural(0x01_0203).bytes.map(\.bitPattern) == [1, 2, 3])
        #expect(Integer.Natural.zero.bytes.isEmpty)
        #expect(Integer.Natural.zero.bytes(count: 2) == [Byte](repeating: Byte(0), count: 2))
        #expect(Integer.Natural.zero.bytes(count: -1) == nil)
    }

    @Test func `text in every radix gives the value back`() throws {
        for radix in 2...36 {
            for value in Samples.machines {
                let text = String(value, radix: radix)
                #expect(Integer.Natural(value).description(radix: radix) == text)
                #expect(Integer.Natural(text.uppercased(), radix: radix) == Integer.Natural(value))
            }
            for value in Samples.naturals {
                #expect(Integer.Natural(try #require(value.description(radix: radix)), radix: radix) == value)
            }
            let power = (0..<150).reduce(Integer.Natural.one) { result, _ in result * Integer.Natural(UInt(radix)) }
            #expect(power.description(radix: radix) == "1" + String(repeating: "0", count: 150))
        }
        #expect((Integer.Natural.one << 128).description == "340282366920938463463374607431768211456")
        #expect(Integer.Natural("+12") == 12)
        #expect(Integer.Natural("zz", radix: 36) == 1295)
        for text in ["", "+", "-1", "1 ", "12a", "1_0", "é"] { #expect(Integer.Natural(text) == nil) }
        #expect(Integer.Natural("2", radix: 2) == nil)
        #expect(Integer.Natural("g", radix: 16) == nil)
    }

    @Test func `machine integers convert when they fit`() {
        #expect(Integer.Natural(exactly: -1) == nil)
        #expect(Integer.Natural(exactly: Int8.max) == 127)
        #expect(Integer.Natural(300).exactly(UInt8.self) == nil)
        #expect(Integer.Natural(128).exactly(Int8.self) == nil)
        #expect(Integer.Natural(300).clamped(UInt8.self) == .max)
        #expect((Integer.Natural.one << 128).exactly(UInt128.self) == nil)
        #expect((Integer.Natural.one << 128).clamped(Int.self) == .max)
        #expect(Integer.Natural(UInt128.max).exactly(UInt128.self) == .max)
    }

    @Test func `a number below 2^128 is held without an array, and a longer product is the sum of its shifts`() {
        let below = Integer.Natural(UInt64.max)
        #expect((below * below).large.isEmpty)
        let long = Integer.Natural(UInt128.max)
        #expect(!(long * long).large.isEmpty)
        #expect(long * long == (long << 128).distance(to: long))
        #expect(long * long * long == (long * long << 128).distance(to: long * long))
    }

    static let wide: [Integer.Natural] = {
        var samples = Samples(seed: 8635)
        return (1...40).map { count in Integer.Natural(words: (0..<count).map { _ in samples.next() }) }
    }()

    @Test func `text in a radix that is a power of two agrees with division`() throws {
        for value in Self.wide {
            for radix in [2, 4, 8, 16, 32] {
                var rest = value
                var digits: [String] = []
                while !rest.isZero {
                    let (quotient, remainder) = try rest.quotientAndRemainder(dividingBy: Integer.Natural(exactly: radix) ?? .zero)
                    digits.append(String(try #require(remainder.exactly(Int.self)), radix: radix))
                    rest = quotient
                }
                #expect(value.description(radix: radix) == digits.reversed().joined())
            }
        }
    }

    @Test func `bytes and words of a wide value give it back`() throws {
        for value in Self.wide {
            let bytes = value.bytes
            for drop in 0..<9 {
                let low = value & (try (Integer.Natural.one << ((bytes.count - drop) * 8)) - .one)
                let part = Array(bytes.dropFirst(drop))
                #expect(Integer.Natural(bigEndian: part) == low)
                #expect(Integer.Natural(bigEndian: part[...]) == low)
                #expect(Integer.Natural(bigEndian: part.reversed().reversed() as ReversedCollection) == low)
            }
            #expect(Integer.Natural(words: value.words(as: UInt64.self)) == value)
            #expect(Integer.Natural(words: value.words(as: UInt32.self)) == value)
            #expect(Integer.Natural(words: value.words(as: UInt8.self)) == value)
        }
    }

    @Test func `a power under a modulus of one word agrees with division`() throws {
        var samples = Samples(seed: 64)
        let moduli: [UInt64] = [1, 2, 3, 1 << 32, .max] + (0..<20).map { _ in samples.next() | 1 }
        for word in moduli {
            let modulus = Integer.Natural(word)
            let base = Integer.Natural(samples.machine())
            var expected = try Integer.Natural.one.quotientAndRemainder(dividingBy: modulus).remainder
            for exponent: UInt64 in 0..<20 {
                #expect(try base.power(Integer.Natural(exponent), modulo: modulus) == expected)
                expected = try (expected * base).quotientAndRemainder(dividingBy: modulus).remainder
            }
        }
    }

    @Test(arguments: [-1, 0, 1, 37, .max, .min] as [Int])
    func `a radix without digits gives no text and reads none`(radix: Int) {
        for value: Integer.Natural in [0, 7, Integer.Natural.one << 200] {
            #expect(value.description(radix: radix) == nil)
            #expect(Integer(value).description(radix: radix) == nil)
        }
        #expect(Integer.Natural("0", radix: radix) == nil)
        #expect(Integer("-0", radix: radix) == nil)
        #expect(Integer.Natural(1).description(radix: UInt128.max) == nil)
    }

    @Test func `a count of bytes past the machine's integers gives no bytes`() {
        #expect(Integer.Natural(7).bytes(count: UInt64.max) == nil)
        #expect(Integer.Natural(7).bytes(count: UInt128.max) == nil)
    }

    @Test func `an integer wider than 128 bits converts both ways where it fits`() {
        let top = Integer.Natural.one << 255
        let largest = top + (top.distance(to: 1))
        for (value, wide) in [
            (largest, Wide.max), (top, Wide(high: 1 << 127, low: 0)), (Integer.Natural.one << 128, Wide(high: 1, low: 0)),
            (5, 5), (0, 0),
        ] {
            #expect(Integer.Natural(wide) == value)
            #expect(value.exactly(Wide.self) == wide)
            #expect(Integer(wide) == Integer(value))
        }
        #expect((largest + 1).exactly(Wide.self) == nil)
        #expect((largest + 1).clamped(Wide.self) == .max)
    }

    @Test func `a sum and a difference of the largest words carry through all of them`() throws {
        for count in 5...9 {
            let largest = Integer.Natural(words: [UInt32](repeating: .max, count: count))
            let power = Integer.Natural.one << (32 * count)
            #expect(try (power << 1) - 2 == largest + largest)
            #expect(try power - largest == 1)
            #expect(try power - 1 == largest)
            #expect(try (largest * largest).quotientAndRemainder(dividingBy: largest).quotient == largest)
            #expect(try (power << (32 * count)) - (power << 1) + 1 == largest * largest)
        }
    }

    @Test func `the greatest common divisor of numbers with the longest row of small quotients is one`() {
        var (one, other): (Integer.Natural, Integer.Natural) = (1, 1)
        for _ in 0..<3_000 { (one, other) = (other, one + other) }
        #expect(Integer.Natural.gcd(one, other) == 1)
        let factor = Integer.Natural(words: [UInt32](repeating: .max, count: 7))
        #expect(Integer.Natural.gcd(one * factor, other * factor) == factor)
        #expect(Integer.Natural.gcd(factor << 64, factor) == factor)
    }
}
