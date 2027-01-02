public import Byte

extension Integer {
    public struct Natural: Hashable, Sendable {
        @usableFromInline internal let small: UInt128
        @usableFromInline internal let large: [UInt32]

        private init(small: UInt128, large: [UInt32]) {
            self.small = small
            self.large = large
        }

        @usableFromInline internal init(_ value: UInt128 = 0) {
            self.init(small: value, large: [])
        }

        @usableFromInline internal init(words: consuming [UInt32]) {
            while let last = words.last, last == 0 { words.removeLast() }
            if words.count <= 4 {
                self.init(words.reversed().reduce(0) { $0 << 32 | UInt128($1) })
            } else {
                self.init(small: 0, large: words)
            }
        }
    }
}

extension [UInt32] {
    @inlinable internal subscript(word index: Int) -> UInt32 {
        get { UInt(bitPattern: index) < UInt(bitPattern: count) ? self[index] : 0 }
        set { self[index] = newValue }
    }

    fileprivate mutating func divide(by divisor: UInt64) -> UInt64 {
        var remainder: UInt64 = 0
        for index in indices.reversed() {
            let result = (remainder << 32 | UInt64(self[word: index])).quotientAndRemainder(dividingBy: divisor)
            self[word: index] = UInt32(truncatingIfNeeded: result.quotient)
            remainder = result.remainder
        }
        return remainder
    }
}

extension Integer.Natural {
    public static var zero: Self { Self() }

    public static var one: Self { Self(1) }

    public var isZero: Bool { large.isEmpty && small == 0 }

    public var isOdd: Bool { large.isEmpty ? small & 1 != 0 : large[word: 0] & 1 != 0 }

    internal var count: Int { large.isEmpty ? (128 - small.leadingZeroBitCount + 31) / 32 : large.count }

    @inlinable internal func word(at index: Int) -> UInt32 {
        guard large.isEmpty else { return large[word: index] }
        return index < 4 ? UInt32(truncatingIfNeeded: small &>> (index &* 32)) : 0
    }

    internal func limb(at index: Int) -> UInt64 {
        guard large.isEmpty else { return UInt64(large[word: 2 &* index &+ 1]) << 32 | UInt64(large[word: 2 &* index]) }
        return index < 2 ? UInt64(truncatingIfNeeded: small &>> (index &* 64)) : 0
    }

    internal var words: [UInt32] {
        guard large.isEmpty else { return large }
        return (0..<count).map { word(at: $0) }
    }

    public static func + (lhs: Self, rhs: Self) -> Self {
        if lhs.large.isEmpty, rhs.large.isEmpty {
            let (sum, overflow) = lhs.small.addingReportingOverflow(rhs.small)
            if !overflow { return Self(sum) }
        }
        return Self(words: sum(of: lhs, and: rhs))
    }

    private static func sum(of lhs: Self, and rhs: Self) -> [UInt32] {
        let width = max(lhs.count, rhs.count)
        var words: [UInt32] = []
        words.reserveCapacity(width &+ 1)
        var sum: UInt64 = 0
        for index in 0..<width {
            sum = UInt64(lhs.word(at: index)) + UInt64(rhs.word(at: index)) + (sum >> 32)
            words.append(UInt32(truncatingIfNeeded: sum))
        }
        if sum >> 32 != 0 { words.append(UInt32(truncatingIfNeeded: sum >> 32)) }
        return words
    }

    public static func - (lhs: Self, rhs: Self) throws(Integer.Error) -> Self {
        guard lhs >= rhs else { throw .negativeDifference }
        return lhs.distance(to: rhs)
    }

    internal func distance(to other: Self) -> Self {
        if large.isEmpty, other.large.isEmpty {
            let (difference, isBelow) = small.subtractingReportingOverflow(other.small)
            return Self(isBelow ? 0 &- difference : difference)
        }
        return self < other ? other.reduced(by: self) : reduced(by: other)
    }

