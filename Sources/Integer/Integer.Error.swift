extension Integer {
    public enum Error: Swift::Error, Hashable, Sendable {
        case zeroDivisor
        case negativeExponent
    }
}
