import Foundation
import XCTest
import JSON5

/// Runs every case of the vendored suites through the parser.
///
/// Cases that fail are listed in `ExpectedFailures` with a reason, never
/// skipped silently: an expected failure is reported as a skip, an
/// unexpected failure fails the test, and a case that now passes while
/// still listed is reported so the list stays accurate.
final class ConformanceTests: XCTestCase {
    private let parser = Parser()

    /// Run one suite of cases.
    private func run(_ cases: [ConformanceCase], suite: String) throws {
        var expected = 0
        var passed = 0
        var failures: [String] = []

        for case let c in cases {
            let result: Result<Value, Error>
            // Strict UTF-8: invalid bytes are a parse failure, not
            // replacement characters.
            if let text = String(data: c.data, encoding: .utf8) {
                do {
                    result = .success(try parser.parse(text))
                } catch {
                    result = .failure(error)
                }
            } else {
                result = .failure(
                    JSON5Error(message: "invalid UTF-8", offset: 0, line: 1, column: 1))
            }

            switch (c.expectation, result) {
            case (.mustParse, .success):
                if ExpectedFailures.mustParse.contains(c.id) {
                    let msg = "now parses but still listed in ExpectedFailures.mustParse: "
                    failures.append(msg + c.id)
                } else {
                    passed += 1
                }
            case (.mustParse, .failure(let error)):
                if ExpectedFailures.mustParse.contains(c.id) {
                    expected += 1
                } else {
                    let msg = "unexpected failure: " + c.id + ": "
                    failures.append(msg + "\(error)")
                }
            case (.mustReject, .success):
                if ExpectedFailures.mustReject.contains(c.id) {
                    expected += 1
                } else {
                    let msg = "accepted but must be rejected: "
                    failures.append(msg + c.id)
                }
            case (.mustReject, .failure):
                if ExpectedFailures.mustReject.contains(c.id) {
                    let msg = "now rejects but still listed in ExpectedFailures.mustReject: "
                    failures.append(msg + c.id)
                } else {
                    passed += 1
                }
            }
        }

        if !failures.isEmpty {
            let summary = failures.joined(separator: "\n")
            let header = suite + ": " + "\(failures.count)" + " problem(s), "
                + "\(passed)" + " passed, " + "\(expected)" + " expected-failing:"
            XCTFail(header + "\n" + summary)
        }
        // Keep the counts visible in the test log.
        let log = suite + ": " + "\(passed)" + " passed, " + "\(expected)"
            + " expected-failing, " + "\(failures.count)" + " problem(s)"
        print(log)
    }

    func testJSON5TestsSuite() throws {
        try run(try ConformanceSuite.loadJSON5Cases(), suite: "json5-tests")
    }

    func testJSONTestSuite() throws {
        try run(try ConformanceSuite.loadJSONTestSuiteCases(), suite: "JSONTestSuite")
    }
}
