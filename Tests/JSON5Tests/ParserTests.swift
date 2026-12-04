import XCTest
import JSON5

/// M2: every grammar rule in the JSON5 spec has a passing and a failing
/// test. The conformance suite (json5-tests + JSONTestSuite) covers the
/// cases; these unit tests pin each individual grammar rule so a
/// regression in one rule is caught by name.
final class ParserTests: XCTestCase {
    private let parser = Parser()

    // MARK: - Whitespace

    func testWhitespace_pass() throws {
        // Space, tab, newline, carriage return, form feed, and the
        // Unicode space separators the spec lists (U+00A0, U+1680,
        // U+2000-U+200A, U+2028, U+2029, U+202F, U+205F, U+3000).
        let text = " \t\n\r\u{0C} \u{00A0}\u{1680}\u{2000}\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000} 42 "
        let v = try parser.parse(text)
        XCTAssertEqual(v.numberText, "42")
    }

    func testWhitespace_fail() throws {
        // A non-whitespace character where a value is expected.
        XCTAssertThrowsError(try parser.parse("42 42"))
        // A control character that is not whitespace.
        XCTAssertThrowsError(try parser.parse("\u{01}42"))
    }

    // MARK: - Comments

    func testSingleLineComment_pass() throws {
        let v = try parser.parse("42 // trailing comment")
        XCTAssertEqual(v.numberText, "42")
        let v2 = try parser.parse("// leading\n42")
        XCTAssertEqual(v2.numberText, "42")
        let v3 = try parser.parse("[1, 2, // between\n 3]")
        XCTAssertEqual(v3.arrayValue?.count, 3)
    }

    func testSingleLineComment_fail() throws {
        // A comment is not a value.
        XCTAssertThrowsError(try parser.parse("// only a comment"))
        // A lone / is not the start of a comment.
        XCTAssertThrowsError(try parser.parse("{ \"a\": \"b\" } /"))
    }

    func testBlockComment_pass() throws {
        let v = try parser.parse("42 /* trailing */")
        XCTAssertEqual(v.numberText, "42")
        let v2 = try parser.parse("/* leading */ 42")
        XCTAssertEqual(v2.numberText, "42")
        let v3 = try parser.parse("[1, /* between */ 2]")
        XCTAssertEqual(v3.arrayValue?.count, 2)
        // Nested-looking but not nested: /* /* */ is a complete comment.
        let v4 = try parser.parse("42 /* /* */")
        XCTAssertEqual(v4.numberText, "42")
    }

    func testBlockComment_fail() throws {
        // An unterminated block comment.
        XCTAssertThrowsError(try parser.parse("42 /* unterminated"))
        // A lone / is not the start of a block comment.
        XCTAssertThrowsError(try parser.parse("{ \"a\": \"b\" } / * * /"))
    }

    // MARK: - Strings

    func testDoubleQuotedString_pass() throws {
        let v = try parser.parse("\"hello\"")
        XCTAssertEqual(v.stringValue, "hello")
        let v2 = try parser.parse("\"\"")
        XCTAssertEqual(v2.stringValue, "")
        let v3 = try parser.parse("\"a\\nb\\tc\\\"d\"")
        XCTAssertEqual(v3.stringValue, "a\nb\tc\"d")
    }

    func testDoubleQuotedString_fail() throws {
        // Unterminated string.
        XCTAssertThrowsError(try parser.parse("\"unterminated"))
        // A lone double quote.
        XCTAssertThrowsError(try parser.parse("\""))
    }

    func testSingleQuotedString_pass() throws {
        let v = try parser.parse("'hello'")
        XCTAssertEqual(v.stringValue, "hello")
        let v2 = try parser.parse("'a\\'b'")
        XCTAssertEqual(v2.stringValue, "a'b")
        let v3 = try parser.parse("'a\\nb'")
        XCTAssertEqual(v3.stringValue, "a\nb")
    }

    func testSingleQuotedString_fail() throws {
        // Unterminated single-quoted string.
        XCTAssertThrowsError(try parser.parse("'unterminated"))
        // A lone single quote.
        XCTAssertThrowsError(try parser.parse("'"))
    }

