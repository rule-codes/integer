#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Integer
    import Rounding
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
        func `Integer.Shift.right(by:rounding:) of a machine integer is inline`() throws {
            Self.record("Integer.Shift.right(by:rounding:)", expected: 0) {
                do throws(Rounding.Error) {
                    Benchmark.consume(try Int.max.shifted.right(by: 3 as Int))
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
