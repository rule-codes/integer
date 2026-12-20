#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Integer
    import Testing

    extension Allocations {
        static let large = Integer(1_000_000)
        static let other = Integer(360)

        @Test
        func `Integer.one is inline`() {
            Self.record("Integer.one", expected: 0) { Benchmark.consume(Integer.one) }
        }

        @Test
        func `Integer.init(_:) of a machine integer is inline`() {
            Self.record("Integer.init(_:)", expected: 0) { Benchmark.consume(Integer(UInt64.max)) }
        }

        @Test
        func `Integer.root(_:) of a small value is inline`() {
            Self.record("Integer.root(_:)", expected: 0) { Benchmark.consume(Self.large.root(2)) }
        }

        @Test
        func `Integer.gcd(_:_:) divides until the remainder is zero`() {
            Self.record("Integer.gcd(_:_:)", expected: 0) { Benchmark.consume(Integer.gcd(Self.large, Self.other)) }
        }

        @Test
        func `Integer.lcm(_:_:) divides by the greatest common divisor and multiplies`() {
            Self.record("Integer.lcm(_:_:)", expected: 0) { Benchmark.consume(Integer.lcm(Self.large, Self.other)) }
        }
    }
#endif
