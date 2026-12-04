import Foundation
import XCTest
@testable import JSON5

final class DecoderTests: XCTestCase {
    // MARK: - Models

    struct Inner: Codable, Equatable {
        var name: String
        var count: Int
    }

    struct Outer: Codable, Equatable {
        var title: String
        var active: Bool
        var ratio: Double
        var tags: [String]
        var inner: Inner
        var missing: String?
        var present: String?
        var map: [String: Int]
        var when: Date
        var blob: Data
        var id: UUID
    }

    enum Mode: String, Codable, Equatable {
        case fast, slow
    }

    struct WithEnum: Codable, Equatable {
        var mode: Mode
        var maybeMode: Mode?
    }

    struct Snake: Codable, Equatable {
        var someKey: Int
    }

    struct Ints: Codable, Equatable {
        var i8: Int8
        var i16: Int16
        var i32: Int32
        var i64: Int64
        var u8: UInt8
        var u16: UInt16
        var u32: UInt32
        var u64: UInt64
    }

    // MARK: - Scalars

    func testBool() throws {
        XCTAssertEqual(try JSON5Decoder().decode(Bool.self, from: "true"), true)
        XCTAssertEqual(try JSON5Decoder().decode(Bool.self, from: "false"), false)
    }

    func testString() throws {
        XCTAssertEqual(try JSON5Decoder().decode(String.self, from: "\"s\""), "s")
        XCTAssertEqual(try JSON5Decoder().decode(String.self, from: "'s'"), "s")
        XCTAssertEqual(try JSON5Decoder().decode(String.self, from: "\"a\\nb\""), "a\nb")
    }

    func testInt() throws {
        XCTAssertEqual(try JSON5Decoder().decode(Int.self, from: "42"), 42)
        XCTAssertEqual(try JSON5Decoder().decode(Int.self, from: "-7"), -7)
        XCTAssertEqual(try JSON5Decoder().decode(Int.self, from: "+7"), 7)
        XCTAssertEqual(try JSON5Decoder().decode(Int.self, from: "0"), 0)
    }

    func testDouble() throws {
        XCTAssertEqual(try JSON5Decoder().decode(Double.self, from: "0.5"), 0.5)
        XCTAssertEqual(try JSON5Decoder().decode(Double.self, from: "-1.5e3"), -1500)
        XCTAssertEqual(try JSON5Decoder().decode(Double.self, from: ".5"), 0.5)
        XCTAssertEqual(try JSON5Decoder().decode(Double.self, from: "5."), 5.0)
    }

    func testFloat() throws {
        XCTAssertEqual(try JSON5Decoder().decode(Float.self, from: "3.0"), Float(3))
        XCTAssertEqual(try JSON5Decoder().decode(Float.self, from: "0.25"), Float(0.25))
    }

    // The default strategy is `.throw` (matching Foundation's JSONDecoder),
    // so a native JSON5 non-finite literal is rejected unless a strategy
    // that accepts it is configured.
    func testNonFiniteDefaultThrows() {
        XCTAssertThrowsError(try JSON5Decoder().decode(Double.self, from: "Infinity"))
        XCTAssertThrowsError(try JSON5Decoder().decode(Double.self, from: "NaN"))
    }