    func testStringEscapes_pass() throws {
        // Every escape the spec defines.
        let v = try parser.parse("\"\\b\\f\\n\\r\\t\\u0000\"")
        XCTAssertEqual(v.stringValue, "\u{08}\u{0C}\n\r\t\u{0}")
        let v2 = try parser.parse("\"\\u0041\\u0042\"")
        XCTAssertEqual(v2.stringValue, "AB")
        // Line continuation: backslash + newline.
        let v3 = try parser.parse("\"line1\\\nline2\"")
        XCTAssertEqual(v3.stringValue, "line1line2")
        // Line continuation with CRLF.
        let v4 = try parser.parse("\"line1\\\r\nline2\"")
        XCTAssertEqual(v4.stringValue, "line1line2")
    }

    func testStringEscapes_fail() throws {
        // An invalid escape.
        XCTAssertThrowsError(try parser.parse("\"\\q\""))
        // An incomplete unicode escape.
        XCTAssertThrowsError(try parser.parse("\"\\u00\""))
        // A line continuation at the very end.
        XCTAssertThrowsError(try parser.parse("\"abc\\\""))
    }

    // MARK: - Unquoted keys

    func testUnquotedKey_pass() throws {
        let v = try parser.parse("{ a: 1, b: 2 }")
        XCTAssertEqual(v.keys, ["a", "b"])
        // Reserved words as keys.
        let v2 = try parser.parse("{ true: 1, false: 2, null: 3 }")
        XCTAssertEqual(v2.keys, ["true", "false", "null"])
        // Keys with digits and underscores.
        let v3 = try parser.parse("{ a1_b: 1 }")
        XCTAssertEqual(v3.keys, ["a1_b"])
    }

    func testUnquotedKey_fail() throws {
        // A key that starts with a digit.
        XCTAssertThrowsError(try parser.parse("{ 1a: 1 }"))
        // An empty key.
        XCTAssertThrowsError(try parser.parse("{ : 1 }"))
        // A key with a space.
        XCTAssertThrowsError(try parser.parse("{ a b: 1 }"))
    }

    func testUnquotedKeyUnicodeEscape_pass() throws {
        // A key with a unicode escape.
        let v = try parser.parse("{ a\\u0042: 1 }")
        XCTAssertEqual(v.keys, ["aB"])
    }

    func testUnquotedKeyUnicodeEscape_fail() throws {
        // An incomplete unicode escape in a key.
        XCTAssertThrowsError(try parser.parse("{ a\\u00: 1 }"))
    }

    // MARK: - Numbers

    func testInteger_pass() throws {
        XCTAssertEqual(try parser.parse("42").numberText, "42")
        XCTAssertEqual(try parser.parse("-42").numberText, "-42")
        XCTAssertEqual(try parser.parse("0").numberText, "0")
        XCTAssertEqual(try parser.parse("-0").numberText, "-0")
    }

    func testInteger_fail() throws {
        // A leading zero (not allowed in JSON5 integers).
        XCTAssertThrowsError(try parser.parse("01"))
        // Two signs.
        XCTAssertThrowsError(try parser.parse("--1"))
        // A sign with no digits.
        XCTAssertThrowsError(try parser.parse("-"))
    }

    func testFloat_pass() throws {
        XCTAssertEqual(try parser.parse("1.5").numberText, "1.5")
        XCTAssertEqual(try parser.parse("-1.5").numberText, "-1.5")
        // Leading decimal point.
        XCTAssertEqual(try parser.parse(".5").numberText, ".5")
        XCTAssertEqual(try parser.parse("-.5").numberText, "-.5")
        // Trailing decimal point.
        XCTAssertEqual(try parser.parse("1.").numberText, "1.")
        XCTAssertEqual(try parser.parse("-1.").numberText, "-1.")
        // Zero with decimal point.
        XCTAssertEqual(try parser.parse("0.5").numberText, "0.5")
        XCTAssertEqual(try parser.parse("0.").numberText, "0.")
    }

