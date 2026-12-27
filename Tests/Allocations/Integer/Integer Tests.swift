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

        static let wide: Integer = 0xf123_4567_89ab_cdef_f123_4567_89ab_cdef_f123_4567_89ab_cdef_f123_4567_89ab_cdef
        static let modulus: Integer = 0xc000_0000_0000_0000_0000_0000_0000_0000_0000_0000_0000_0001

        @Test
        func `Integer.quotientAndRemainder(dividingBy:) of a value above 2^128 divides by words`() throws {
            Self.record("Integer.quotientAndRemainder(dividingBy:)", expected: 3) {
                do throws(Integer.Error) {
                    Benchmark.consume(try Self.wide.quotientAndRemainder(dividingBy: Self.modulus))
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Integer.quotientAndRemainder(flooredBy:) of a small value is inline`() {
            Self.record("Integer.quotientAndRemainder(flooredBy:)", expected: 0) {
                do throws(Integer.Error) {
                    Benchmark.consume(try (-Self.large).quotientAndRemainder(flooredBy: 12))
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Integer.power(_:modulo:) of a value above 2^128 squares and divides`() throws {
            Self.record("Integer.power(_:modulo:)", expected: 91) {
                do throws(Integer.Error) {
                    Benchmark.consume(try Self.wide.power(65537, modulo: Self.modulus))
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Integer.init(integerLiteral:) of a small literal is inline`() {
            Self.record("Integer.init(integerLiteral:)", expected: 0) {
                let value: Integer = 1_000_000
                Benchmark.consume(value)
            }
        }

        @Test
        func `Integer.init(from:) of a small value is inline`() throws {
            let decoder = Text.Decoder(text: "1000000")
            Self.record("Integer.init(from:)", expected: 0) {
                do { Benchmark.consume(try Integer(from: decoder)) } catch {}
            }
        }

        @Test
        func `Integer.encode(to:) makes the description and boxes it`() throws {
            let encoder = Text.Encoder()
            Self.record("Integer.encode(to:)", expected: 2) {
                do { try Self.large.encode(to: encoder) } catch {}
            }
        }
    }

    extension Allocations {
        static let natural: Integer.Natural = 0xffff_ffff

        @Test
        func `Integer.init(sign:magnitude:) is inline`() {
            Self.record("Integer.init(sign:magnitude:)", expected: 0) {
                Benchmark.consume(Integer(sign: .minus, magnitude: Self.natural))
            }
        }

        @Test
        func `Integer.init(exactly:) of a small value is inline`() {
            Self.record("Integer.init(exactly:)", expected: 0) { Benchmark.consume(Integer(exactly: 1_000_000.0)) }
        }

        @Test
        func `Integer.init(towardZero:) of a small value is inline`() {
            Self.record("Integer.init(towardZero:)", expected: 0) { Benchmark.consume(Integer(towardZero: -1.5)) }
        }

        @Test
        func `Integer.init(_:radix:) of short text is inline`() {
            Self.record("Integer.init(_:radix:)", expected: 0) { Benchmark.consume(Integer("-ff", radix: 16)) }
        }

        @Test
        func `Integer.description(radix:) makes the text`() {
            Self.record("Integer.description(radix:)", expected: 1) { Benchmark.consume(Self.large.description(radix: 2)) }
        }

        @Test
        func `Integer.Natural.init(exactly:) of a machine integer is inline`() {
            Self.record("Integer.Natural.init(exactly:)", expected: 0) { Benchmark.consume(Integer.Natural(exactly: 5)) }
        }

        @Test
        func `Integer.Natural.init(_:radix:) of short text is inline`() {
            Self.record("Integer.Natural.init(_:radix:)", expected: 0) {
                Benchmark.consume(Integer.Natural("ff", radix: 16))
            }
        }

        @Test
        func `Integer.Natural.description(radix:) makes the text`() {
            Self.record("Integer.Natural.description(radix:)", expected: 1) {
                Benchmark.consume(Self.natural.description(radix: 2))
            }
        }
    }

    enum Text {
        struct Decoder: Swift.Decoder, SingleValueDecodingContainer {
            let text: String
            var codingPath: [any CodingKey] { [] }
            var userInfo: [CodingUserInfoKey: Any] { [:] }
            func container<Key: CodingKey>(keyedBy type: Key.Type) throws -> KeyedDecodingContainer<Key> { fatalError("not used") }
            func unkeyedContainer() throws -> any UnkeyedDecodingContainer { fatalError("not used") }
            func singleValueContainer() throws -> any SingleValueDecodingContainer { self }
            func decodeNil() -> Bool { false }
            func decode<T: Decodable>(_ type: T.Type) throws -> T {
                guard let value = text as? T else { fatalError("not used") }
                return value
            }
        }

        struct Encoder: Swift.Encoder, SingleValueEncodingContainer {
            var codingPath: [any CodingKey] { [] }
            var userInfo: [CodingUserInfoKey: Any] { [:] }
            func container<Key: CodingKey>(keyedBy type: Key.Type) -> KeyedEncodingContainer<Key> { fatalError("not used") }
            func unkeyedContainer() -> any UnkeyedEncodingContainer { fatalError("not used") }
            func singleValueContainer() -> any SingleValueEncodingContainer { self }
            func encodeNil() throws {}
            func encode<T: Encodable>(_ value: T) throws { Benchmark.consume(value) }
        }
    }
#endif
