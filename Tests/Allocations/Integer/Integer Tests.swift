#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Integer
    import Testing

    extension Allocations {
        static let large = Integer(1_000_000)
        static let other = Integer(360)

        @Test
        func `Integer.one keeps its words`() {
            Self.record("Integer.one", expected: 1) { Benchmark.consume(Integer.one) }
        }

        @Test
        func `Integer.init(_:) keeps its words`() {
            Self.record("Integer.init(_:)", expected: 1) { Benchmark.consume(Integer(UInt64.max)) }
        }

        @Test
        func `Integer.root(_:) keeps the words of its root`() {
            // CEILING: Newton's method makes a new value at each step.
            Self.record("Integer.root(_:)", expected: 63) { Benchmark.consume(Self.large.root(2)) }
        }

        @Test
        func `Integer.gcd(_:_:) divides until the remainder is zero`() {
            // CEILING: Euclid's method makes a new remainder at each step.
            Self.record("Integer.gcd(_:_:)", expected: 7) { Benchmark.consume(Integer.gcd(Self.large, Self.other)) }
        }

        @Test
        func `Integer.lcm(_:_:) divides by the greatest common divisor and multiplies`() {
            // CEILING: the greatest common divisor, a quotient and a product, each a new value.
            Self.record("Integer.lcm(_:_:)", expected: 9) { Benchmark.consume(Integer.lcm(Self.large, Self.other)) }
        }
    }
#endif
