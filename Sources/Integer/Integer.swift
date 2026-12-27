public struct Integer: Hashable, Sendable {
    public let magnitude: Natural
    public let isNegative: Bool

    @usableFromInline internal init(magnitude: Natural, negative: Bool) {
        self.magnitude = magnitude
        self.isNegative = !magnitude.isZero && negative
    }
}

extension Integer {
    public init(_ magnitude: Natural) { self.init(magnitude: magnitude, negative: false) }

    public init(sign: FloatingPointSign, magnitude: Natural) {
        self.init(magnitude: magnitude, negative: sign == .minus)
    }

    public static var zero: Self { Self(magnitude: Natural(), negative: false) }
    public static var one: Self { Self(magnitude: Natural(1), negative: false) }
    public var isZero: Bool { magnitude.isZero }
    public var absolute: Self { Self(magnitude: magnitude, negative: false) }
    public var isOdd: Bool { magnitude.isOdd }
    public var length: Int { magnitude.length }
}

extension Integer {
    public static prefix func - (value: Self) -> Self {
        Self(magnitude: value.magnitude, negative: !value.isNegative)
    }

    public static func + (lhs: Self, rhs: Self) -> Self {
        if lhs.isNegative == rhs.isNegative {
            return Self(magnitude: lhs.magnitude + rhs.magnitude, negative: lhs.isNegative)
        }
        return Self(
            magnitude: lhs.magnitude.distance(to: rhs.magnitude),
            negative: lhs.magnitude < rhs.magnitude ? rhs.isNegative : lhs.isNegative
        )
    }
    public static func - (lhs: Self, rhs: Self) -> Self { lhs + (-rhs) }
    public static func * (lhs: Self, rhs: Self) -> Self {
        Self(magnitude: lhs.magnitude * rhs.magnitude, negative: lhs.isNegative != rhs.isNegative)
    }
    public static func += (lhs: inout Self, rhs: Self) { lhs = lhs + rhs }
    public static func -= (lhs: inout Self, rhs: Self) { lhs = lhs - rhs }
    public static func *= (lhs: inout Self, rhs: Self) { lhs = lhs * rhs }

    public func quotientAndRemainder(dividingBy divisor: Self) throws(Error) -> (quotient: Self, remainder: Self) {
        guard !divisor.isZero else { throw .zeroDivisor }
        let result = magnitude.divided(by: divisor.magnitude)
        return (
            Self(magnitude: result.quotient, negative: isNegative != divisor.isNegative),
            Self(magnitude: result.remainder, negative: isNegative)
        )
    }

    public func quotientAndRemainder(flooredBy divisor: UInt) throws(Error) -> (quotient: Self, remainder: UInt) {
        guard divisor != 0 else { throw .zeroDivisor }
        let result = magnitude.divided(by: Natural(UInt128(divisor)))
        let remainder = UInt(truncatingIfNeeded: result.remainder.small)
        guard isNegative, remainder != 0 else {
            return (Self(magnitude: result.quotient, negative: isNegative), remainder)
        }
        return (Self(magnitude: result.quotient + Natural(1), negative: true), divisor &- remainder)
    }

    public static func gcd(_ lhs: Self, _ rhs: Self) -> Self {
        Self(Natural.gcd(lhs.magnitude, rhs.magnitude))
    }

    public func root<Degree: Swift::BinaryInteger>(_ degree: Degree) -> Self? {
        guard !isNegative || degree.trailingZeroBitCount == 0, let root = magnitude.root(degree) else { return nil }
        return Self(magnitude: root, negative: isNegative)
    }
}

extension Integer {

    @inlinable public func approximation<Scalar: BinaryFloatingPoint>(as type: Scalar.Type) -> Scalar {
        let value = approximation(scaled: type)
        return Scalar(
            sign: isNegative ? .minus : .plus,
            exponent: Scalar.Exponent(clamping: value.exponent),
            significand: value.significand.magnitude
        )
    }

