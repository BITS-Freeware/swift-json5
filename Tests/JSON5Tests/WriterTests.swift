import Foundation
import XCTest
import JSON5

/// M4: the writer. Unit tests for each option, plus 1,000 seeded random
/// values round-tripping in each style, and strict-JSON output accepted by
/// `JSONSerialization`.
final class WriterTests: XCTestCase {
    // MARK: - Deterministic RNG (SplitMix64)

    struct SeededRNG: RandomNumberGenerator {
        var state: UInt64
        init(seed: UInt64) { state = seed }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    // MARK: - Pools

    /// Number texts that are valid strict-JSON number literals.
    static let strictNumbers = [
        "0", "1", "-1", "42", "-42", "123456789",
        "0.5", "-0.5", "1.5", "-1.5", "123.456",
        "1e10", "1.5e-3", "0.0001", "-0.0001",
        "1e308", "5e-324",
        "18446744073709551615", "-9223372036854775808",
    ]

    /// Number texts that are valid JSON5 but NOT valid strict JSON.
    static let json5OnlyNumbers = [
        "0x1F", "0X1f", "+1", "1.", ".5",
        "Infinity", "-Infinity", "NaN",
    ]

    static let strings = [
        "", "a", "héllo", "line\nbreak", "tab\tchar",
        "quote\"here", "single'here", "back\\slash",
        "emoji \u{1F600}", "control\u{01}\u{02}",
        "trailing\\", "leading\\", "all escapes \"'\\\n\r\t",
    ]

    static let keys = [
        "a", "key", "camelCase", "with-dash", "with_space",
        "with.dot", "123", "1abc", "ünïcode", "key\u{1F600}",
        "$dollar", "_under", "a b c", "tab\tkey",
    ]

    // MARK: - Random value generation

    /// Build a random value of bounded depth. `strict` restricts numbers to
    /// strict-JSON-safe literals.
    func randomValue(
        depth: Int, strict: Bool, rng: inout SeededRNG
    ) -> Value {
        let kinds = [0, 1, 2, 3, 4, 5]
        let kind = kinds[Int(rng.next() % UInt64(kinds.count))]
        switch kind {
        case 0:
            return .null
        case 1:
            return .bool(rng.next() & 1 == 1)
        case 2:
            let pool = strict ? Self.strictNumbers : (Self.strictNumbers + Self.json5OnlyNumbers)
            return .number(pool[Int(rng.next() % UInt64(pool.count))])
        case 3:
            return .string(Self.strings[Int(rng.next() % UInt64(Self.strings.count))])
        case 4:
            let n = Int(rng.next() % 5)
            var items: [Value] = []
            for _ in 0..<n {
                items.append(randomValue(depth: depth + 1, strict: strict, rng: &rng))
            }
            return .array(items)
        default:
            let n = Int(rng.next() % 5)
            var entries: [ObjectEntry] = []
            for _ in 0..<n {
                let k = Self.keys[Int(rng.next() % UInt64(Self.keys.count))]
                entries.append(.init(
                    key: k,
                    value: randomValue(depth: depth + 1, strict: strict, rng: &rng)
                ))
            }
            return .object(entries)
        }
    }

    // MARK: - Round-trip

    func roundTrip(
        _ value: Value, options: Writer.Options,
        file: StaticString = #filePath, line: UInt = #line
    ) throws {
        let text = try Writer(options: options).write(value)
        let parsed = try Parser().parse(text)
        XCTAssertEqual(parsed, value, "round-trip mismatch", file: file, line: line)
    }

    func testStrictRoundTrip1000() throws {
        var rng = SeededRNG(seed: 0x5EED)
        for _ in 0..<1000 {
            let v = randomValue(depth: 0, strict: true, rng: &rng)
            try roundTrip(v, options: .init(strict: true))
        }
    }

    func testCompactRoundTrip1000() throws {
        var rng = SeededRNG(seed: 0x5EED)
        for _ in 0..<1000 {
            let v = randomValue(depth: 0, strict: false, rng: &rng)
            try roundTrip(v, options: .init())
        }
    }

    func testPrettyRoundTrip1000() throws {
        var rng = SeededRNG(seed: 0x5EED)
        for _ in 0..<1000 {
            let v = randomValue(depth: 0, strict: false, rng: &rng)
            try roundTrip(v, options: .init(indent: "  "))
        }
    }

    func testStrictJSONAcceptedByJSONSerialization() throws {
        var rng = SeededRNG(seed: 0xABCD)
        for _ in 0..<200 {
            let v = randomValue(depth: 0, strict: true, rng: &rng)
            let text = try Writer(options: .init(strict: true)).write(v)
            let data = Data(text.utf8)
            // Must be accepted (no throw).
            let _ = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        }
    }

    // MARK: - Basic kinds

    func testNull() throws {
        XCTAssertEqual(try Writer.compact(.null), "null")
    }

    func testBool() throws {
        XCTAssertEqual(try Writer.compact(.bool(true)), "true")
        XCTAssertEqual(try Writer.compact(.bool(false)), "false")
    }

    func testNumberKeepsSourceText() throws {
        XCTAssertEqual(try Writer.compact(.number("0x1F")), "0x1F")
        XCTAssertEqual(try Writer.compact(.number("1.50")), "1.50")
        XCTAssertEqual(try Writer.compact(.number("+1")), "+1")
        XCTAssertEqual(try Writer.compact(.number("01")), "01")
    }

