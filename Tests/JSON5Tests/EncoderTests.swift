import Foundation
import XCTest
@testable import JSON5

final class EncoderTests: XCTestCase {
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

    func makeOuter() -> Outer {
        Outer(
            title: "t",
            active: true,
            ratio: 0.5,
            tags: ["a", "b"],
            inner: Inner(name: "n", count: 2),
            missing: nil,
            present: "p",
            map: ["k": 1],
            when: Date(timeIntervalSince1970: 1_700_000_000),
            blob: Data([1, 2, 3]),
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        )
    }

    // MARK: - Scalars

    func testScalars() throws {
        XCTAssertEqual(try JSON5Encoder().encodeString(true), "true")
        XCTAssertEqual(try JSON5Encoder().encodeString("s"), "\"s\"")
        XCTAssertEqual(try JSON5Encoder().encodeString(42), "42")
        XCTAssertEqual(try JSON5Encoder().encodeString(-0.5), "-0.5")
        XCTAssertEqual(try JSON5Encoder().encodeString(0.5), "0.5")
        XCTAssertEqual(try JSON5Encoder().encodeString(Float(3)), "3.0")
        XCTAssertEqual(try JSON5Encoder().encodeString(nil as String?), "null")
    }

    func testNonFiniteFloatThrowsByDefault() {
        XCTAssertThrowsError(try JSON5Encoder().encodeString(Double.infinity))
        XCTAssertThrowsError(try JSON5Encoder().encodeString(Double.nan))
    }

    func testNonFiniteFloatConvertToString() throws {
        let e = JSON5Encoder()
        e.nonConformingFloatEncodingStrategy = .convertToString(allowInvalidStrings: true)
        XCTAssertEqual(try e.encodeString(Double.infinity), "\"Infinity\"")
        XCTAssertEqual(try e.encodeString(-Double.infinity), "\"-Infinity\"")
        XCTAssertEqual(try e.encodeString(Double.nan), "\"NaN\"")
    }

    func testNonFiniteFloatConvertToStringRejectsInvalid() {
        let e = JSON5Encoder()
        e.nonConformingFloatEncodingStrategy = .convertToString(allowInvalidStrings: false)
        XCTAssertThrowsError(try e.encodeString(Double.infinity))
    }

    // MARK: - Special types

    func testDateStrategies() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        // Foundation's .deferredToDate uses Date's default Encodable conformance,
        // which is seconds since the *reference* date (2001-01-01), not 1970.
        XCTAssertEqual(try JSON5Encoder().encodeString(date), "721692800.0")

        let seconds = JSON5Encoder()
        seconds.dateEncodingStrategy = .secondsSince1970
        XCTAssertEqual(try seconds.encodeString(date), "1700000000.0")

        let millis = JSON5Encoder()
        millis.dateEncodingStrategy = .millisecondsSince1970
        XCTAssertEqual(try millis.encodeString(date), "1700000000000")

        let iso = JSON5Encoder()
        iso.dateEncodingStrategy = .iso8601
        XCTAssertEqual(try iso.encodeString(date), "\"2023-11-14T22:13:20Z\"")

        let custom = JSON5Encoder()
        custom.dateEncodingStrategy = .custom { $0.timeIntervalSince1970 }
        XCTAssertEqual(try custom.encodeString(date), "1700000000.0")
    }

    func testDataStrategies() throws {
        let data = Data([1, 2, 3])
        XCTAssertEqual(try JSON5Encoder().encodeString(data), "\"AQID\"")

        let custom = JSON5Encoder()
        custom.dataEncodingStrategy = .custom { Array($0.map(Int.init)) }
        XCTAssertEqual(try custom.encodeString(data), "[1,2,3]")
    }

    func testUUID() throws {
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        XCTAssertEqual(try JSON5Encoder().encodeString(id), "\"00000000-0000-0000-0000-000000000001\"")
    }

    // MARK: - Key strategies

    struct Snake: Codable, Equatable {
        var someKey: Int
        var anotherKey: Int
    }

    func testConvertToSnakeCase() throws {
        let e = JSON5Encoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        XCTAssertEqual(try e.encodeString(Snake(someKey: 1, anotherKey: 2)), "{\"some_key\":1,\"another_key\":2}")
    }

    func testConvertFromSnakeCase() throws {
        let e = JSON5Encoder()
        e.keyEncodingStrategy = .convertFromSnakeCase
        XCTAssertEqual(try e.encodeString(["some_key": 1]), "{\"someKey\":1}")
    }

    func testCustomKeyStrategy() throws {
        let e = JSON5Encoder()
        e.keyEncodingStrategy = .custom { "K" + $0 }
        XCTAssertEqual(try e.encodeString(["a": 1]), "{\"Ka\":1}")
    }

    // MARK: - Writer options

    func testStrictJSONOutput() throws {
        let e = JSON5Encoder()
        e.writerOptions = Writer.Options(strict: true)
        let out: String = try e.encodeString(Outer(title: "t", active: true, ratio: 0.5, tags: [], inner: Inner(name: "n", count: 2), missing: nil, present: nil, map: [:], when: Date(timeIntervalSince1970: 0), blob: Data(), id: UUID()))
        // Strict output must be accepted by Foundation's JSON parser.
        _ = try JSONSerialization.jsonObject(with: Data(out.utf8))
        XCTAssertTrue(out.contains("\"title\""))
    }

    func testPrettyAndSingleQuotes() throws {
        let e = JSON5Encoder()
        e.writerOptions = Writer.Options(indent: "  ", quote: .single)
        let out: String = try e.encodeString(["a": 1])
        XCTAssertEqual(out, "{\n  'a': 1\n}")
    }

}