    @inlinable public func approximation<Scalar: BinaryFloatingPoint>(
        scaled type: Scalar.Type
    ) -> (significand: Scalar, exponent: Int) {
        guard !magnitude.isZero else { return (0, 0) }
        let width = magnitude.length
        let dropped = UInt64.bitWidth &- Scalar.significandBitCount &- 1
        if dropped > 0 {
            let word = magnitude.leadingWord
            let (kept, half) = (word >> dropped, UInt64(1) << (dropped &- 1))
            let rest = word & (half &+ half &- 1)
            let isAbove = rest > half || rest == half && magnitude.zeros.trailing < width &- UInt64.bitWidth
            let isUp = isAbove || rest == half && kept & 1 == 1
            let significand = Scalar(
                sign: isNegative ? .minus : .plus,
                exponent: Scalar.Exponent(clamping: 0 &- Scalar.significandBitCount),
                significand: Scalar(isUp ? kept &+ 1 : kept)
            )
            return (significand, width &- 1)
        }
        let precision = Scalar.significandBitCount &+ 1
        let retained = min(width, precision)
        let last = width &- retained
        var significand: Scalar = 0
        var weight: Scalar = 1
        for index in stride(from: width &- 1, through: last, by: -1) {
            if magnitude.bit(at: index) { significand += weight }
            weight /= 2
        }
        if last > 0, magnitude.bit(at: last &- 1) {
            let sticky = magnitude.zeros.trailing < last &- 1
            if sticky || magnitude.bit(at: last) { significand = significand.nextUp }
        }
        return (isNegative ? -significand : significand, width &- 1)
    }
}

extension Integer {
    @inlinable public init<T: Swift::BinaryInteger>(_ value: T) {
        self.init(magnitude: Natural(magnitude: value.magnitude), negative: value < 0)
    }

    public func exactly<T: Swift::FixedWidthInteger>(_ type: T.Type) -> T? {
        guard isNegative else { return magnitude.exactly(type) }
        guard let magnitude = magnitude.exactly(T.Magnitude.self), magnitude <= T.min.magnitude else { return nil }
        return 0 &- T(truncatingIfNeeded: magnitude)
    }

    public func clamped<T: Swift::FixedWidthInteger>(_ type: T.Type) -> T {
        exactly(type) ?? (isNegative ? .min : .max)
    }
}

#if !hasFeature(Embedded)
    extension Integer: Swift::Codable {
        public init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            guard let value = Self(text) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Expected a base-ten integer string")
            }
            self = value
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(description)
        }
    }
#endif

extension Integer: Swift::Comparable {
    public static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.isNegative != rhs.isNegative { return lhs.isNegative }
        return lhs.isNegative ? rhs.magnitude < lhs.magnitude : lhs.magnitude < rhs.magnitude
    }
}

extension Integer: Swift::CustomStringConvertible {
    public var description: String { signed(magnitude.description) }

    public func description(radix: some Swift::BinaryInteger) -> String? {
        magnitude.description(radix: radix).map(signed)
    }

    private func signed(_ digits: String) -> String { (isNegative ? "-" : "") + digits }
}

extension Integer {
    public var approximation: Double { approximation(as: Double.self) }
}

extension Integer: Swift::ExpressibleByIntegerLiteral {
    public init(integerLiteral value: Swift::StaticBigInt) {
        guard value.bitWidth > Int.bitWidth else {
            self.init(Int(bitPattern: Self.word(at: 0, of: value, negative: false)))
            return
        }
        let negative = value.signum() < 0
        let count = (value.bitWidth + UInt.bitWidth - 1) / UInt.bitWidth
        guard value.bitWidth <= 128 else {
            let words = (0..<count).map { Self.word(at: $0, of: value, negative: negative) }
            self.init(pattern: Natural(words: words), negative: negative)
            return
        }
        var bits: UInt128 = 0
        for index in 0..<count {
            bits |= UInt128(Self.word(at: index, of: value, negative: negative)) << (index &* UInt.bitWidth)
        }
        self.init(pattern: Natural(bits), negative: negative)
    }

    private static func word(at index: Int, of value: Swift::StaticBigInt, negative: Bool) -> UInt {
        value[index] ^ (negative ? .max : 0)
    }
}

extension Integer: Swift::LosslessStringConvertible {

    public init?(_ description: String) { self.init(description, radix: 10) }

    public init?(_ description: String, radix: some Swift::BinaryInteger) {
        var digits = Substring(description).utf8
        let negative = digits.first == 45
        if negative || digits.first == 43 { digits = digits.dropFirst() }
        guard let magnitude = Natural(digits: digits, radix: radix) else { return nil }
        self.init(magnitude: magnitude, negative: negative)
    }
}

extension Integer {
    public init?<Scalar: Swift::BinaryFloatingPoint>(exactly value: Scalar) {
        guard value.isFinite, value.rounded(.towardZero) == value else { return nil }
        self.init(towardZero: value)
    }

    public init?<Scalar: Swift::BinaryFloatingPoint>(towardZero value: Scalar) {
        guard value.isFinite, let exponent = Int(exactly: value.exponent) else { return nil }
        guard value.magnitude >= 1 else {
            self = .zero
            return
        }
        let digits = Natural(value.significandBitPattern) | Natural(1) << Scalar.significandBitCount
        let magnitude = digits << (exponent &- Scalar.significandBitCount)
        self.init(magnitude: magnitude, negative: value < 0)
    }
}

