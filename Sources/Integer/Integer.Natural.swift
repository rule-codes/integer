extension Integer {
    internal struct Natural: Hashable, Sendable, Comparable {
        internal let small: UInt128
        internal let large: [UInt32]

        private init(small: UInt128, large: [UInt32]) {
            self.small = small
            self.large = large
        }

        internal init(_ value: UInt128 = 0) {
            self.init(small: value, large: [])
        }

        internal init(words: [UInt32]) {
            var count = words.count
            while count > 0, words[count - 1] == 0 { count -= 1 }
            if count <= 4 {
                var value: UInt128 = 0
                for index in (0..<count).reversed() {
                    value = value << 32 | UInt128(words[index])
                }
                self.init(value)
            } else {
                self.init(small: 0, large: count == words.count ? words : Array(words[..<count]))
            }
        }
    }
}

extension Integer.Natural {
    internal var isZero: Bool { large.isEmpty && small == 0 }

    internal var isOdd: Bool { large.isEmpty ? small & 1 != 0 : large[0] & 1 != 0 }

    internal var count: Int { large.isEmpty ? (128 - small.leadingZeroBitCount + 31) / 32 : large.count }

    internal func word(at index: Int) -> UInt32 {
        guard large.isEmpty else { return index < large.count ? large[index] : 0 }
        return index < 4 ? UInt32(truncatingIfNeeded: small >> (index * 32)) : 0
    }

    internal var words: [UInt32] {
        guard large.isEmpty else { return large }
        return (0..<count).map { word(at: $0) }
    }

    internal static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.large.isEmpty, rhs.large.isEmpty { return lhs.small < rhs.small }
        if lhs.large.count != rhs.large.count { return lhs.large.count < rhs.large.count }
        for (left, right) in zip(lhs.large.reversed(), rhs.large.reversed()) where left != right {
            return left < right
        }
        return false
    }

    internal static func + (lhs: Self, rhs: Self) -> Self {
        if lhs.large.isEmpty, rhs.large.isEmpty {
            let (sum, overflow) = lhs.small.addingReportingOverflow(rhs.small)
            if !overflow { return Self(sum) }
        }
        let width = max(lhs.count, rhs.count)
        var words: [UInt32] = []
        words.reserveCapacity(width + 1)
        var carry: UInt64 = 0
        for index in 0..<width {
            let sum = UInt64(lhs.word(at: index)) + UInt64(rhs.word(at: index)) + carry
            words.append(UInt32(truncatingIfNeeded: sum))
            carry = sum >> 32
        }
        if carry != 0 { words.append(UInt32(carry)) }
        return Self(words: words)
    }

    internal static func - (lhs: Self, rhs: Self) -> Self {
        precondition(lhs >= rhs)
        if lhs.large.isEmpty { return Self(lhs.small - rhs.small) }
        var words = lhs.large
        var borrow: UInt64 = 0
        for index in words.indices {
            let right = UInt64(rhs.word(at: index)) + borrow
            let left = UInt64(words[index])
            words[index] = UInt32(truncatingIfNeeded: left &- right)
            borrow = left < right ? 1 : 0
        }
        return Self(words: words)
    }

    internal static func * (lhs: Self, rhs: Self) -> Self {
        if lhs.isZero || rhs.isZero { return Self() }
        if lhs.large.isEmpty, rhs.large.isEmpty {
            let (high, low) = lhs.small.multipliedFullWidth(by: rhs.small)
            if high == 0 { return Self(low) }
        }
        let left = lhs.words
        let right = rhs.words
        var words = [UInt32](repeating: 0, count: left.count + right.count)
        for i in left.indices {
            var carry: UInt64 = 0
            for j in right.indices {
                let index = i + j
                let product = UInt64(left[i]) * UInt64(right[j]) + UInt64(words[index]) + carry
                words[index] = UInt32(truncatingIfNeeded: product)
                carry = product >> 32
            }
            words[i + right.count] = UInt32(carry)
        }
        return Self(words: words)
    }
    internal static func += (lhs: inout Self, rhs: Self) { lhs = lhs + rhs }
    internal static func -= (lhs: inout Self, rhs: Self) { lhs = lhs - rhs }
    internal static func *= (lhs: inout Self, rhs: Self) { lhs = lhs * rhs }

    internal func divided(by divisor: Self) -> (quotient: Self, remainder: Self) {
        precondition(!divisor.isZero)
        if self < divisor { return (Self(), self) }
        if large.isEmpty {
            let result = small.quotientAndRemainder(dividingBy: divisor.small)
            return (Self(result.quotient), Self(result.remainder))
        }
        let words = large
        if divisor.large.isEmpty, divisor.small <= UInt128(UInt32.max) {
            let divisor = UInt64(divisor.small)
            var quotient = words
            var remainder: UInt64 = 0
            for index in words.indices.reversed() {
                let dividend = (remainder << 32) | UInt64(words[index])
                quotient[index] = UInt32(dividend / divisor)
                remainder = dividend % divisor
            }
            return (Self(words: quotient), Self(UInt128(remainder)))
        }
        var quotient = [UInt32](repeating: 0, count: words.count)
        var remainder = Self()
        for index in words.indices.reversed() {
            for bit in (0..<32).reversed() {
                remainder = remainder + remainder + Self(UInt128((words[index] >> bit) & 1))
                if remainder >= divisor {
                    remainder -= divisor
                    quotient[index] |= UInt32(1) << bit
                }
            }
        }
        return (Self(words: quotient), remainder)
    }

    internal static func gcd(_ lhs: Self, _ rhs: Self) -> Self {
        var left = lhs
        var right = rhs
        while !right.isZero {
            (left, right) = (right, left.divided(by: right).remainder)
        }
        return left
    }

    internal var decimal: String {
        if isZero { return "0" }
        var value = self
        var digits: [String] = []
        while !value.isZero {
            let result = value.divided(by: Self(1_000_000_000))
            let part = String(result.remainder.small)
            digits.append(result.quotient.isZero ? part : String(repeating: "0", count: 9 - part.count) + part)
            value = result.quotient
        }
        return digits.reversed().joined()
    }
}

extension Integer.Natural {
    internal var bitWidth: Int {
        if large.isEmpty { return 128 - small.leadingZeroBitCount }
        return large.count * 32 - (large.last ?? 0).leadingZeroBitCount
    }
    internal func root(_ degree: Int) -> Self? {
        precondition(degree > 0)
        if self == Self(1) || isZero || degree == 1 { return self }
        guard degree <= bitWidth else { return nil }
        let bits = (bitWidth - 1) / degree + 1
        var low = Self(1)
        var high: Self
        if bits < 128 {
            high = Self(UInt128(1) << bits)
        } else {
            var words = [UInt32](repeating: 0, count: bits / 32 + 1)
            words[bits / 32] = UInt32(1) << (bits % 32)
            high = Self(words: words)
        }
        while low <= high {
            let middle = (low + high).divided(by: Self(2)).quotient
            var value = Self(1)
            for _ in 0..<degree {
                value *= middle
                if value > self { break }
            }
            if value == self { return middle }
            if value < self { low = middle + Self(1) } else { high = middle - Self(1) }
        }
        return nil
    }
}
