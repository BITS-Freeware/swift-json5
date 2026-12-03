import Foundation
import XCTest
import JSON5

/// M1: every kind of `Value` and every number accessor, including overflow
/// and `-0`.
final class ValueTests: XCTestCase {
    // MARK: Kinds

    func testNull() {
        let v = Value.null
        XCTAssertNil(v.boolValue)
        XCTAssertNil(v.stringValue)
        XCTAssertNil(v.arrayValue)
        XCTAssertNil(v.objectValue)
        XCTAssertNil(v.numberText)
        XCTAssertNil(v.keys)
        XCTAssertNil(v.duplicates)
        XCTAssertFalse(v.isNumber)
    }

    func testBool() {
        XCTAssertTrue(Value.bool(true).boolValue!)
        XCTAssertFalse(Value.bool(false).boolValue!)
        XCTAssertNil(Value.bool(true).stringValue)
        XCTAssertNil(Value.bool(true).intValue)
    }

    func testString() {
        let v = Value.string("héllo \u{1F600}")
        XCTAssertEqual(v.stringValue, "héllo \u{1F600}")
        XCTAssertNil(v.boolValue)
        XCTAssertNil(v.numberText)
    }

    func testArray() {
        let v = Value.array([
            .null, .bool(true), .number("1"), .string("a"),
            .array([]), .object([]),
        ])
        XCTAssertEqual(v.arrayValue?.count, 6)
        XCTAssertEqual(v.arrayValue?[2].numberText, "1")
        XCTAssertNil(v.objectValue)
    }

    func testObjectKeepsKeyOrder() {
        let v = Value.object([
            .init(key: "z", value: .number("1")),
            .init(key: "a", value: .number("2")),
            .init(key: "m", value: .number("3")),
        ])
        XCTAssertEqual(v.keys, ["z", "a", "m"])
        XCTAssertEqual(v.objectValue?.map(\.key), ["z", "a", "m"])
        XCTAssertEqual(v.objectValue?[1].value.numberText, "2")
    }

    func testObjectReportsDuplicateKeys() {
        let v = Value.object([
            .init(key: "a", value: .number("1")),
            .init(key: "b", value: .number("2")),
            .init(key: "a", value: .number("3")),
            .init(key: "c", value: .number("4")),
            .init(key: "a", value: .number("5")),
            .init(key: "b", value: .number("6")),
        ])
        // Duplicates are kept in the entries...
        XCTAssertEqual(v.objectValue?.count, 6)
        // ...and reported in the order they first repeat.
        XCTAssertEqual(v.duplicates, ["a", "b"])
    }

    func testObjectWithoutDuplicates() {
        let v = Value.object([
            .init(key: "a", value: .null),
            .init(key: "b", value: .null),
        ])
        XCTAssertEqual(v.duplicates, [])
        XCTAssertEqual(Value.array([]).duplicates, nil)
    }

    func testEquatable() {
        XCTAssertEqual(Value.null, Value.null)
        XCTAssertEqual(Value.bool(true), Value.bool(true))
        XCTAssertEqual(Value.number("1"), Value.number("1"))
        XCTAssertEqual(Value.string("s"), Value.string("s"))
        XCTAssertEqual(
            Value.object([.init(key: "k", value: .number("1"))]),
            Value.object([.init(key: "k", value: .number("1"))]))
        XCTAssertNotEqual(Value.number("1"), Value.number("1.0"))
        XCTAssertNotEqual(Value.bool(true), Value.number("1"))
    }

    // MARK: Number accessors

    /// A number value from its source text.
    private func num(_ text: String) -> Value { .number(text) }

    func testNumberText() {
        XCTAssertEqual(num("1.5").numberText, "1.5")
        XCTAssertEqual(num("Infinity").numberText, "Infinity")
        XCTAssertEqual(num("NaN").numberText, "NaN")
        XCTAssertNil(Value.string("1.5").numberText)
        XCTAssertNil(Value.null.numberText)
    }

    func testDecimalValue() {
        XCTAssertEqual(num("1.5").decimalValue, Decimal(string: "1.5"))
        XCTAssertEqual(num("-1.5").decimalValue, -Decimal(string: "1.5")!)
        XCTAssertEqual(num("0.1").decimalValue, Decimal(string: "0.1"))
        XCTAssertEqual(num("1e2").decimalValue, Decimal(100))
        XCTAssertEqual(num("1.5e-1").decimalValue, Decimal(string: "0.15"))
        XCTAssertEqual(num("0x10").decimalValue, Decimal(16))
        XCTAssertEqual(num("0o17").decimalValue, Decimal(15))
        XCTAssertEqual(num("0b101").decimalValue, Decimal(5))
        XCTAssertEqual(num("+42").decimalValue, Decimal(42))
        // Exact where `Double` would not be.
        XCTAssertEqual(
            num("0.1").decimalValue! + num("0.2").decimalValue!,
            Decimal(string: "0.3"))
        // No exact `Decimal` for these.
        XCTAssertNil(num("Infinity").decimalValue)
        XCTAssertNil(num("-Infinity").decimalValue)
        XCTAssertNil(num("NaN").decimalValue)
        XCTAssertNil(Value.string("1.5").decimalValue)
    }