    private func reduced(by lower: Self) -> Self {
        var words = large
        var borrow: UInt64 = 0
        for index in words.indices {
            let right = UInt64(lower.word(at: index)) &+ borrow
            let left = UInt64(words[index])
            words[index] = UInt32(truncatingIfNeeded: left &- right)
            borrow = left < right ? 1 : 0
        }
        return Self(words: words)
    }

    public static func * (lhs: Self, rhs: Self) -> Self {
        if lhs.isZero || rhs.isZero { return Self() }
        if lhs.large.isEmpty, rhs.large.isEmpty {
            let (high, low) = lhs.small.multipliedFullWidth(by: rhs.small)
            if high == 0 { return Self(low) }
            return Self(words: Self.halves(low: low, high: high))
        }
        return Self(words: product(of: lhs, and: rhs))
    }

    private static func halves(low: UInt128, high: UInt128) -> [UInt32] {
        (0..<8).map { UInt32(truncatingIfNeeded: ($0 < 4 ? low : high) &>> ($0 &* 32)) }
    }

    private static func product(of lhs: Self, and rhs: Self) -> [UInt32] {
        let m = lhs.count / 2 + lhs.count % 2
        let n = rhs.count / 2 + rhs.count % 2
        return withUnsafeTemporaryAllocation(of: UInt64.self, capacity: m &+ 2 &* n) { buffer in
            let limbs = unsafe Limbs(buffer: buffer)
            for j in 0..<n { limbs[j] = rhs.limb(at: j) }
            for j in 0..<n { limbs[n &+ j] = 0 }
            for i in 0..<m {
                let factor = UInt128(lhs.limb(at: i))
                var carry: UInt64 = 0
                for j in 0..<n {
                    let position = n &+ i &+ j
                    let sum = factor &* UInt128(limbs[j]) &+ UInt128(limbs[position]) &+ UInt128(carry)
                    limbs[position] = UInt64(truncatingIfNeeded: sum)
                    carry = UInt64(truncatingIfNeeded: sum >> 64)
                }
                limbs[2 &* n &+ i] = carry
            }
            return unsafe [UInt32](unsafeUninitializedCapacity: 2 &* (m &+ n)) { words, count in
                for k in 0..<m + n {
                    let limb = limbs[n &+ k]
                    unsafe words.initializeElement(at: 2 &* k, to: UInt32(truncatingIfNeeded: limb))
                    unsafe words.initializeElement(at: 2 &* k &+ 1, to: UInt32(truncatingIfNeeded: limb >> 32))
                }
                count = 2 &* (m &+ n)
            }
        }
    }

    public static func += (lhs: inout Self, rhs: Self) { lhs = lhs + rhs }

    public static func -= (lhs: inout Self, rhs: Self) throws(Integer.Error) { lhs = try lhs - rhs }

    public static func *= (lhs: inout Self, rhs: Self) { lhs = lhs * rhs }

    public func quotientAndRemainder(
        dividingBy divisor: Self
    ) throws(Integer.Error) -> (quotient: Self, remainder: Self) {
        guard !divisor.isZero else { throw .zeroDivisor }
        return divided(by: divisor)
    }

    internal func divided(by divisor: Self) -> (quotient: Self, remainder: Self) {
        if self < divisor { return (Self(), self) }
        guard divisor.small != 0 else { return longDivided(by: divisor.large) }
        if large.isEmpty {
            let result = small.quotientAndRemainder(dividingBy: divisor.small)
            return (Self(result.quotient), Self(result.remainder))
        }
        guard let word = UInt32(exactly: divisor.small) else { return longDivided(by: divisor.words) }
        var quotient = large
        let remainder = quotient.divide(by: UInt64(word))
        return (Self(words: quotient), Self(UInt128(remainder)))
    }