    func testStrictRejectsNonJSONNumbers() {
        XCTAssertThrowsError(try Writer.strictJSON(.number("Infinity")))
        XCTAssertThrowsError(try Writer.strictJSON(.number("NaN")))
        XCTAssertThrowsError(try Writer.strictJSON(.number("0x1F")))
        XCTAssertThrowsError(try Writer.strictJSON(.number("+1")))
        XCTAssertThrowsError(try Writer.strictJSON(.number("01")))
        XCTAssertThrowsError(try Writer.strictJSON(.number("1.")))
        XCTAssertThrowsError(try Writer.strictJSON(.number(".5")))
    }

    func testStrictAllowsValidJSONNumbers() throws {
        XCTAssertEqual(try Writer.strictJSON(.number("0")), "0")
        XCTAssertEqual(try Writer.strictJSON(.number("-1.5e10")), "-1.5e10")
        XCTAssertEqual(try Writer.strictJSON(.number("18446744073709551615")), "18446744073709551615")
    }

    // MARK: - Strings

    func testStringEscapingDouble() throws {
        XCTAssertEqual(try Writer.compact(.string("a\"b")), "\"a\\\"b\"")
        XCTAssertEqual(try Writer.compact(.string("a\\b")), "\"a\\\\b\"")
        XCTAssertEqual(try Writer.compact(.string("a\nb")), "\"a\\nb\"")
        XCTAssertEqual(try Writer.compact(.string("a\tb")), "\"a\\tb\"")
        XCTAssertEqual(try Writer.compact(.string("a\u{01}b")), "\"a\\u0001b\"")
    }

    func testStringEscapingSingle() throws {
        let w = Writer(options: .init(quote: .single))
        XCTAssertEqual(try w.write(.string("a'b")), "'a\\'b'")
        XCTAssertEqual(try w.write(.string("a\"b")), "'a\"b'")
    }

    // MARK: - Keys

    func testUnquotedKeys() throws {
        let w = Writer(options: .init(unquotedKeys: true))
        let v = Value.object([
            .init(key: "foo", value: .number("1")),
            .init(key: "with-dash", value: .number("2")),
            .init(key: "123", value: .number("3")),
        ])
        let text = try w.write(v)
        XCTAssertEqual(text, "{foo:1,\"with-dash\":2,\"123\":3}")
    }

    func testUnquotedKeysRoundTrip() throws {
        let w = Writer(options: .init(unquotedKeys: true))
        let v = Value.object([
            .init(key: "validKey", value: .string("x")),
            .init(key: "ünïcode", value: .string("y")),
        ])
        let text = try w.write(v)
        XCTAssertEqual(try Parser().parse(text), v)
    }

    func testStrictAlwaysQuotesKeys() throws {
        let w = Writer(options: .init(strict: true, unquotedKeys: true))
        let v = Value.object([.init(key: "foo", value: .number("1"))])
        XCTAssertEqual(try w.write(v), "{\"foo\":1}")
    }

    // MARK: - Trailing commas

    func testTrailingComma() throws {
        let w = Writer(options: .init(trailingComma: true))
        XCTAssertEqual(try w.write(.array([.number("1"), .number("2")])), "[1,2,]")
        XCTAssertEqual(try w.write(.object([.init(key: "a", value: .number("1"))])), "{\"a\":1,}")
    }

    func testTrailingCommaIgnoredInStrict() throws {
        let w = Writer(options: .init(strict: true, trailingComma: true))
        XCTAssertEqual(try w.write(.array([.number("1")])), "[1]")
    }

    // MARK: - Sorted keys

    func testSortedKeys() throws {
        let w = Writer(options: .init(sortedKeys: true))
        let v = Value.object([
            .init(key: "z", value: .number("1")),
            .init(key: "a", value: .number("2")),
            .init(key: "m", value: .number("3")),
        ])
        XCTAssertEqual(try w.write(v), "{\"a\":2,\"m\":3,\"z\":1}")
    }

    // MARK: - Pretty

    func testPrettyArray() throws {
        let w = Writer(options: .init(indent: "  "))
        XCTAssertEqual(
            try w.write(.array([.number("1"), .number("2")])),
            "[\n  1,\n  2\n]"
        )
    }

    func testPrettyObjectNested() throws {
        let w = Writer(options: .init(indent: "  "))
        let v = Value.object([
            .init(key: "a", value: .array([Value.number("1"), Value.number("2")]))
        ])
        XCTAssertEqual(
            try w.write(v),
            "{\n  \"a\": [\n    1,\n    2\n  ]\n}"
        )
    }

    func testPrettyEmptyContainers() throws {
        let w = Writer(options: .init(indent: "  "))
        XCTAssertEqual(try w.write(.array([])), "[]")
        XCTAssertEqual(try w.write(.object([])), "{}")
    }

    // MARK: - JSON5 number forms round-trip in JSON5 styles

    func testJSON5NumberFormsRoundTrip() throws {
        for text in Self.json5OnlyNumbers {
            let v = Value.number(text)
            try roundTrip(v, options: .init())
            try roundTrip(v, options: .init(indent: "  "))
        }
    }

    // MARK: - Convenience methods

    func testConvenienceMethods() throws {
        let v = Value.object([.init(key: "a", value: .number("1"))])
        XCTAssertEqual(try v.strictJSON(), "{\"a\":1}")
        XCTAssertEqual(try v.compactJSON5(), "{\"a\":1}")
        XCTAssertEqual(try v.prettyJSON5(indent: "  "), "{\n  \"a\": 1\n}")
    }
}
