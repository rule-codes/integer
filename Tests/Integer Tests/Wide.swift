struct Wide: FixedWidthInteger, UnsignedInteger {
    var high: UInt128
    var low: UInt128
}

extension Wide {
    static let bitWidth = 256
    static var max: Self { Self(high: .max, low: .max) }
    static var min: Self { Self(high: 0, low: 0) }

    init(integerLiteral value: UInt128) { self.init(high: 0, low: value) }
    init(_truncatingBits bits: UInt) { self.init(high: 0, low: UInt128(bits)) }

    var words: [UInt] {
        [low, high].flatMap { half in (0..<128 / UInt.bitWidth).map { UInt(truncatingIfNeeded: half >> ($0 * UInt.bitWidth)) } }
    }

    var nonzeroBitCount: Int { high.nonzeroBitCount + low.nonzeroBitCount }
    var leadingZeroBitCount: Int { high == 0 ? 128 + low.leadingZeroBitCount : high.leadingZeroBitCount }
    var trailingZeroBitCount: Int { low == 0 ? 128 + high.trailingZeroBitCount : low.trailingZeroBitCount }
    var byteSwapped: Self { Self(high: low.byteSwapped, low: high.byteSwapped) }

    static func < (lhs: Self, rhs: Self) -> Bool { (lhs.high, lhs.low) < (rhs.high, rhs.low) }

    static func &= (lhs: inout Self, rhs: Self) { lhs = Self(high: lhs.high & rhs.high, low: lhs.low & rhs.low) }
    static func |= (lhs: inout Self, rhs: Self) { lhs = Self(high: lhs.high | rhs.high, low: lhs.low | rhs.low) }
    static func ^= (lhs: inout Self, rhs: Self) { lhs = Self(high: lhs.high ^ rhs.high, low: lhs.low ^ rhs.low) }

    static func &<<= (lhs: inout Self, rhs: Self) {
        let count = Int(rhs.low % 256)
        let carried = count < 128 ? lhs.low >> (128 - count) : lhs.low << (count - 128)
        lhs = Self(high: lhs.high << count | carried, low: lhs.low << count)
    }

    static func &>>= (lhs: inout Self, rhs: Self) {
        let count = Int(rhs.low % 256)
        let carried = count < 128 ? lhs.high << (128 - count) : lhs.high >> (count - 128)
        lhs = Self(high: lhs.high >> count, low: lhs.low >> count | carried)
    }

    func addingReportingOverflow(_ rhs: Self) -> (partialValue: Self, overflow: Bool) {
        let (low, carry) = low.addingReportingOverflow(rhs.low)
        let (sum, over) = high.addingReportingOverflow(rhs.high)
        let (high, above) = sum.addingReportingOverflow(carry ? 1 : 0)
        return (Self(high: high, low: low), over || above)
    }

    func subtractingReportingOverflow(_ rhs: Self) -> (partialValue: Self, overflow: Bool) {
        let (sum, _) = addingReportingOverflow(Self(high: ~rhs.high, low: ~rhs.low))
        return (sum.addingReportingOverflow(1).partialValue, self < rhs)
    }

    func multipliedReportingOverflow(by rhs: Self) -> (partialValue: Self, overflow: Bool) {
        let (high, low) = multipliedFullWidth(by: rhs)
        return (low, high != 0)
    }

    func multipliedFullWidth(by other: Self) -> (high: Self, low: Self) {
        var (high, low): (Self, Self) = (0, 0)
        for index in (0..<256).reversed() {
            high = high &<< 1 | low &>> 255
            low = low &<< 1
            guard (other &>> Self(high: 0, low: UInt128(index))) & 1 == 1 else { continue }
            let (sum, carry) = low.addingReportingOverflow(self)
            (high, low) = (carry ? high + 1 : high, sum)
        }
        return (high, low)
    }

    func dividedReportingOverflow(by rhs: Self) -> (partialValue: Self, overflow: Bool) {
        rhs == 0 ? (self, true) : (rhs.dividingFullWidth((0, self)).quotient, false)
    }

    func remainderReportingOverflow(dividingBy rhs: Self) -> (partialValue: Self, overflow: Bool) {
        rhs == 0 ? (self, true) : (rhs.dividingFullWidth((0, self)).remainder, false)
    }

    func dividingFullWidth(_ dividend: (high: Self, low: Self)) -> (quotient: Self, remainder: Self) {
        var (rest, low) = dividend
        var quotient: Self = 0
        for _ in 0..<256 {
            let isAbove = rest &>> 255 == 1
            rest = rest &<< 1 | low &>> 255
            low = low &<< 1
            quotient = quotient &<< 1
            if isAbove || rest >= self {
                rest = rest.subtractingReportingOverflow(self).partialValue
                quotient |= 1
            }
        }
        return (quotient, rest)
    }

    static func + (lhs: Self, rhs: Self) -> Self { lhs.addingReportingOverflow(rhs).partialValue }
    static func - (lhs: Self, rhs: Self) -> Self { lhs.subtractingReportingOverflow(rhs).partialValue }
    static func * (lhs: Self, rhs: Self) -> Self { lhs.multipliedReportingOverflow(by: rhs).partialValue }
    static func / (lhs: Self, rhs: Self) -> Self { lhs.dividedReportingOverflow(by: rhs).partialValue }
    static func % (lhs: Self, rhs: Self) -> Self { lhs.remainderReportingOverflow(dividingBy: rhs).partialValue }
    static func += (lhs: inout Self, rhs: Self) { lhs = lhs + rhs }
    static func -= (lhs: inout Self, rhs: Self) { lhs = lhs - rhs }
    static func *= (lhs: inout Self, rhs: Self) { lhs = lhs * rhs }
    static func /= (lhs: inout Self, rhs: Self) { lhs = lhs / rhs }
    static func %= (lhs: inout Self, rhs: Self) { lhs = lhs % rhs }
}