    func testIntValue() {
        XCTAssertEqual(num("42").intValue, 42)
        XCTAssertEqual(num("-42").intValue, -42)
        XCTAssertEqual(num("+42").intValue, 42)
        XCTAssertEqual(num("0x2A").intValue, 42)
        XCTAssertEqual(num("0o52").intValue, 42)
        XCTAssertEqual(num("0b101010").intValue, 42)
        XCTAssertEqual(num("1e2").intValue, 100)
        XCTAssertEqual(num("100.0").intValue, 100)
        XCTAssertEqual(num("10e-1").intValue, 1)
        // Not an integer.
        XCTAssertNil(num("1.5").intValue)
        XCTAssertNil(num("1e-1").intValue)
        XCTAssertNil(num("1.0e-1").intValue)
        XCTAssertNil(num("10e-2").intValue)
        // Overflow.
        XCTAssertNil(num("9223372036854775808").intValue)
        XCTAssertNil(num("-9223372036854775809").intValue)
        // Special values and non-numbers.
        XCTAssertNil(num("Infinity").intValue)
        XCTAssertNil(num("NaN").intValue)
        XCTAssertNil(Value.string("42").intValue)
    }

    func testInt64ValueBoundaries() {
        XCTAssertEqual(num("9223372036854775807").int64Value, Int64.max)
        XCTAssertEqual(num("-9223372036854775808").int64Value, Int64.min)
        XCTAssertNil(num("9223372036854775808").int64Value)
        XCTAssertNil(num("-9223372036854775809").int64Value)
        // 0xFFFFFFFFFFFFFFFF = 18446744073709551615 = UInt64.max; does not fit in Int64.
        XCTAssertNil(num("0xFFFFFFFFFFFFFFFF").int64Value)
    }

    func testUInt64ValueBoundaries() {
        XCTAssertEqual(num("18446744073709551615").uint64Value, UInt64.max)
        XCTAssertEqual(num("0xFFFFFFFFFFFFFFFF").uint64Value, UInt64.max)
        XCTAssertEqual(num("0").uint64Value, 0)
        XCTAssertEqual(num("-0").uint64Value, 0)
        XCTAssertEqual(num("-0.0").uint64Value, 0)
        // Negative.
        XCTAssertNil(num("-1").uint64Value)
        // Overflow.
        XCTAssertNil(num("18446744073709551616").uint64Value)
        // Not an integer.
        XCTAssertNil(num("1.5").uint64Value)
        // Special values.
        XCTAssertNil(num("Infinity").uint64Value)
        XCTAssertNil(num("NaN").uint64Value)
    }

    func testDoubleValue() {
        XCTAssertEqual(num("1.5").doubleValue, 1.5)
        XCTAssertEqual(num("-1.5").doubleValue, -1.5)
        XCTAssertEqual(num("1e308").doubleValue, 1e308)
        XCTAssertEqual(num("Infinity").doubleValue, Double.infinity)
        XCTAssertEqual(num("-Infinity").doubleValue, -Double.infinity)
        XCTAssertTrue(num("NaN").doubleValue!.isNaN)
        XCTAssertNil(Value.string("1.5").doubleValue)
        // Exactness through `Decimal`: `Double("0.1") + Double("0.2")` is
        // not `0.3`, but the `Decimal` path is.
        let sum = num("0.1").decimalValue! + num("0.2").decimalValue!
        XCTAssertEqual(NSDecimalNumber(decimal: sum).doubleValue, 0.3)
    }

    func testNegativeZero() {
        XCTAssertEqual(num("-0").doubleValue, -0.0)
        XCTAssertEqual(num("-0").doubleValue!.sign, FloatingPointSign.minus)
        XCTAssertEqual(num("-0.0").doubleValue, -0.0)
        XCTAssertEqual(num("-0e0").doubleValue, -0.0)
        // Plain zero keeps the positive sign.
        XCTAssertEqual(num("0").doubleValue, 0.0)
        XCTAssertEqual(num("0").doubleValue!.sign, FloatingPointSign.plus)
        // `-0` is still an integer zero for the integer accessors.
        XCTAssertEqual(num("-0").intValue, 0)
        XCTAssertEqual(num("-0").int64Value, 0)
        XCTAssertEqual(num("-0").uint64Value, 0)
        XCTAssertEqual(num("-0").decimalValue, Decimal(0))
    }

    func testInvalidNumberText() {
        // `interpret` returns `nil` for text that is not a valid JSON5
        // number; the accessors then report `nil`.
        XCTAssertNil(num("").intValue)
        XCTAssertNil(num("-").intValue)
        XCTAssertNil(num("0x").intValue)
        XCTAssertNil(num("0xG").intValue)
        XCTAssertNil(num("1.2.3").intValue)
        XCTAssertNil(num("e5").intValue)
        XCTAssertNil(num("1e").intValue)
        XCTAssertNil(num("٣").intValue)
        XCTAssertNil(num("Infinity").intValue)
        XCTAssertNil(num("infinity").intValue)
    }
}