    private func longDivided(by divisor: [UInt32]) -> (quotient: Self, remainder: Self) {
        let length = divisor.count
        let shift = divisor[word: length &- 1].leadingZeroBitCount
        let scaled = Self.shiftedLeft(divisor, by: shift, after: 0)
        var rest = Self.shiftedLeft(large, by: shift, after: 0)
        var quotient = [UInt32](repeating: 0, count: max(0, large.count &- length &+ 1))
        let base: UInt64 = 1 << 32
        let first = UInt64(scaled[word: length &- 1])
        let second = UInt64(scaled[word: length &- 2])
        for offset in quotient.indices.reversed() {
            let top = offset &+ length
            let leading = UInt64(rest[word: top]) << 32 | UInt64(rest[word: top &- 1])
            var (digit, left) = leading.quotientAndRemainder(dividingBy: first)
            while digit >= base || digit &* second > left << 32 | UInt64(rest[word: top &- 2]) {
                digit &-= 1
                left &+= first
                if left >= base { break }
            }
            var row = rest.mutableSpan
            if Self.subtract(digit, times: scaled.span, from: &row, at: offset) {
                digit &-= 1
                Self.add(scaled.span, to: &row, at: offset)
            }
            quotient[word: offset] = UInt32(truncatingIfNeeded: digit)
        }
        for index in rest.indices {
            let pair = UInt64(rest[word: index &+ 1]) << 32 | UInt64(rest[index])
            rest[index] = UInt32(truncatingIfNeeded: pair >> shift)
        }
        return (Self(words: quotient), Self(words: rest))
    }

    private static func subtract(
        _ digit: UInt64,
        times divisor: Span<UInt32>,
        from rest: inout MutableSpan<UInt32>,
        at offset: Int
    ) -> Bool {
        var carry: UInt64 = 0
        var borrow: UInt64 = 0
        for index in divisor.indices {
            let position = offset + index
            let product = digit &* UInt64(divisor[index]) &+ carry
            carry = product >> 32
            let difference = UInt64(rest[position]) &- (product & 0xffff_ffff) &- borrow
            rest[position] = UInt32(truncatingIfNeeded: difference)
            borrow = difference >> 63
        }
        return borrow != 0
    }

    private static func add(_ divisor: Span<UInt32>, to rest: inout MutableSpan<UInt32>, at offset: Int) {
        var sum: UInt64 = 0
        for index in divisor.indices {
            let position = offset + index
            sum = UInt64(rest[position]) + UInt64(divisor[index]) + (sum >> 32)
            rest[position] = UInt32(truncatingIfNeeded: sum)
        }
    }

    private static func shiftedLeft(_ words: [UInt32], by shift: Int, after zeros: Int) -> [UInt32] {
        var result: [UInt32] = []
        result.reserveCapacity(zeros &+ words.count &+ 1)
        result.append(contentsOf: repeatElement(0, count: max(0, zeros)))
        var wide: UInt64 = 0
        for word in words {
            wide = UInt64(word) << shift | wide >> 32
            result.append(UInt32(truncatingIfNeeded: wide))
        }
        result.append(UInt32(truncatingIfNeeded: wide >> 32))
        return result
    }

    public static func gcd(_ lhs: Self, _ rhs: Self) -> Self {
        var (left, right) = lhs < rhs ? (rhs, lhs) : (lhs, rhs)
        while !right.large.isEmpty {
            let shift = left.length &- 62
            var (x, y) = (left.leading(from: shift), right.leading(from: shift))
            var (a, b, c, d): (Int64, Int64, Int64, Int64) = (1, 0, 0, 1)
            while let quotient = Self.quotient(x &+ a, y &+ c), quotient == Self.quotient(x &+ b, y &+ d) {
                (a, c) = (c, a &- quotient &* c)
                (b, d) = (d, b &- quotient &* d)
                (x, y) = (y, x &- quotient &* y)
            }
            if b == 0 {
                (left, right) = (right, left.divided(by: right).remainder)
            } else {
                (left, right) = (combined(a, left, b, right), combined(c, left, d, right))
            }
        }
        if right.isZero { return left }
        var (x, y) = (right.small, left.divided(by: right).remainder.small)
        while y != 0 { (x, y) = (y, x % y) }
        return Self(x)
    }

    private static func quotient(_ dividend: Int64, _ divisor: Int64) -> Int64? {
        let (quotient, overflow) = dividend.dividedReportingOverflow(by: divisor)
        return overflow ? nil : quotient
    }