extension Integer {
    @usableFromInline internal init(pattern: Natural, negative: Bool) {
        self.init(magnitude: negative ? pattern + Natural(1) : pattern, negative: negative)
    }

    @usableFromInline internal var pattern: Natural { isNegative ? magnitude.distance(to: Natural(1)) : magnitude }

    public func bit(at index: some Swift::BinaryInteger) -> Bool {
        index >= 0 && pattern.bit(at: index) != isNegative
    }

    public static prefix func ~ (value: Self) -> Self {
        Self(pattern: value.pattern, negative: !value.isNegative)
    }

    public static func & (lhs: Self, rhs: Self) -> Self {
        let (left, right) = (lhs.pattern, rhs.pattern)
        switch (lhs.isNegative, rhs.isNegative) {
        case (false, false): return Self(left & right)
        case (false, true): return Self(left ^ (left & right))
        case (true, false): return Self(right ^ (left & right))
        case (true, true): return Self(pattern: left | right, negative: true)
        }
    }

    public static func | (lhs: Self, rhs: Self) -> Self { ~(~lhs & ~rhs) }

    public static func ^ (lhs: Self, rhs: Self) -> Self {
        Self(pattern: lhs.pattern ^ rhs.pattern, negative: lhs.isNegative != rhs.isNegative)
    }

    @inlinable public static func << <Count: Swift::BinaryInteger>(lhs: Self, rhs: Count) -> Self {
        rhs < 0 ? lhs >> rhs.magnitude : Self(magnitude: lhs.magnitude << rhs, negative: lhs.isNegative)
    }

    @inlinable public static func >> <Count: Swift::BinaryInteger>(lhs: Self, rhs: Count) -> Self {
        rhs < 0 ? lhs << rhs.magnitude : Self(pattern: lhs.pattern >> rhs, negative: lhs.isNegative)
    }

    public static func &= (lhs: inout Self, rhs: Self) { lhs = lhs & rhs }

    public static func |= (lhs: inout Self, rhs: Self) { lhs = lhs | rhs }

    public static func ^= (lhs: inout Self, rhs: Self) { lhs = lhs ^ rhs }

    public static func <<= <Count: Swift::BinaryInteger>(lhs: inout Self, rhs: Count) { lhs = lhs << rhs }

    public static func >>= <Count: Swift::BinaryInteger>(lhs: inout Self, rhs: Count) { lhs = lhs >> rhs }
}

extension Integer {

    public static func lcm(_ lhs: Self, _ rhs: Self) -> Self {
        Self(Natural.lcm(lhs.magnitude, rhs.magnitude))
    }

    public static func gcd<T: Swift::BinaryInteger>(_ lhs: T, _ rhs: T) -> T? {
        var left = lhs.magnitude
        var right = rhs.magnitude
        while right != 0 {
            (left, right) = (right, left % right)
        }
        return T(exactly: left)
    }

    public static func lcm<T: Swift::BinaryInteger>(_ lhs: T, _ rhs: T) -> T? {
        let multiple = Natural.lcm(Self(lhs).magnitude, Self(rhs).magnitude)
        var value = T.zero
        for index in (0..<multiple.count).reversed() {
            value = value << 32 | T(truncatingIfNeeded: multiple.word(at: index))
        }
        return Self(value) == Self(multiple) ? value : nil
    }
}

extension Integer {

    public func power(_ exponent: Self, modulo modulus: Self) throws(Error) -> Self {
        guard !modulus.isZero else { throw .zeroDivisor }
        guard !exponent.isNegative else { throw .negativeExponent }
        let result = try magnitude.power(exponent.magnitude, modulo: modulus.magnitude)
        guard isNegative, exponent.isOdd, !result.isZero else { return Self(result) }
        return Self(modulus.magnitude.distance(to: result))
    }
}

extension Integer {
    public func inverse(modulo modulus: Self) throws(Error) -> Self? {
        guard let inverse = try magnitude.inverse(modulo: modulus.magnitude) else { return nil }
        return Self(isNegative && !inverse.isZero ? modulus.magnitude.distance(to: inverse) : inverse)
    }

    public func power(_ exponent: some Swift::BinaryInteger) throws(Error) -> Self {
        let result = Self(try magnitude.power(exponent))
        return isNegative && exponent & 1 == 1 ? -result : result
    }

    public func root(towardZero degree: some Swift::BinaryInteger) -> (root: Self, remainder: Self)? {
        guard !isNegative || degree & 1 == 1, let (root, remainder) = magnitude.root(towardZero: degree) else {
            return nil
        }
        return isNegative ? (-Self(root), -Self(remainder)) : (Self(root), Self(remainder))
    }
}
