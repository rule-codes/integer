import Integer
import Random
import Testing

@Suite
struct `Integer+Theory Tests` {}

extension `Integer+Theory Tests` {
    @Test
    func `a value times its inverse is one`() throws {
        var generator = Random.Splitmix64(seed: 1)
        var found = 0
        for length in [8, 64, 127, 128, 129, 300, 1024] {
            for _ in 0..<20 {
                let modulus = Integer(try #require(Integer.Natural.random(length: length, using: &generator)))
                let value = Integer(try #require(Integer.Natural.random(length: length + 5, using: &generator)))
                for value in [value, -value] {
                    let inverse = try value.inverse(modulo: modulus)
                    #expect((inverse == nil) == (Integer.gcd(value, modulus) != .one))
                    guard let inverse else { continue }
                    found += 1
                    #expect(inverse >= .zero && inverse < modulus)
                    #expect(try (value * inverse - .one).quotientAndRemainder(dividingBy: modulus).remainder.isZero)
                }
            }
        }
        #expect(found > 50)
    }

    @Test
    func `small inverses, and values that have none`() throws {
        #expect(try Integer(3).inverse(modulo: 7) == 5)
        #expect(try Integer(-3).inverse(modulo: 7) == 2)
        #expect(try Integer(3).inverse(modulo: -7) == 5)
        #expect(try Integer(5).inverse(modulo: 1) == 0)
        #expect(try Integer(6).inverse(modulo: 9) == nil)
        #expect(try Integer.zero.inverse(modulo: 9) == nil)
        #expect(throws: Integer.Error.zeroDivisor) { try Integer(3).inverse(modulo: .zero) }
    }

    @Test
    func `powers agree with repeated multiplication`() throws {
        for base in -12...12 {
            var expected = Integer.one
            for exponent in 0...60 {
                #expect(try Integer(base).power(exponent) == expected)
                #expect(try Integer(base).power(UInt8(exponent)) == expected)
                expected *= Integer(base)
            }
        }
        #expect(try Integer(2).power(1000) == Integer.one << 1000)
        #expect(throws: Integer.Error.negativeExponent) { try Integer(2).power(-1) }
    }

    @Test
    func `a root is the greatest whose power does not exceed the value`() throws {
        var generator = Random.Splitmix64(seed: 2)
        for length in [1, 2, 31, 32, 33, 127, 128, 129, 500] {
            for degree in [1, 2, 3, 5, 64, 200] {
                let value = Integer(try #require(Integer.Natural.random(length: length, using: &generator)))
                let result = try #require(value.root(towardZero: degree))
                #expect(try result.root.power(degree) + result.remainder == value)
                #expect(result.remainder >= .zero)
                #expect(try (result.root + .one).power(degree) > value)
                #expect(value.root(degree) == (result.remainder.isZero ? result.root : nil))

                guard length * degree <= 2_000 else { continue }
                let exact = try value.power(degree)
                #expect(exact.root(degree) == value)
                let below = try #require((exact - .one).root(towardZero: degree))
                #expect(below.root == value - .one)
            }
        }
    }

    @Test
    func `roots of zero, of negative values and of no degree`() throws {
        let negative = try #require(Integer(-30).root(towardZero: 3))

        #expect(negative == (-3, -3))
        #expect(try #require(Integer.zero.root(towardZero: 5)) == (0, 0))
        #expect(Integer(-4).root(towardZero: 2) == nil)
        #expect(Integer(4).root(towardZero: 0) == nil)
        #expect(Integer(4).root(towardZero: -2) == nil)
    }
}
