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
        return longDivided(by: divisor.words)
    }

    private func longDivided(by divisor: [UInt32]) -> (quotient: Self, remainder: Self) {
        let length = divisor.count
        let shift = divisor[length - 1].leadingZeroBitCount
        let scaled = Self.shiftedLeft(divisor, by: shift, count: length)
        var rest = Self.shiftedLeft(large, by: shift, count: large.count + 1)
        var quotient = [UInt32](repeating: 0, count: large.count - length + 1)
        let base: UInt64 = 1 << 32
        let first = UInt64(scaled[length - 1])
        let second = UInt64(scaled[length - 2])
        for offset in quotient.indices.reversed() {
            let top = UInt64(rest[offset + length]) << 32 | UInt64(rest[offset + length - 1])
            var digit = top / first
            var left = top % first
            while digit >= base || digit * second > left << 32 | UInt64(rest[offset + length - 2]) {
                digit -= 1
                left += first
                if left >= base { break }
            }
            var carry: UInt64 = 0
            var borrow: UInt64 = 0
            for index in 0..<length {
                let product = digit * UInt64(scaled[index]) + carry
                carry = product >> 32
                let difference = UInt64(rest[offset + index]) &- (product & (base - 1)) &- borrow
                rest[offset + index] = UInt32(truncatingIfNeeded: difference)
                borrow = difference >> 63
            }
            let difference = UInt64(rest[offset + length]) &- carry &- borrow
            rest[offset + length] = UInt32(truncatingIfNeeded: difference)
            if difference >> 63 != 0 {
                digit -= 1
                var sum: UInt64 = 0
                for index in 0..<length {
                    sum += UInt64(rest[offset + index]) + UInt64(scaled[index])
                    rest[offset + index] = UInt32(truncatingIfNeeded: sum)
                    sum >>= 32
                }
                rest[offset + length] &+= UInt32(truncatingIfNeeded: sum)
            }
            quotient[offset] = UInt32(truncatingIfNeeded: digit)
        }
        for index in 0..<length {
            let pair = UInt64(rest[index + 1]) << 32 | UInt64(rest[index])
            rest[index] = UInt32(truncatingIfNeeded: pair >> shift)
        }
        rest.removeLast(rest.count - length)
        return (Self(words: quotient), Self(words: rest))
    }

    private static func shiftedLeft(_ words: [UInt32], by shift: Int, count: Int) -> [UInt32] {
        var result = [UInt32](repeating: 0, count: count)
        var carry: UInt32 = 0
        for index in words.indices {
            let wide = UInt64(words[index]) << shift
            result[index] = UInt32(truncatingIfNeeded: wide) | carry
            carry = UInt32(truncatingIfNeeded: wide >> 32)
        }
        if count > words.count { result[words.count] = carry }
        return result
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
        return large.suffix(1).reduce(large.count * 32) { $0 - $1.leadingZeroBitCount }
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
