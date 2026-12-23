extension Integer {
    @frozen public enum Primality: Hashable {
        case prime
        case probable
        case rejected
    }
}

extension Integer.Primality {
    public static let bound: Integer.Natural = 3_317_044_064_679_887_385_961_981

    static let bases: [Integer.Natural] = [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41]
}

extension Integer.Natural {
    public var primality: Integer.Primality {
        let result = primality(bases: Integer.Primality.bases)
        return result == .probable && self < Integer.Primality.bound ? .prime : result
    }

    public func primality(bases: some Swift::Sequence<Self>) -> Integer.Primality {
        guard self > Self(3) else { return self > Self(1) ? .prime : .rejected }
        guard isOdd else { return .rejected }
        let last = reduced(by: Self(1))
        let twos = last.zeros.trailing
        let odd = last >> twos
        return bases.allSatisfy { isStrong(base: $0, last: last, odd: odd, twos: twos) } ? .probable : .rejected
    }

    private func isStrong(base: Self, last: Self, odd: Self, twos: Int) -> Bool {
        do throws(Integer.Error) {
            var value = try base.power(odd, modulo: self)
            if value == Self(1) || value == last || base.divided(by: self).remainder.isZero { return true }
            for _ in 1..<twos {
                value = (value * value).divided(by: self).remainder
                if value == last { return true }
            }
            return false
        } catch {
            preconditionFailure()
        }
    }
}