    private func leading(from index: Int) -> Int64 {
        let low = UInt64(bits(from: index))
        return Int64(bitPattern: UInt64(bits(from: index &+ 32)) << 32 | low)
    }

    private static func combined(_ a: Int64, _ lhs: Self, _ b: Int64, _ rhs: Self) -> Self {
        var words = [UInt32](repeating: 0, count: max(lhs.count, rhs.count))
        var carry: Int128 = 0
        for index in words.indices {
            let sum = Int128(a) &* Int128(lhs.word(at: index)) &+ Int128(b) &* Int128(rhs.word(at: index)) &+ carry
            words[index] = UInt32(truncatingIfNeeded: sum)
            carry = sum >> 32
        }
        return Self(words: words)
    }

    public static func lcm(_ lhs: Self, _ rhs: Self) -> Self {
        guard !lhs.isZero, !rhs.isZero else { return Self() }
        return lhs.divided(by: gcd(lhs, rhs)).quotient * rhs
    }

    public func power(_ exponent: Self, modulo modulus: Self) throws(Integer.Error) -> Self {
        guard !modulus.isZero else { throw .zeroDivisor }
        return raised(to: exponent, modulo: modulus)
    }

    internal func raised(to exponent: Self, modulo modulus: Self) -> Self {
        let base = divided(by: modulus).remainder
        var result = Self(1).divided(by: modulus).remainder
        if modulus.large.isEmpty, let modulus = UInt64(exactly: modulus.small) {
            let base = UInt64(truncatingIfNeeded: base.small)
            var result = UInt64(truncatingIfNeeded: result.small)
            for index in stride(from: exponent.length &- 1, through: 0, by: -1) {
                result = Self.product(of: result, and: result, modulo: modulus)
                if exponent.bit(at: index) { result = Self.product(of: result, and: base, modulo: modulus) }
            }
            return Self(UInt128(result))
        }
        for index in stride(from: exponent.length &- 1, through: 0, by: -1) {
            result = (result * result).divided(by: modulus).remainder
            if exponent.bit(at: index) {
                result = (result * base).divided(by: modulus).remainder
            }
        }
        return result
    }

    private static func product(of one: UInt64, and other: UInt64, modulo modulus: UInt64) -> UInt64 {
        modulus.dividingFullWidth(one.multipliedFullWidth(by: other)).remainder
    }

    public func root<Degree: Swift::BinaryInteger>(_ degree: Degree) -> Self? {
        guard let result = root(towardZero: degree), result.remainder.isZero else { return nil }
        return result.root
    }
}

@safe private struct Limbs {
    let buffer: UnsafeMutableBufferPointer<UInt64>
}

extension Limbs {
    fileprivate subscript(index: Int) -> UInt64 {
        get { unsafe buffer[index] }
        nonmutating set { unsafe buffer[index] = newValue }
    }
}

extension Integer.Natural {
    @inlinable public init<Word: Swift::FixedWidthInteger & Swift::UnsignedInteger>(words: some Swift::Sequence<Word>) {
        var low: UInt128 = 0
        var width = 0
        var rest = words.makeIterator()
        while let word = rest.next() {
            guard width &+ Word.bitWidth <= UInt128.bitWidth else {
                self.init(low, width: width, then: word, &rest, count: words.underestimatedCount)
                return
            }
            low |= UInt128(truncatingIfNeeded: word) &<< UInt128(truncatingIfNeeded: width)
            width &+= Word.bitWidth
        }
        self.init(low)
    }

