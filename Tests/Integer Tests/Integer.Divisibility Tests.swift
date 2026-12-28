import Integer
import Random
import Testing

enum `Integer.Divisibility Tests` {}

extension `Integer.Divisibility Tests` {
    @Suite struct `Integer divisibility covers signed boundaries` {
        @Test func `Signed minima are widened before taking magnitudes`() {
            #expect(Integer.gcd(Integer(Int8.min), 0) == 128)
            #expect(Integer.lcm(Integer(Int8.min), 3) == 384)
            #expect(Integer.lcm(Integer(Int64.min), 3).description == "27670116110564327424")
        }

        @Test func `Machine integers give back their own type, or none where the result does not fit`() {
            #expect(Integer.gcd(Int8.min, 2) == Int8(2))
            #expect(Integer.gcd(Int8.min, 0) == nil)
            #expect(Integer.gcd(Int8.min, .min) == nil)
            #expect(Integer.lcm(Int8.min, 3) == nil)
            #expect(Integer.lcm(Int8.min, .min) == nil)
            #expect(Integer.lcm(UInt8(16), 24) == UInt8(48))
            #expect(Integer.lcm(UInt8(32), 24) == UInt8(96))
            #expect(Integer.lcm(UInt8(32), 9) == nil)
            #expect(Integer.gcd(Int128.min, Int128(1) << 100) == Int128(1) << 100)
            #expect(Integer.lcm(UInt128.max, 1) == UInt128.max)
        }

        @Test func `The greatest common divisor of long numbers is the one Euclid's steps give`() throws {
            var generator = Random.Splitmix64(seed: 6588)
            func number() -> Integer {
                let words = (0..<Int.random(in: 0...12, using: &generator)).map { _ in
                    Bool.random(using: &generator) ? UInt32.random(in: .min ... .max, using: &generator) : .max
                }
                return Integer(Integer.Natural(words: words))
            }
            func euclid(_ lhs: Integer, _ rhs: Integer) throws -> Integer {
                var (left, right) = (lhs, rhs)
                while !right.isZero { (left, right) = (right, try left.quotientAndRemainder(dividingBy: right).remainder) }
                return left
            }
            for _ in 0..<2_000 {
                let shared = number()
                let (x, y) = (number() * shared, number() * shared)
                #expect(Integer.gcd(x, y) == (try euclid(x, y)))
                #expect(Integer.gcd(x, x + shared) == (try euclid(x, x + shared)))
            }
        }

        @Test func `The divisibility identity holds across the signed byte domain`() throws {
            for a in -128...127 {
                for b in -12...12 {
                    let x = Integer(a)
                    let y = Integer(b)
                    let gcd = Integer.gcd(x, y)
                    let lcm = Integer.lcm(x, y)
                    #expect(Integer.gcd(Int8(a), Int8(b)) == gcd.exactly(Int8.self))
                    #expect(Integer.lcm(Int8(a), Int8(b)) == lcm.exactly(Int8.self))
                    #expect(gcd * lcm == (x * y).absolute)
                    if !gcd.isZero {
                        #expect(try x.quotientAndRemainder(dividingBy: gcd).remainder == .zero)
                        #expect(try y.quotientAndRemainder(dividingBy: gcd).remainder == .zero)
                    }
                }
            }
        }
    }
}

extension `Integer.Divisibility Tests` {
    @Suite
    struct `Integer divisibility finds common factors and multiples` {
    }
}

extension `Integer.Divisibility Tests`.`Integer divisibility finds common factors and multiples` {
    @Suite struct `Integer common factors and multiples obey divisibility identities` {}

    @Suite struct `Integer common factors and multiples normalize signs and zero` {}

    @Suite struct `No integer divisibility integration cases are defined` {}

    @Suite(.serialized) struct `No integer divisibility performance cases are defined` {}
}

extension `Integer.Divisibility Tests`.`Integer divisibility finds common factors and multiples`.`Integer common factors and multiples obey divisibility identities` {
    @Test
    func `GCD of 24 and 36 equals 12`() {
        #expect(Integer.gcd(24, 36) == 12)
    }

    @Test
    func `GCD of coprime numbers equals 1`() {
        #expect(Integer.gcd(17, 13) == 1)
    }

    @Test
    func `The greatest common divisor equals the divisor when one value divides the other`() {
        #expect(Integer.gcd(100, 25) == 25)
    }

    @Test
    func `LCM of 4 and 6 equals 12`() {
        #expect(Integer.lcm(4, 6) == 12)
    }

    @Test
    func `LCM of coprime numbers equals product`() {
        #expect(Integer.lcm(3, 5) == 15)
    }

    @Test
    func `LCM of 12 and 18 equals 36`() {
        #expect(Integer.lcm(12, 18) == 36)
    }
}

extension `Integer.Divisibility Tests`.`Integer divisibility finds common factors and multiples`.`Integer common factors and multiples normalize signs and zero` {
    @Test
    func `GCD with zero returns other value`() {
        #expect(Integer.gcd(0, 5) == 5)
        #expect(Integer.gcd(5, 0) == 5)
        #expect(Integer.gcd(0, 0) == 0)
    }

    @Test
    func `Greatest common divisors use the magnitudes of negative inputs`() {
        #expect(Integer.gcd(-24, 36) == 12)
        #expect(Integer.gcd(24, -36) == 12)
        #expect(Integer.gcd(-24, -36) == 12)
    }

    @Test
    func `LCM with zero returns zero`() {
        #expect(Integer.lcm(0, 5) == 0)
        #expect(Integer.lcm(5, 0) == 0)
    }

    @Test
    func `Least common multiples use the magnitudes of negative inputs`() {
        #expect(Integer.lcm(-4, 6) == 12)
        #expect(Integer.lcm(4, -6) == 12)
    }
}
