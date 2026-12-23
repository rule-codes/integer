extension Integer {
    public enum Error: Swift::Error, Hashable {
        case zeroDivisor
        case negativeExponent
        case negativeDifference
    }
}