    @inlinable internal init<Word: Swift::FixedWidthInteger & Swift::UnsignedInteger>(
        _ low: UInt128,
        width: Int,
        then first: Word,
        _ rest: inout some Swift::IteratorProtocol<Word>,
        count: Int
    ) {
        var parts: [UInt32] = []
        parts.reserveCapacity((max(8, min(count, 1 << 32)) &* Word.bitWidth &+ 31) / 32)
        for index in 0..<4 where index &* 32 &+ 32 <= width {
            parts.append(UInt32(truncatingIfNeeded: low >> (index * 32)))
        }
        var filled = width % 32
        var pending = UInt64(truncatingIfNeeded: low >> (width &- filled))
        Self.append(first, to: &parts, &pending, &filled)
        while let word = rest.next() { Self.append(word, to: &parts, &pending, &filled) }
        if pending != 0 { parts.append(UInt32(truncatingIfNeeded: pending)) }
        self.init(words: parts)
    }

    @inlinable internal static func append<Word: Swift::FixedWidthInteger & Swift::UnsignedInteger>(
        _ word: Word,
        to parts: inout [UInt32],
        _ pending: inout UInt64,
        _ filled: inout Int
    ) {
        for offset in stride(from: 0, to: Word.bitWidth, by: 32) {
            let part = UInt32(truncatingIfNeeded: word >> offset)
            if Word.bitWidth % 32 == 0 {
                parts.append(part)
            } else {
                pending |= UInt64(part) << filled
                filled &+= min(32, Word.bitWidth &- offset)
                if filled >= 32 {
                    parts.append(UInt32(truncatingIfNeeded: pending))
                    pending >>= 32
                    filled &-= 32
                }
            }
        }
    }

    @inlinable public func words<Word: Swift::FixedWidthInteger & Swift::UnsignedInteger>(
        as type: Word.Type
    ) -> [Word] {
        let count = max(0, (length &+ Word.bitWidth &- 1) / Word.bitWidth)
        if Word.bitWidth == 64, !large.isEmpty {
            var words = [Word](repeating: 0, count: count)
            for index in 0..<large.count / 2 {
                words[index] =
                    Word(truncatingIfNeeded: large[index &* 2]) | Word(truncatingIfNeeded: large[index &* 2 &+ 1]) << 32
            }
            if large.count % 2 != 0 { words[large.count / 2] = Word(truncatingIfNeeded: large[word: large.count &- 1]) }
            return words
        }
        return (0..<count).map { index in
            var word: Word = 0
            for offset in stride(from: 0, to: Word.bitWidth, by: 32) {
                word |= Word(truncatingIfNeeded: bits(from: index &* Word.bitWidth &+ offset)) << offset
            }
            return word
        }
    }

    @usableFromInline internal func bits(from index: Int) -> UInt32 { bits(at: index / 32, from: index % 32) }

    private func bits(at index: Int, from shift: Int) -> UInt32 {
        let pair = UInt64(word(at: index &+ 1)) << 32 | UInt64(word(at: index))
        return UInt32(truncatingIfNeeded: pair >> shift)
    }

    public var length: Int {
        if large.isEmpty { return 128 - small.leadingZeroBitCount }
        return large.count &* 32 &- large[word: large.count &- 1].leadingZeroBitCount
    }

    public var leadingWord: UInt64 {
        let width = length
        if width >= UInt64.bitWidth { return UInt64(bits(from: width &- 32)) << 32 | UInt64(bits(from: width &- 64)) }
        return isZero ? 0 : UInt64(truncatingIfNeeded: small) << (UInt64.bitWidth &- width)
    }

    public var zeros: (leading: Int, trailing: Int) {
        guard !isZero else { return (0, 0) }
        let leading = count &* 32 &- length
        guard let index = large.firstIndex(where: { $0 != 0 }) else { return (leading, small.trailingZeroBitCount) }
        return (leading, index &* 32 &+ large[word: index].trailingZeroBitCount)
    }

    public func bit(at index: some Swift::BinaryInteger) -> Bool {
        guard let index = Int(exactly: index), index >= 0 else { return false }
        return word(at: index / 32) >> (index % 32) & 1 != 0
    }
}

extension Integer.Natural {
    @inlinable public init(bigEndian bytes: some Swift::BidirectionalCollection<Byte>) {
        let contiguous = bytes.withContiguousStorageIfAvailable { buffer in
            unsafe Self(bigEndian: buffer.span)
        }
        self = contiguous ?? Self(words: bytes.reversed().lazy.map({ $0.bitPattern }))
    }

