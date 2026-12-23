extension Integer.Natural {
    public static func random(below bound: Self, using generator: inout some RandomNumberGenerator) -> Self? {
        guard !bound.isZero else { return nil }
        let length = bound.reduced(by: Self(1)).length
        while true {
            let candidate = bits(length, using: &generator)
            if candidate < bound { return candidate }
        }
    }

    public static func random(
        length: some Swift::BinaryInteger,
        using generator: inout some RandomNumberGenerator
    ) -> Self? {
        guard let length = Int(exactly: length), length >= 0 else { return nil }
        guard length > 0 else { return Self() }
        return bits(length - 1, using: &generator) + Self(1) << (length - 1)
    }

    private static func bits(_ length: Int, using generator: inout some RandomNumberGenerator) -> Self {
        var words = [UInt32](repeating: 0, count: (length + 31) / 32)
        for index in words.indices {
            words[index] = generator.next()
        }
        if let last = words.indices.last { words[last] >>= (32 - length % 32) % 32 }
        return Self(words: words)
    }
}
