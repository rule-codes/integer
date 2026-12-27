extension Integer.Natural {
    public static func random(below bound: Self, using generator: inout some RandomNumberGenerator) -> Self? {
        guard !bound.isZero else { return nil }
        let length = bound.distance(to: Self(1)).length.magnitude
        var candidate = bits(length, using: &generator)
        while candidate >= bound { candidate = bits(length, using: &generator) }
        return candidate
    }

    public static func random(
        length: some Swift::BinaryInteger,
        using generator: inout some RandomNumberGenerator
    ) -> Self? {
        guard length >= 0, let length = Int(exactly: length)?.magnitude else { return nil }
        guard length > 0 else { return Self() }
        return bits(length - 1, using: &generator) + Self(1) << (length - 1)
    }

    private static func bits(_ length: UInt, using generator: inout some RandomNumberGenerator) -> Self {
        var words = [UInt32](repeating: 0, count: Int((length &+ 31) / 32))
        for index in words.indices {
            words[index] = generator.next()
        }
        if !words.isEmpty { words[word: words.endIndex &- 1] >>= (32 - length % 32) % 32 }
        return Self(words: words)
    }
}