    @usableFromInline internal init(bigEndian bytes: Span<Byte>) {
        guard bytes.count > UInt128.bitWidth / 8 else {
            var value: UInt128 = 0
            for index in bytes.indices { value = value << 8 | UInt128(bytes[index].bitPattern) }
            self.init(value)
            return
        }
        var words = [UInt32](repeating: 0, count: bytes.count / 4 + 1)
        for index in words.indices.dropLast() {
            let word = unsafe bytes.bytes.unsafeLoadUnaligned(
                fromByteOffset: bytes.count &- (index &+ 1) &* 4,
                as: UInt32.self
            )
            words[word: index] = UInt32(bigEndian: word)
        }
        for index in bytes.indices.prefix(bytes.count % 4) {
            words[word: bytes.count / 4] = words[word: bytes.count / 4] << 8 | UInt32(bytes[index].bitPattern)
        }
        self.init(words: words)
    }

    public var bytes: [Byte] { filled(size) }

    private var size: Int { (length &+ 7) / 8 }

    public func bytes(count: some Swift::BinaryInteger) -> [Byte]? {
        guard let count = Int(exactly: count), size <= count else { return nil }
        return filled(count)
    }

    private func filled(_ count: Int) -> [Byte] {
        unsafe [Byte](unsafeUninitializedCapacity: count) { buffer, initialized in
            let raw = UnsafeMutableRawBufferPointer(buffer)
            var end = count
            var rest = small
            if !large.isEmpty {
                for word in large where end >= 4 {
                    end &-= 4
                    unsafe raw.storeBytes(of: word.bigEndian, toByteOffset: end, as: UInt32.self)
                }
                rest = UInt128(large[word: count / 4])
            }
            while end > 0 {
                end -= 1
                unsafe raw[end] = UInt8(truncatingIfNeeded: rest)
                rest >>= 8
            }
            initialized = count
        }
    }
}

extension Integer.Natural {
    @inlinable public static func << <Count: Swift::BinaryInteger>(lhs: Self, rhs: Count) -> Self {
        let count = UInt(clamping: rhs.magnitude)
        return rhs < 0 ? lhs.lowered(by: count) : lhs.raised(by: count)
    }

    @inlinable public static func >> <Count: Swift::BinaryInteger>(lhs: Self, rhs: Count) -> Self {
        let count = UInt(clamping: rhs.magnitude)
        return rhs < 0 ? lhs.raised(by: count) : lhs.lowered(by: count)
    }

    public static func <<= <Count: Swift::BinaryInteger>(lhs: inout Self, rhs: Count) { lhs = lhs << rhs }

    public static func >>= <Count: Swift::BinaryInteger>(lhs: inout Self, rhs: Count) { lhs = lhs >> rhs }

    @usableFromInline internal func raised(by count: UInt) -> Self {
        if isZero { return self }
        if large.isEmpty, count <= small.leadingZeroBitCount { return Self(small << count) }
        return Self(words: Self.shiftedLeft(words, by: Int(count % 32), after: Int(count / 32)))
    }

    @usableFromInline internal func lowered(by count: UInt) -> Self {
        if large.isEmpty { return Self(small >> count) }
        guard count < length else { return Self() }
        let whole = Int(count / 32)
        let shift = Int(count % 32)
        if length &- whole &* 32 &- shift <= UInt128.bitWidth {
            var value: UInt128 = 0
            for part in 0..<4 { value |= UInt128(bits(from: (whole &+ part) &* 32 &+ shift)) << (part * 32) }
            return Self(value)
        }
        return Self(words: large.indices.dropFirst(whole).map { bits(at: $0, from: shift) })
    }

    public static func & (lhs: Self, rhs: Self) -> Self {
        if lhs.large.isEmpty || rhs.large.isEmpty { return Self(lhs.lowest & rhs.lowest) }
        return Self(words: zip(lhs.large, rhs.large).map { $0 & $1 })
    }

