import Integer
import Testing

enum `Integer Floating Point Tests` {}

extension `Integer Floating Point Tests` {
    @Suite struct `Integer conversion rounds in the requested floating point format` {
        @Test func `Signed short integers agree with Swift conversions`() {
            for value in Int(Int16.min)...Int(Int16.max) {
                let integer = Integer(value)
                #expect(integer.approximation(as: Float16.self) == Float16(value))
                #expect(integer.approximation(as: Float.self) == Float(value))
                #expect(integer.approximation(as: Double.self) == Double(value))
            }
        }

        @Test func `Guard and sticky bits distinguish halfway values`() throws {
            let base = powerOfTwo(100)
            let half = powerOfTwo(76)
            let lower = Float(sign: .plus, exponent: 100, significand: 1)
            #expect((base + half).approximation(as: Float.self) == lower)
            #expect((base + half + 1).approximation(as: Float.self) == lower.nextUp)
            #expect((base + half - 1).approximation(as: Float.self) == lower)
            #expect((base + half * 3).approximation(as: Float.self) == lower.nextUp.nextUp)
            #expect((-(base + half + 1)).approximation(as: Float.self) == -lower.nextUp)
        }

        @Test func `Huge integers retain a finite scaled representation`() {
            let huge = powerOfTwo(4096)
            let scaled = huge.approximation(scaled: Float16.self)
            #expect(scaled.significand == 1 && scaled.exponent == 4096)
            #expect(huge.approximation(as: Float16.self) == .infinity)
            #expect((-huge).approximation(as: Double.self) == -.infinity)
            #expect(Integer.zero.approximation(as: Float.self).sign == .plus)
        }

        @Test func `A whole floating point value gives the integer it is`() {
            for value in Int(Int16.min)...Int(Int16.max) {
                #expect(Integer(exactly: Double(value)) == Integer(value))
                #expect(Integer(exactly: Float(value)) == Integer(value))
            }
            for exponent in [0, 1, 23, 24, 52, 53, 127, 128, 129, 1000, 1023] {
                let value = Double(sign: .minus, exponent: exponent, significand: 1)
                #expect(Integer(exactly: value) == -powerOfTwo(exponent))
                #expect(Integer(exactly: value)?.approximation == value)
            }
            let largest = (powerOfTwo(53) - 1) * powerOfTwo(971)
            #expect(Integer(exactly: Double.greatestFiniteMagnitude) == largest)
            #expect(Integer(exactly: Float16(65504)) == 65504)
            #expect(Integer(exactly: -0.0) == .zero)
        }

        @Test func `A fraction is refused exactly and dropped toward zero`() {
            for (value, whole) in [(0.5, 0), (-0.99, 0), (1.5, 1), (-1.5, -1), (4_503_599_627_370_495.5, 4_503_599_627_370_495)] {
                #expect(Integer(exactly: value) == nil)
                #expect(Integer(towardZero: value) == Integer(whole))
            }
            #expect(Integer(towardZero: Double.leastNonzeroMagnitude) == .zero)
            for value in [Double.infinity, -.infinity, .nan] {
                #expect(Integer(exactly: value) == nil)
                #expect(Integer(towardZero: value) == nil)
            }
        }

        #if arch(x86_64) && !os(Windows)
            @Test func `A Float80 keeps its explicit leading bit`() {
                #expect(Integer(exactly: Float80(UInt64.max)) == Integer(UInt64.max))
                #expect(Integer(towardZero: Float80(-2.5)) == -2)
            }

            @Test func `A Float80 is the nearest one, and a tie goes to the even one`() {
                let base = UInt128(1) << 100
                let unit = UInt128(1) << 37
                for value in [
                    0, 1, 3, 1 << 63, UInt128(UInt64.max), UInt128(UInt64.max) + 1, base, base + unit / 2 - 1, base + unit / 2,
                    base + unit / 2 + 1, base + unit, base + unit * 3 / 2, base + unit * 3 / 2 + 1, base + unit * 2, .max,
                ] {
                    #expect(Integer(value).approximation(as: Float80.self) == Float80(value))
                    #expect((-Integer(value)).approximation(as: Float80.self) == -Float80(value))
                }
                let scaled = Integer(-3).approximation(scaled: Float80.self)
                #expect(scaled.significand == -1.5 && scaled.exponent == 1)
            }
        #endif
    }
}

private func powerOfTwo(_ exponent: Int) -> Integer {
    (0..<exponent).reduce(Integer.one) { value, _ in value * 2 }
}