    func testFloat_fail() throws {
        // A decimal point with no digits at all.
        XCTAssertThrowsError(try parser.parse("."))
        // Two decimal points.
        XCTAssertThrowsError(try parser.parse("1.2.3"))
        // A decimal point followed by a non-digit.
        XCTAssertThrowsError(try parser.parse("1.a"))
    }

    func testExponent_pass() throws {
        XCTAssertEqual(try parser.parse("1e3").numberText, "1e3")
        XCTAssertEqual(try parser.parse("1E3").numberText, "1E3")
        XCTAssertEqual(try parser.parse("1e+3").numberText, "1e+3")
        XCTAssertEqual(try parser.parse("1e-3").numberText, "1e-3")
        XCTAssertEqual(try parser.parse("1.5e3").numberText, "1.5e3")
        XCTAssertEqual(try parser.parse(".5e3").numberText, ".5e3")
        XCTAssertEqual(try parser.parse("1.e3").numberText, "1.e3")
        // Exponent with no digits is invalid, but 1e0 is valid.
        XCTAssertEqual(try parser.parse("1e0").numberText, "1e0")
    }

    func testExponent_fail() throws {
        // An exponent with no digits.
        XCTAssertThrowsError(try parser.parse("1e"))
        // An exponent with a sign but no digits.
        XCTAssertThrowsError(try parser.parse("1e+"))
        // An exponent with no mantissa.
        XCTAssertThrowsError(try parser.parse("e3"))
    }

    func testHex_pass() throws {
        XCTAssertEqual(try parser.parse("0x1").numberText, "0x1")
        XCTAssertEqual(try parser.parse("0x42").numberText, "0x42")
        XCTAssertEqual(try parser.parse("0xFF").numberText, "0xFF")
        XCTAssertEqual(try parser.parse("-0x1").numberText, "-0x1")
        // Hex with an exponent.
        XCTAssertEqual(try parser.parse("0x1e3").numberText, "0x1e3")
    }

    func testHex_fail() throws {
        // A hex number with no digits.
        XCTAssertThrowsError(try parser.parse("0x"))
        // A hex number with an invalid digit.
        XCTAssertThrowsError(try parser.parse("0xG"))
        // A leading zero that is not hex.
        XCTAssertThrowsError(try parser.parse("01"))
    }

    func testPlusSign_pass() throws {
        // An explicit plus sign (valid in JSON5, unlike strict JSON).
        XCTAssertEqual(try parser.parse("+1").numberText, "+1")
        XCTAssertEqual(try parser.parse("+1.5").numberText, "+1.5")
        XCTAssertEqual(try parser.parse("+.5").numberText, "+.5")
        XCTAssertEqual(try parser.parse("+1e3").numberText, "+1e3")
        XCTAssertEqual(try parser.parse("+0x1").numberText, "+0x1")
    }

    func testPlusSign_fail() throws {
        // A plus sign with no digits.
        XCTAssertThrowsError(try parser.parse("+"))
        // A plus sign followed by a non-digit.
        XCTAssertThrowsError(try parser.parse("+a"))
    }

    func testSpecialNumbers_pass() throws {
        XCTAssertEqual(try parser.parse("Infinity").numberText, "Infinity")
        XCTAssertEqual(try parser.parse("-Infinity").numberText, "-Infinity")
        XCTAssertEqual(try parser.parse("NaN").numberText, "NaN")
    }

    func testSpecialNumbers_fail() throws {
        // "infinity" (lowercase) is not a special number.
        XCTAssertThrowsError(try parser.parse("infinity"))
        // "nan" (lowercase) is not a special number.
        XCTAssertThrowsError(try parser.parse("nan"))
    }

    // MARK: - Arrays

    func testArray_pass() throws {
        XCTAssertEqual(try parser.parse("[]").arrayValue?.count, 0)
        XCTAssertEqual(try parser.parse("[1]").arrayValue?.count, 1)
        XCTAssertEqual(try parser.parse("[1, 2, 3]").arrayValue?.count, 3)
        // Trailing comma.
        XCTAssertEqual(try parser.parse("[1, 2, 3,]").arrayValue?.count, 3)
        // Nested arrays.
        let v = try parser.parse("[[1, 2], [3, 4]]")
        XCTAssertEqual(v.arrayValue?.count, 2)
        // Comments inside arrays.
        XCTAssertEqual(try parser.parse("[1, /* c */ 2]").arrayValue?.count, 2)
    }