    public static func | (lhs: Self, rhs: Self) -> Self {
        if lhs.large.isEmpty, rhs.large.isEmpty { return Self(lhs.small | rhs.small) }
        let width = max(lhs.count, rhs.count)
        return Self(words: (0..<width).map { lhs.word(at: $0) | rhs.word(at: $0) })
    }

    public static func ^ (lhs: Self, rhs: Self) -> Self {
        if lhs.large.isEmpty, rhs.large.isEmpty { return Self(lhs.small ^ rhs.small) }
        let width = max(lhs.count, rhs.count)
        return Self(words: (0..<width).map { lhs.word(at: $0) ^ rhs.word(at: $0) })
    }

    public static func &= (lhs: inout Self, rhs: Self) { lhs = lhs & rhs }

    public static func |= (lhs: inout Self, rhs: Self) { lhs = lhs | rhs }

    public static func ^= (lhs: inout Self, rhs: Self) { lhs = lhs ^ rhs }

    private var lowest: UInt128 {
        guard !large.isEmpty else { return small }
        return large.prefix(4).reversed().reduce(0) { $0 << 32 | UInt128($1) }
    }
}

extension Integer.Natural {
    public init<T: Swift::UnsignedInteger>(_ value: T) {
        self.init(magnitude: value)
    }

    public init?<T: Swift::BinaryInteger>(exactly value: T) {
        guard value >= 0 else { return nil }
        self.init(magnitude: value.magnitude)
    }

    @inlinable internal init<T: Swift::BinaryInteger>(magnitude value: T) {
        guard let small = UInt128(exactly: value) else {
            self.init(words: value.words)
            return
        }
        self.init(small)
    }

    public func exactly<T: Swift::FixedWidthInteger>(_ type: T.Type) -> T? {
        guard large.isEmpty else {
            guard length <= T.bitWidth else { return nil }
            var magnitude: T.Magnitude = 0
            for word in large.reversed() {
                magnitude = magnitude << 32 | T.Magnitude(truncatingIfNeeded: word)
            }
            return T(exactly: magnitude)
        }
        return T(exactly: small)
    }

    public func clamped<T: Swift::FixedWidthInteger>(_ type: T.Type) -> T { exactly(type) ?? .max }
}

extension Integer.Natural: Swift::Comparable {
    public static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.large.isEmpty, rhs.large.isEmpty { return lhs.small < rhs.small }
        if lhs.large.count != rhs.large.count { return lhs.large.count < rhs.large.count }
        for (left, right) in zip(lhs.large.reversed(), rhs.large.reversed()) where left != right {
            return left < right
        }
        return false
    }
}

extension Integer.Natural: Swift::ExpressibleByIntegerLiteral {
    public init(integerLiteral value: UInt128) { self.init(value) }
}

extension Integer.Natural: Swift::CustomStringConvertible {
    public var description: String { text(radix: 10) }

    public func description(radix: some Swift::BinaryInteger) -> String? {
        guard let radix = Self.checked(radix) else { return nil }
        return text(radix: radix)
    }

    internal static func checked(_ radix: some Swift::BinaryInteger) -> Int? {
        guard let radix = Int(exactly: radix), radix >= 2, radix <= 36 else { return nil }
        return radix
    }

    internal func text(radix: Int) -> String {
        guard !large.isEmpty else { return String(small, radix: radix) }
        if radix.nonzeroBitCount == 1 { return description(bitsPerDigit: radix.trailingZeroBitCount) }
        let scale = UInt64(truncatingIfNeeded: radix)
        var width = 1
        var divisor = scale
        while divisor &* scale <= UInt64(UInt32.max) {
            divisor &*= scale
            width &+= 1
        }
        var rest = large
        var parts: [String] = []
        parts.reserveCapacity(length / 26 + 1)
        while !rest.isEmpty {
            let remainder = rest.divide(by: divisor)
            while let last = rest.last, last == 0 { rest.removeLast() }
            let part = String(remainder, radix: radix)
            parts.append(rest.isEmpty ? part : String(repeating: "0", count: max(0, width &- part.utf8.count)) + part)
        }
        return parts.reversed().joined()
    }

