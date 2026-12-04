import XCTest
import JSON5

/// M6: trivia-preserving document edits.
///
/// Each test loads a committed sample configuration (with comments), makes
/// one edit by path, writes the document back, and asserts the output is
/// exactly the input with only the edited region changed — every comment,
/// blank line, key quoting and trailing comma elsewhere is preserved.
final class DocumentTests: XCTestCase {
    // MARK: - Helpers

    /// Look up an object entry by key.
    private func entry(_ value: Value?, _ key: String) -> Value? {
        value?.objectValue?.first { $0.key == key }?.value
    }

    private func fixture(_ name: String) throws -> String {
        guard let url = Bundle.module.resourceURL else {
            throw ConformanceError.missingDirectory("Fixtures")
        }
        let file = url.appendingPathComponent("Fixtures").appendingPathComponent(name)
        return try String(contentsOf: file, encoding: .utf8)
    }

    // MARK: - Replace

    func testReplaceScalarPreservesEverythingElse() throws {
        let input = try fixture("app.json5")
        var doc = try JSON5.Document(input)
        try doc.replace(Path([.key("server")]).appendingKey("port"), with: .number("9090"))
        let output = doc.write()

        // Only `8080` becomes `9090`; every other byte is identical.
        let expected = input.replacingOccurrences(of: "port: 8080,", with: "port: 9090,")
        XCTAssertEqual(output, expected)
        // Sanity: the edit actually changed the value.
        XCTAssertNotEqual(output, input)
        // The result is still valid JSON5 and the value is what we set.
        let reparsed = try Parser().parse(output)
        XCTAssertEqual(entry(entry(reparsed, "server"), "port")?.numberText, "9090")
    }

    func testReplaceStringPreservesComments() throws {
        let input = try fixture("app.json5")
        var doc = try JSON5.Document(input)
        try doc.replace(.key("name"), with: .string("renamed-app"))
        let output = doc.write()

        let expected = input.replacingOccurrences(of: "name: \"my-app\",", with: "name: \"renamed-app\",")
        XCTAssertEqual(output, expected)
    }

    // MARK: - Remove

    func testRemoveLastEntryWithTrailingComma() throws {
        let input = try fixture("app.json5")
        var doc = try JSON5.Document(input)
        try doc.remove(Path([.key("limits")]).appendingKey("timeout"))
        let output = doc.write()

        // `timeout: 30,` (the last entry, with its trailing comma) is gone;
        // the `maxConnections` line and its trailing comma are untouched.
        let expected = input.replacingOccurrences(of: "    timeout: 30,\n", with: "")
        XCTAssertEqual(output, expected)
        // Still valid, and the sibling entry survives.
        let reparsed = try Parser().parse(output)
        XCTAssertEqual(entry(entry(reparsed, "limits"), "maxConnections")?.numberText, "100")
        XCTAssertNil(entry(entry(reparsed, "limits"), "timeout"))
    }

    func testRemoveMiddleEntry() throws {
        let input = try fixture("app.json5")
        var doc = try JSON5.Document(input)
        try doc.remove(Path([.key("limits")]).appendingKey("maxConnections"))
        let output = doc.write()

        // `maxConnections: 100,` (first entry, with its following comma) is
        // gone; `timeout: 30,` and its trailing comma are untouched.
        let expected = input.replacingOccurrences(of: "    maxConnections: 100,\n", with: "")
        XCTAssertEqual(output, expected)
        let reparsed = try Parser().parse(output)
        XCTAssertEqual(entry(entry(reparsed, "limits"), "timeout")?.numberText, "30")
        XCTAssertNil(entry(entry(reparsed, "limits"), "maxConnections"))
    }

    func testRemoveArrayItem() throws {
        let input = try fixture("app.json5")
        var doc = try JSON5.Document(input)
        try doc.remove(Path([.key("features")]).appendingIndex(1)) // "metrics"
        let output = doc.write()

        // The `"metrics",` line is gone; the comment and the other items are
        // untouched.
        let expected = input.replacingOccurrences(of: "    \"metrics\",\n", with: "")
        XCTAssertEqual(output, expected)
        let reparsed = try Parser().parse(output)
        let features = entry(reparsed, "features")?.arrayValue
        XCTAssertEqual(features?.map { $0.stringValue ?? "" }, ["auth", "logging"])
    }

    // MARK: - Add

