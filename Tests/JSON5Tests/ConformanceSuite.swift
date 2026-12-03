import Foundation
import XCTest
import JSON5

/// A conformance case from one of the vendored suites.
struct ConformanceCase: Sendable {
    enum Expectation: Sendable {
        case mustParse
        case mustReject
    }

    /// Path relative to the Conformance root, e.g.
    /// `json5-tests/arrays/trailing-comma-array.json5`.
    let id: String
    let expectation: Expectation
    let data: Data
    /// Upstream error location for rejected cases (json5-tests only).
    let errorSpec: ErrorSpec?

    struct ErrorSpec: Sendable {
        let at: Int
        let line: Int
        let column: Int
    }
}

enum ConformanceError: Error {
    case missingDirectory(String)
    case unreadable(String)
}

/// Loads the vendored suites from the test bundle.
enum ConformanceSuite {
    /// Root of the vendored suites inside the test bundle.
    static func root() throws -> URL {
        guard let url = Bundle.module.resourceURL else {
            throw ConformanceError.missingDirectory("Conformance")
        }
        return url.appendingPathComponent("Conformance")
    }

    /// All cases of the json5-tests suite.
    static func loadJSON5Cases() throws -> [ConformanceCase] {
        let root = try root()
        let dir = root.appendingPathComponent("json5-tests")
        var cases: [ConformanceCase] = []
        for url in try fileURLs(under: dir) {
            let rel = String(url.path.dropFirst(root.path.count + 1))
            switch url.pathExtension {
            case "json", "json5":
                cases.append(ConformanceCase(
                    id: rel, expectation: .mustParse,
                    data: try Data(contentsOf: url), errorSpec: nil))
            case "js", "txt":
                cases.append(ConformanceCase(
                    id: rel, expectation: .mustReject,
                    data: try Data(contentsOf: url),
                    errorSpec: try errorSpec(for: url)))
            default:
                break // SOURCE.md, LICENSE.md, .errorSpec
            }
        }
        return cases.sorted { $0.id < $1.id }
    }

    /// All grammar cases of JSONTestSuite (`y_` and `n_` only).
    static func loadJSONTestSuiteCases() throws -> [ConformanceCase] {
        let root = try root()
        let dir = root
            .appendingPathComponent("JSONTestSuite")
            .appendingPathComponent("test_parsing")
        var cases: [ConformanceCase] = []
        for url in try fileURLs(under: dir) {
            let name = url.deletingPathExtension().lastPathComponent
            let rel = String(url.path.dropFirst(root.path.count + 1))
            if name.hasPrefix("y_") {
                cases.append(ConformanceCase(
                    id: rel, expectation: .mustParse,
                    data: try Data(contentsOf: url), errorSpec: nil))
            } else if name.hasPrefix("n_") {
                cases.append(ConformanceCase(
                    id: rel, expectation: .mustReject,
                    data: try Data(contentsOf: url), errorSpec: nil))
            }
            // `i_` cases are implementation choices; not tested.
        }
        return cases.sorted { $0.id < $1.id }
    }

    /// All regular files under a directory, in stable order.
    private static func fileURLs(under dir: URL) throws -> [URL] {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: dir, includingPropertiesForKeys: nil
        ) else {
            throw ConformanceError.missingDirectory(dir.path)
        }
        var urls: [URL] = []
        for case let url as URL in enumerator {
            if fm.fileExists(atPath: url.path) {
                urls.append(url)
            }
        }
        return urls.sorted { $0.path < $1.path }
    }

    /// The `.errorSpec` file next to a rejected case, if any.
    private static func errorSpec(for url: URL) throws -> ConformanceCase.ErrorSpec? {
        let spec = url.deletingPathExtension().appendingPathExtension("errorSpec")
        guard FileManager.default.fileExists(atPath: spec.path) else { return nil }
        let raw = String(
            data: try Data(contentsOf: spec), encoding: .utf8) ?? ""
        // The spec files are JSON5 (unquoted keys). We only need the three
        // integer fields; read them directly so string values (e.g.
        // `message`) are never touched.
        guard let at = intValue(forKey: "at", in: raw),
              let line = intValue(forKey: "lineNumber", in: raw),
              let column = intValue(forKey: "columnNumber", in: raw)
        else {
            throw ConformanceError.unreadable(spec.path)
        }
        return ConformanceCase.ErrorSpec(at: at, line: line, column: column)
    }

    /// The integer value of a bare `key: <int>` field in JSON5 text.
    private static func intValue(forKey key: String, in text: String) -> Int? {
        // Find `key` followed by optional whitespace and a colon.
        guard let range = text.range(of: key + ":") ?? text.range(of: key + " :")
        else { return nil }
        let rest = text[range.upperBound...]
        var digits = ""
        for ch in rest {
            if ch == "," || ch == "}" || ch == "\n" || ch == "\r" { break }
            if ch.isNumber {
                digits.append(ch)
            } else if ch == " " || ch == "\t" {
                continue
            } else {
                break
            }
        }
        return Int(digits)
    }
}
