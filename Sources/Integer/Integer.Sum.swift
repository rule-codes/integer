extension Integer {
    public struct Sum {
        private var words = InlineArray<48, UInt32>(repeating: 0)
        private var spilled = Integer.zero

        public init() {}
    }
}

private let capacity = 48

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
        if words[capacity - 1] >> 31 != 0 { return -1 }
        for index in 0..<capacity where words[index] != 0 { return 1 }
        return 0
    }

    public var value: Integer {
        let isNegative = words[capacity - 1] >> 31 != 0
        var magnitude = words
        if isNegative {
            var carry: UInt64 = 1
            for index in 0..<capacity {
                let sum = UInt64(~magnitude[index]) + carry
                magnitude[index] = UInt32(truncatingIfNeeded: sum)
                carry = sum >> 32
            }
        }
        var count = capacity
        while count > 0, magnitude[count - 1] == 0 { count -= 1 }
        let natural: Integer.Natural
        if count <= 4 {
            var small: UInt128 = 0
            for index in 0..<4 { small |= UInt128(magnitude[index]) << (index * 32) }
            natural = Integer.Natural(small)
        } else {
            natural = Integer.Natural(words: (0..<count).map { magnitude[$0] })
        }
        let sum = Integer(magnitude: natural, negative: isNegative)
        return spilled.isZero ? sum : sum + spilled
    }

    private mutating func accumulate(_ one: Integer, _ other: Integer, isSubtracted: Bool) {
        let (left, right) = (one.magnitude, other.magnitude)
        let (m, n) = (left.count, right.count)
        guard m > 0, n > 0 else { return }
        guard m + n < capacity - 1 else {
            let product = Integer(magnitude: left * right, negative: isSubtracted)
            spilled += product
            return
        }
        for i in 0..<m {
            let factor = UInt64(left.word(at: i))
            var carry: UInt64 = 0
            var borrow: UInt64 = 0
            var position = i
            for j in 0..<n {
                let product = factor * UInt64(right.word(at: j)) + carry
                carry = product >> 32
                let part = product & 0xFFFF_FFFF
                if isSubtracted {
                    let difference = UInt64(words[position]) &- part &- borrow
                    words[position] = UInt32(truncatingIfNeeded: difference)
                    borrow = difference >> 63
                } else {
                    let sum = UInt64(words[position]) + part + borrow
                    words[position] = UInt32(truncatingIfNeeded: sum)
                    borrow = sum >> 32
                }
                position += 1
            }
            var rest = carry + borrow
            while rest != 0, position < capacity {
                if isSubtracted {
                    let difference = UInt64(words[position]) &- rest
                    words[position] = UInt32(truncatingIfNeeded: difference)
                    rest = difference >> 63
                } else {
                    let sum = UInt64(words[position]) + rest
                    words[position] = UInt32(truncatingIfNeeded: sum)
                    rest = sum >> 32
                }
                position += 1
            }
        }
    }
}

extension Integer.Sum: Swift.Sendable {}