    func testAddKeyToTrailingCommaObject() throws {
        let input = try fixture("app.json5")
        var doc = try JSON5.Document(input)
        try doc.add(.key("limits"), key: "retries", value: .number("5"))
        let output = doc.write()

        // Inserted before the closing brace; the last entry already has a
        // trailing comma, so no leading comma is added.
        let expected = input.replacingOccurrences(
            of: "    timeout: 30,\n  },",
            with: "    timeout: 30,\n  \"retries\": 5\n  },"
        )
        XCTAssertEqual(output, expected)
        let reparsed = try Parser().parse(output)
        XCTAssertEqual(entry(entry(reparsed, "limits"), "retries")?.numberText, "5")
    }

    func testAddKeyToNoTrailingCommaObject() throws {
        let input = try fixture("build.json5")
        var doc = try JSON5.Document(input)
        try doc.add(.key("strict"), key: "errors", value: .bool(true))
        let output = doc.write()

        // `strict` has no trailing comma, so a leading comma is added.
        let expected = input.replacingOccurrences(
            of: "    warnings: false\n  },",
            with: "    warnings: false, \"errors\": true\n  },"
        )
        XCTAssertEqual(output, expected)
        let reparsed = try Parser().parse(output)
        XCTAssertEqual(entry(entry(reparsed, "strict"), "errors")?.boolValue, true)
    }

    func testAddToEmptyContainer() throws {
        let input = try fixture("build.json5")
        var doc = try JSON5.Document(input)
        try doc.add(.key("defines"), value: .string("DEBUG"))
        try doc.add(.key("env"), key: "CI", value: .bool(true))
        let output = doc.write()

        // Empty containers: no leading comma.
        let expected = input
            .replacingOccurrences(of: "defines: [],", with: "defines: [\"DEBUG\"],")
            .replacingOccurrences(of: "env: {},", with: "env: {\"CI\": true},")
        XCTAssertEqual(output, expected)
        let reparsed = try Parser().parse(output)
        XCTAssertEqual(entry(reparsed, "defines")?.arrayValue?.map { $0.stringValue ?? "" }, ["DEBUG"])
        XCTAssertEqual(entry(entry(reparsed, "env"), "CI")?.boolValue, true)
    }

    func testAddToArrayWithTrailingComma() throws {
        let input = try fixture("app.json5")
        var doc = try JSON5.Document(input)
        try doc.add(.key("features"), value: .string("billing"))
        let output = doc.write()

        // The last element already has a trailing comma, so no leading comma.
        let expected = input.replacingOccurrences(
            of: "    \"logging\",\n  ],",
            with: "    \"logging\",\n  \"billing\"\n  ],"
        )
        XCTAssertEqual(output, expected)
        let reparsed = try Parser().parse(output)
        let features = entry(reparsed, "features")?.arrayValue
        XCTAssertEqual(features?.map { $0.stringValue ?? "" }, ["auth", "metrics", "logging", "billing"])
    }

    // MARK: - Multiple edits

    func testMultipleEdits() throws {
        let input = try fixture("app.json5")
        var doc = try JSON5.Document(input)
        try doc.replace(.key("version"), with: .string("2.0.0"))
        try doc.remove(Path([.key("limits")]).appendingKey("timeout"))
        try doc.add(.key("features"), value: .string("billing"))
        let output = doc.write()

        // Apply the three edits to the input independently and compare.
        var expected = input
        expected = expected.replacingOccurrences(of: "version: \"1.0.0\",", with: "version: \"2.0.0\",")
        expected = expected.replacingOccurrences(of: "    timeout: 30,\n", with: "")
        expected = expected.replacingOccurrences(
            of: "    \"logging\",\n  ],",
            with: "    \"logging\",\n  \"billing\"\n  ],"
        )
        XCTAssertEqual(output, expected)
    }

    // MARK: - Errors

    func testUnresolvedPathThrows() throws {
        let input = try fixture("app.json5")
        var doc = try JSON5.Document(input)
        XCTAssertThrowsError(try doc.replace(.key("nope"), with: .number("1")))
        XCTAssertThrowsError(try doc.remove(Path([.key("limits")]).appendingKey("missing")))
        XCTAssertThrowsError(try doc.add(.key("name"), key: "x", value: .number("1")))
    }

    func testWriteWithNoEditsIsIdentity() throws {
        let input = try fixture("app.json5")
        let doc = try JSON5.Document(input)
        XCTAssertEqual(doc.write(), input)
    }
}