    func testNonFiniteConvertString() throws {
        let d = JSON5Decoder()
        d.nonConformingFloatDecodingStrategy = .convertString(
            positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")
        XCTAssertEqual(try d.decode(Double.self, from: "\"inf\""), .infinity)
        XCTAssertEqual(try d.decode(Double.self, from: "\"-inf\""), -.infinity)
        let nan = try d.decode(Double.self, from: "\"nan\"")
        XCTAssertTrue(nan.isNaN)
    }

    // `.convertString` also accepts the native JSON5 non-finite literals
    // (as written by the Writer), not only the string forms.
    func testNonFiniteNativeLiterals() throws {
        let d = JSON5Decoder()
        d.nonConformingFloatDecodingStrategy = .convertString(
            positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")
        XCTAssertEqual(try d.decode(Double.self, from: "Infinity"), .infinity)
        XCTAssertEqual(try d.decode(Double.self, from: "-Infinity"), -.infinity)
        let nan = try d.decode(Double.self, from: "NaN")
        XCTAssertTrue(nan.isNaN)
    }

    // MARK: - Fixed-width integers

    func testFixedWidthInts() throws {
        let json = """
        { i8: -128, i16: -32768, i32: -2147483648, i64: -9223372036854775808,
          u8: 255, u16: 65535, u32: 4294967295, u64: 18446744073709551615 }
        """
        let v = try JSON5Decoder().decode(Ints.self, from: json)
        XCTAssertEqual(v.i8, Int8.min)
        XCTAssertEqual(v.i16, Int16.min)
        XCTAssertEqual(v.i32, Int32.min)
        XCTAssertEqual(v.i64, Int64.min)
        XCTAssertEqual(v.u8, UInt8.max)
        XCTAssertEqual(v.u16, UInt16.max)
        XCTAssertEqual(v.u32, UInt32.max)
        XCTAssertEqual(v.u64, UInt64.max)
    }

    func testFixedWidthOutOfRange() {
        let d = JSON5Decoder()
        XCTAssertThrowsError(try d.decode(Int8.self, from: "129"))
        XCTAssertThrowsError(try d.decode(UInt8.self, from: "256"))
        XCTAssertThrowsError(try d.decode(Int8.self, from: "-129"))
        XCTAssertThrowsError(try d.decode(UInt64.self, from: "-1"))
    }

    // MARK: - Containers

    func testArray() throws {
        XCTAssertEqual(try JSON5Decoder().decode([Int].self, from: "[1, 2, 3]"), [1, 2, 3])
        XCTAssertEqual(try JSON5Decoder().decode([String].self, from: "[\"a\", 'b']"), ["a", "b"])
        XCTAssertEqual(try JSON5Decoder().decode([Int].self, from: "[]"), [])
    }

    func testObject() throws {
        let v = try JSON5Decoder().decode([String: Int].self, from: "{ a: 1, b: 2 }")
        XCTAssertEqual(v, ["a": 1, "b": 2])
    }

    func testNested() throws {
        let json = """
        { title: "t", active: true, ratio: 0.5, tags: ["a", "b"],
          inner: { name: "n", count: 2 }, present: "p",
          map: { k: 1 }, when: 6999999999,
          blob: "AQID", id: "00000000-0000-0000-0000-000000000001" }
        """
        let v = try JSON5Decoder().decode(Outer.self, from: json)
        XCTAssertEqual(v.title, "t")
        XCTAssertEqual(v.active, true)
        XCTAssertEqual(v.ratio, 0.5)
        XCTAssertEqual(v.tags, ["a", "b"])
        XCTAssertEqual(v.inner, Inner(name: "n", count: 2))
        XCTAssertNil(v.missing)
        XCTAssertEqual(v.present, "p")
        XCTAssertEqual(v.map, ["k": 1])
        XCTAssertEqual(v.when, Date(timeIntervalSinceReferenceDate: 6_999_999_999))
        XCTAssertEqual(v.blob, Data([1, 2, 3]))
        XCTAssertEqual(v.id, UUID(uuidString: "00000000-0000-0000-0000-000000000001")!)
    }

    func testEnum() throws {
        let v = try JSON5Decoder().decode(WithEnum.self, from: "{ mode: \"fast\" }")
        XCTAssertEqual(v.mode, .fast)
        XCTAssertNil(v.maybeMode)
    }

    func testOptional() throws {
        let v = try JSON5Decoder().decode(WithEnum.self, from: "{ mode: \"slow\", maybeMode: \"fast\" }")
        XCTAssertEqual(v.mode, .slow)
        XCTAssertEqual(v.maybeMode, .fast)
    }

    // MARK: - Strategies

    func testDateSecondsSince1970() throws {
        let d = JSON5Decoder()
        d.dateDecodingStrategy = .secondsSince1970
        let v = try d.decode(Date.self, from: "1700000000")
        XCTAssertEqual(v, Date(timeIntervalSince1970: 1_700_000_000))
    }

    func testDateMillisecondsSince1970() throws {
        let d = JSON5Decoder()
        d.dateDecodingStrategy = .millisecondsSince1970
        let v = try d.decode(Date.self, from: "1700000000000")
        XCTAssertEqual(v, Date(timeIntervalSince1970: 1_700_000_000))
    }

    func testDateISO8601() throws {
        let d = JSON5Decoder()
        d.dateDecodingStrategy = .iso8601
        let v = try d.decode(Date.self, from: "\"2023-11-14T22:13:20Z\"")
        XCTAssertEqual(v, Date(timeIntervalSince1970: 1_700_000_000))
    }

    func testDataBase64() throws {
        let v = try JSON5Decoder().decode(Data.self, from: "\"AQID\"")
        XCTAssertEqual(v, Data([1, 2, 3]))
    }

    func testKeyConvertFromSnakeCase() throws {
        let d = JSON5Decoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        let v = try d.decode(Snake.self, from: "{ some_key: 1 }")
        XCTAssertEqual(v.someKey, 1)
    }

    struct SnakeProp: Codable, Equatable {
        var some_key: Int
    }

    func testKeyConvertToSnakeCase() throws {
        let d = JSON5Decoder()
        d.keyDecodingStrategy = .convertToSnakeCase
        let v = try d.decode(SnakeProp.self, from: "{ someKey: 1 }")
        XCTAssertEqual(v.some_key, 1)
    }

    struct Lower: Codable, Equatable {
        var somekey: Int
    }

    func testKeyCustom() throws {
        let d = JSON5Decoder()
        d.keyDecodingStrategy = .custom { $0.lowercased() }
        let v = try d.decode(Lower.self, from: "{ SOMEKEY: 1 }")
        XCTAssertEqual(v.somekey, 1)
    }

    // MARK: - Errors

    func testTypeMismatch() {
        XCTAssertThrowsError(try JSON5Decoder().decode(Int.self, from: "\"x\""))
        XCTAssertThrowsError(try JSON5Decoder().decode(String.self, from: "42"))
        XCTAssertThrowsError(try JSON5Decoder().decode([Int].self, from: "{}"))
    }

    func testMissingKey() {
        struct Need: Codable { var a: Int }
        XCTAssertThrowsError(try JSON5Decoder().decode(Need.self, from: "{}"))
    }

    func testInvalidInput() {
        XCTAssertThrowsError(try JSON5Decoder().decode(Int.self, from: "not a number"))
        XCTAssertThrowsError(try JSON5Decoder().decode(Int.self, from: ""))
    }

    // MARK: - Round-trip

    func testRoundTrip() throws {
        let value = WithEnum(mode: .fast, maybeMode: .slow)
        let data = try JSON5Encoder().encode(value)
        let back = try JSON5Decoder().decode(WithEnum.self, from: data)
        XCTAssertEqual(back, value)
    }

    func testNestedRoundTripEveryStyle() throws {
        let model = Outer(
            title: "hello",
            active: true,
            ratio: 0.25,
            tags: ["a", "b"],
            inner: Inner(name: "n", count: 3),
            missing: nil,
            present: "here",
            map: ["x": 1, "y": 2],
            when: Date(timeIntervalSince1970: 1_700_000_000),
            blob: Data([1, 2, 3]),
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        )
        let styles: [Writer.Options] = [
            Writer.Options(strict: true),
            Writer.Options(indent: nil),
            Writer.Options(indent: "  "),
        ]
        for options in styles {
            var encoder = JSON5Encoder()
            encoder.writerOptions = options
            let text = try encoder.encodeString(model)
            let back = try JSON5Decoder().decode(Outer.self, from: text)
            XCTAssertEqual(back, model, "round-trip failed for \(options)")
        }
    }
}