    func testArray_fail() throws {
        // An empty array element (just a comma).
        XCTAssertThrowsError(try parser.parse("[,]"))
        // An array with only a trailing comma and nothing else.
        XCTAssertThrowsError(try parser.parse("[,]"))
        // An unterminated array.
        XCTAssertThrowsError(try parser.parse("[1, 2"))
        // A lone bracket.
        XCTAssertThrowsError(try parser.parse("["))
    }

    // MARK: - Objects

    func testObject_pass() throws {
        XCTAssertEqual(try parser.parse("{}").keys, [])
        XCTAssertEqual(try parser.parse("{ a: 1 }").keys, ["a"])
        XCTAssertEqual(try parser.parse("{ a: 1, b: 2 }").keys, ["a", "b"])
        // Trailing comma.
        XCTAssertEqual(try parser.parse("{ a: 1, b: 2, }").keys, ["a", "b"])
        // Nested objects.
        let v = try parser.parse("{ a: { b: 1 } }")
        XCTAssertEqual(v.objectValue?.first?.value.keys, ["b"])
        // Comments inside objects.
        XCTAssertEqual(try parser.parse("{ a: 1, /* c */ b: 2 }").keys, ["a", "b"])
        // Single-quoted keys.
        XCTAssertEqual(try parser.parse("{ 'a': 1 }").keys, ["a"])
    }

    func testObject_fail() throws {
        // An empty key.
        XCTAssertThrowsError(try parser.parse("{ : 1 }"))
        // An unterminated object.
        XCTAssertThrowsError(try parser.parse("{ a: 1"))
        // A lone brace.
        XCTAssertThrowsError(try parser.parse("{"))
        // A key with no value.
        XCTAssertThrowsError(try parser.parse("{ a }"))
    }

    // MARK: - Literals

    func testLiterals_pass() throws {
        XCTAssertEqual(try parser.parse("null").isNumber, false)
        XCTAssertEqual(try parser.parse("true").boolValue, true)
        XCTAssertEqual(try parser.parse("false").boolValue, false)
    }

    func testLiterals_fail() throws {
        // Capitalized literals are not valid.
        XCTAssertThrowsError(try parser.parse("Null"))
        XCTAssertThrowsError(try parser.parse("True"))
        XCTAssertThrowsError(try parser.parse("False"))
    }

    // MARK: - Trailing commas

    func testTrailingComma_pass() throws {
        XCTAssertEqual(try parser.parse("[1, 2, 3,]").arrayValue?.count, 3)
        XCTAssertEqual(try parser.parse("{ a: 1, b: 2, }").keys, ["a", "b"])
    }

    func testTrailingComma_fail() throws {
        // A trailing comma in a strict-JSON context is not tested here
        // (the conformance suite covers it); this pins the JSON5 rule.
        // An empty object with a trailing comma is invalid.
        XCTAssertThrowsError(try parser.parse("{,}"))
        // An empty array with a trailing comma is invalid.
        XCTAssertThrowsError(try parser.parse("[,]"))
    }

    // MARK: - Error positions

    func testErrorPositions() throws {
        // A failing parse reports line and column.
        do {
            _ = try parser.parse("{ a: 1, b: }")
            XCTFail("expected an error")
        } catch let error as JSON5Error {
            XCTAssertEqual(error.line, 1)
            XCTAssertGreaterThan(error.column, 0)
            XCTAssertGreaterThanOrEqual(error.offset, 0)
        }
        // A multi-line error reports the correct line.
        do {
            _ = try parser.parse("{\n  a: 1,\n  b: }\n")
            XCTFail("expected an error")
        } catch let error as JSON5Error {
            XCTAssertEqual(error.line, 3)
        }
    }
}
