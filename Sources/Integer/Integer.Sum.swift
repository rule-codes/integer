extension Integer {
    public struct Sum {
        private var limbs = InlineArray<24, UInt64>(repeating: 0)
        private var spilled = Integer.zero

        public init() {}
    }
}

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
        if limbs[23] >> 63 != 0 { return -1 }
        for index in limbs.indices where limbs[index] != 0 { return 1 }
        return 0
    }

    public var value: Integer {
        let isNegative = limbs[23] >> 63 != 0
        var magnitude = limbs
        if isNegative {
            var carry = true
            for index in magnitude.indices {
                (magnitude[index], carry) = (~magnitude[index]).addingReportingOverflow(carry ? 1 : 0)
            }
        }
        var count = 0
        for index in magnitude.indices where magnitude[index] != 0 { count = 2 &* index &+ 2 }
        let natural =
            count <= 4
            ? Integer.Natural(UInt128(magnitude[1]) << 64 | UInt128(magnitude[0]))
            : Integer.Natural(words: (0..<count).map { UInt32(truncatingIfNeeded: magnitude[$0 / 2] >> ($0 % 2 * 32)) })
        let sum = Integer(magnitude: natural, negative: isNegative)
        return spilled.isZero ? sum : sum + spilled
    }

    private mutating func accumulate(_ one: Integer, _ other: Integer, isSubtracted: Bool) {
        let (left, right) = (one.magnitude, other.magnitude)
        let (m, n) = (left.count, right.count)
        guard m > 0, n > 0 else { return }
        guard m &+ n <= 46 else {
            let product = Integer(magnitude: left * right, negative: isSubtracted)
            spilled += product
            return
        }
        let height = min(m / 2 + m % 2, 24)
        let width = min(n / 2 + n % 2, 24)
        var factors = InlineArray<24, UInt64>(repeating: 0)
        for index in 0..<width { factors[index] = right.limb(at: index) }
        for i in 0..<height {
            let factor = UInt128(left.limb(at: i))
            var carry: UInt64 = 0
            for j in 0..<width {
                let product = factor &* UInt128(factors[j]) &+ UInt128(carry)
                let limb = UInt128(limbs[i &+ j])
                let sum = isSubtracted ? limb &- UInt128(UInt64(truncatingIfNeeded: product)) : limb &+ UInt128(UInt64(truncatingIfNeeded: product))
                limbs[i &+ j] = UInt64(truncatingIfNeeded: sum)
                carry = UInt64(truncatingIfNeeded: product >> 64) &+ (UInt64(truncatingIfNeeded: sum >> 64) & 1)
            }
            var position = i + width
            while carry != 0, position < limbs.count {
                var overflow: Bool
                if isSubtracted {
                    (limbs[position], overflow) = limbs[position].subtractingReportingOverflow(carry)
                } else {
                    (limbs[position], overflow) = limbs[position].addingReportingOverflow(carry)
                }
                carry = overflow ? 1 : 0
                position &+= 1
            }
        }
    }
}

extension Integer.Sum: Swift.Sendable {}
