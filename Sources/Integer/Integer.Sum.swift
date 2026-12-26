extension Integer {
    public struct Sum {
        private var limbs = InlineArray<24, UInt64>(repeating: 0)
        private var spilled = Integer.zero

        public init() {}
    }
}

private let capacity = 24

extension Integer.Sum {
    public mutating func add(_ one: Integer, _ other: Integer) {
        accumulate(one, other, isSubtracted: one.isNegative != other.isNegative)
    }

    public mutating func subtract(_ one: Integer, _ other: Integer) {
        accumulate(one, other, isSubtracted: one.isNegative == other.isNegative)
    }

    public var sign: Int {
        guard spilled.isZero else {
            let value = value
            return value.isZero ? 0 : value.isNegative ? -1 : 1
        }
        if limbs[capacity - 1] >> 63 != 0 { return -1 }
        for index in 0..<capacity where limbs[index] != 0 { return 1 }
        return 0
    }

    public var value: Integer {
        let isNegative = limbs[capacity - 1] >> 63 != 0
        var magnitude = limbs
        if isNegative {
            var carry = true
            for index in 0..<capacity {
                (magnitude[index], carry) = (~magnitude[index]).addingReportingOverflow(carry ? 1 : 0)
            }
        }
        var count = capacity
        while count > 0, magnitude[count - 1] == 0 { count -= 1 }
        let natural =
            count <= 2
            ? Integer.Natural(UInt128(magnitude[1]) << 64 | UInt128(magnitude[0]))
            : Integer.Natural(words: (0..<2 * count).map { UInt32(truncatingIfNeeded: magnitude[$0 / 2] >> ($0 % 2 * 32)) })
        let sum = Integer(magnitude: natural, negative: isNegative)
        return spilled.isZero ? sum : sum + spilled
    }

    private mutating func accumulate(_ one: Integer, _ other: Integer, isSubtracted: Bool) {
        let (left, right) = (one.magnitude, other.magnitude)
        let (m, n) = (left.count, right.count)
        guard m > 0, n > 0 else { return }
        guard m + n < 2 * capacity - 1 else {
            let product = Integer(magnitude: left * right, negative: isSubtracted)
            spilled += product
            return
        }
        let width = (n + 1) / 2
        for i in 0..<(m + 1) / 2 {
            let factor = left.limb(at: i)
            var carry: UInt64 = 0
            var position = i
            for j in 0..<width {
                var (high, low) = factor.multipliedFullWidth(by: right.limb(at: j))
                var overflow: Bool
                (low, overflow) = low.addingReportingOverflow(carry)
                if overflow { high &+= 1 }
                if isSubtracted {
                    (limbs[position], overflow) = limbs[position].subtractingReportingOverflow(low)
                } else {
                    (limbs[position], overflow) = limbs[position].addingReportingOverflow(low)
                }
                if overflow { high &+= 1 }
                carry = high
                position += 1
            }
            while carry != 0, position < capacity {
                var overflow: Bool
                if isSubtracted {
                    (limbs[position], overflow) = limbs[position].subtractingReportingOverflow(carry)
                } else {
                    (limbs[position], overflow) = limbs[position].addingReportingOverflow(carry)
                }
                carry = overflow ? 1 : 0
                position += 1
            }
        }
    }
}

extension Integer.Sum: Swift.Sendable {}
