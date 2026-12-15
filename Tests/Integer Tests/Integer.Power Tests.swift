import Integer
import Testing

enum `Integer.Power Tests` {}

extension `Integer.Power Tests` {
    @Suite struct `Modular powers agree with repeated multiplication` {
        @Test func `Small values agree with a machine integer oracle`() throws {
            for base in -20...20 {
                for exponent in 0...12 {
                    for modulus in [1, 2, 7, 10, 97, -13] {
                        var expected = 1 % abs(modulus)
                        for _ in 0..<exponent { expected = expected * base % abs(modulus) }
                        if expected < 0 { expected += abs(modulus) }
                        let value = try Integer(base).power(Integer(exponent), modulo: Integer(modulus))
                        #expect(value == Integer(expected))
                    }
                }
            }
        }

        @Test func `Fermat's little theorem holds for a large prime`() throws {
            let prime: Integer = 170_141_183_460_469_231_731_687_303_715_884_105_727
            let base: Integer = 123_456_789_012_345_678_901_234_567_890
            #expect(try base.power(prime - 1, modulo: prime) == .one)
            #expect(try base.power(prime, modulo: prime) == base)
        }

        @Test func `A zero modulus and a negative exponent throw`() {
            #expect(throws: Integer.Error.zeroDivisor) { try Integer(2).power(3, modulo: .zero) }
            #expect(throws: Integer.Error.negativeExponent) { try Integer(2).power(-1, modulo: 5) }
        }
    }
}
