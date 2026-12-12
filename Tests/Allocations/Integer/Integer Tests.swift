#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Integer
    import Testing

    extension Allocations {
        static let large = Integer(UInt64.max) * Integer(UInt64.max)
        static let other = Integer(UInt64.max) * Integer(1 << 40)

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
            Self.record("Integer.root(_:)", expected: 1) { Benchmark.consume(Self.large.root(2)) }
        }

        @Test
        func `Integer.gcd(_:_:) divides until the remainder is zero`() {
            Self.record("Integer.gcd(_:_:)", expected: 1) { Benchmark.consume(Integer.gcd(Self.large, Self.other)) }
        }

        @Test
        func `Integer.lcm(_:_:) divides by the greatest common divisor and multiplies`() {
            Self.record("Integer.lcm(_:_:)", expected: 1) { Benchmark.consume(Integer.lcm(Self.large, Self.other)) }
        }
    }
#endif