    private func description(bitsPerDigit: Int) -> String {
        let count = (length &+ bitsPerDigit &- 1) / bitsPerDigit
        let mask: UInt64 = (1 << bitsPerDigit) &- 1
        return String(unsafeUninitializedCapacity: count) { buffer in
            var pending: UInt64 = 0
            var held = 0
            var next = 0
            for position in stride(from: count &- 1, through: 0, by: -1) {
                if held < bitsPerDigit, next < large.count {
                    pending |= UInt64(large[word: next]) << held
                    held &+= 32
                    next &+= 1
                }
                let digit = UInt8(truncatingIfNeeded: pending & mask)
                unsafe buffer[position] = digit &+ 48 &+ (digit < 10 ? 0 : 39)
                pending >>= bitsPerDigit
                held &-= bitsPerDigit
            }
            return count
        }
    }
}

extension Integer.Natural: Swift::LosslessStringConvertible {
    public init?(_ description: String) { self.init(description, radix: 10) }

    public init?(_ description: String, radix: some Swift::BinaryInteger) {
        let digits = Substring(description).utf8
        self.init(digits: digits.first == 43 ? digits.dropFirst() : digits, radix: radix)
    }

    internal init?(digits: Substring.UTF8View, radix: some Swift::BinaryInteger) {
        guard let radix = Self.checked(radix), !digits.isEmpty else { return nil }
        let base = UInt128(radix)
        var value = Self()
        var part: UInt128 = 0
        var scale: UInt128 = 1
        for digit in digits {
            let number: UInt8
            switch digit {
            case 48...57: number = digit &- 48
            case 65...90: number = digit &- 55
            case 97...122: number = digit &- 87
            default: return nil
            }
            guard number < radix else { return nil }
            if scale > UInt128.max / base {
                value = value * Self(scale) + Self(part)
                part = 0
                scale = 1
            }
            part = part &* base &+ UInt128(number)
            scale &*= base
        }
        self = value * Self(scale) + Self(part)
    }
}

extension Integer.Natural {
    public func inverse(modulo modulus: Self) throws(Integer.Error) -> Self? {
        guard !modulus.isZero else { throw .zeroDivisor }
        var previous = (remainder: modulus, factor: Self())
        var current = (remainder: divided(by: modulus).remainder, factor: Self(1))
        var isNegative = true
        while !current.remainder.isZero {
            let (quotient, remainder) = previous.remainder.divided(by: current.remainder)
            (previous, current) = (current, (remainder, previous.factor + quotient * current.factor))
            isNegative = !isNegative
        }
        guard previous.remainder == Self(1) else { return nil }
        return isNegative && !previous.factor.isZero ? modulus.distance(to: previous.factor) : previous.factor
    }

    @inlinable public func power(_ exponent: some Swift::BinaryInteger) throws(Integer.Error) -> Self {
        guard exponent >= 0 else { throw .negativeExponent }
        return raised(to: exponent)
    }

    @inlinable internal func raised(to exponent: some Swift::BinaryInteger) -> Self {
        var result = Self(1)
        var square = self
        var rest = exponent
        while rest > 0 {
            if rest & 1 == 1 { result *= square }
            rest >>= 1
            if rest > 0 { square *= square }
        }
        return result
    }

    public func root(towardZero degree: some Swift::BinaryInteger) -> (root: Self, remainder: Self)? {
        let count = Int(clamping: degree)
        guard count > 0 else { return nil }
        if isZero || count == 1 { return (self, Self()) }
        guard count < length else { return (Self(1), distance(to: Self(1))) }
        let others = Self((count &- 1).magnitude)
        var root = Self(1) << ((length &- 1) / count &+ 1)
        var next = root
        repeat {
            root = next
            next =
                (others * root + divided(by: root.raised(to: count &- 1)).quotient)
                .divided(by: Self(count.magnitude)).quotient
        } while next < root
        return (root, distance(to: root.raised(to: count)))
    }
}
