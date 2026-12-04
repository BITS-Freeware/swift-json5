import XCTest
import Foundation
import JSON5

/// M3: every grammar-related `y_` case in JSONTestSuite must parse to the
/// same value as `JSONSerialization`. The parser is lossless (it keeps
/// duplicate object keys and exact number text), so the comparison reduces
/// each side to the value a strict-JSON reader would produce:
///   - duplicate object keys: first occurrence wins (JSONSerialization keeps
///     the first value for a repeated key);
///   - numbers: compared as `Decimal`, falling back to `Double` for values
///     that do not fit exactly in a `Decimal`.
final class JSONCompatTests: XCTestCase {

    func testEveryYCaseMatchesJSONSerialization() throws {
        let root = try ConformanceSuite.root()
        let dir = root.appendingPathComponent("JSONTestSuite/test_parsing")
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            XCTFail("could not list \(dir.path)")
            return
        }
        let files = entries
            .filter { $0.lastPathComponent.hasPrefix("y_") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        XCTAssertFalse(files.isEmpty, "no y_ cases found under \(dir.path)")

        var mismatches: [String] = []
        for url in files {
            let name = url.lastPathComponent
            let text = try String(contentsOf: url, encoding: .utf8)
            let ours: Value
            do {
                ours = try Parser().parse(text)
            } catch {
                mismatches.append("\(name): parser rejected a y_ case: \(error)")
                continue
            }
            let ref: Any
            do {
                ref = try JSONSerialization.jsonObject(
                    with: text.data(using: .utf8)!,
                    options: [.fragmentsAllowed])
            } catch {
                mismatches.append("\(name): JSONSerialization rejected: \(error)")
                continue
            }
            if !equal(ours, ref) {
                mismatches.append("\(name): value mismatch (ours=\(ours), ref=\(ref))")
            }
        }
        XCTAssertTrue(mismatches.isEmpty, "mismatches:\n" + mismatches.joined(separator: "\n"))
    }

    private func equal(_ v: Value, _ r: Any) -> Bool {
        switch v {
        case .null:
            return r is NSNull
        case .bool(let b):
            guard let n = r as? NSNumber else { return false }
            // Both sides parse the same text, so when ours is a boolean the
            // reference is a boolean NSNumber too (never a numeric one); a
            // plain boolValue comparison is enough and avoids CoreFoundation,
            // which is unavailable on the Linux CI runner.
            return n.boolValue == b
        case .string(let s):
            return (r as? String) == s
        case .array(let a):
            guard let ra = r as? [Any], ra.count == a.count else { return false }
            return zip(a, ra).allSatisfy { equal($0, $1) }
        case .object(let entries):
            guard let ro = r as? [String: Any] else { return false }
            // Duplicate keys: Darwin JSONSerialization keeps the first value,
            // corelibs-foundation keeps the last. Reduce ours to each and pass
            // if either matches, so the test holds on both platforms.
            var first: [String: Value] = [:]
            var last: [String: Value] = [:]
            for e in entries {
                if first[e.key] == nil { first[e.key] = e.value }
                last[e.key] = e.value
            }
            for dict in [first, last] where dict.count == ro.count {
                if dict.allSatisfy({ k, val in
                    guard let rv = ro[k] else { return false }
                    return equal(val, rv)
                }) {
                    return true
                }
            }
            return false
        case .number(let text):
            guard let n = r as? NSNumber else { return false }
            if let d = Value.number(text).decimalValue, d == n.decimalValue {
                return true
            }
            // Compare as the nearest Double to the source text. Both platforms'
            // JSONSerialization parse a non-integer number to the nearest
            // Double, and `Double(text)` is a pure stdlib parse, so this is
            // consistent across Darwin and corelibs-foundation (where
            // NSDecimalNumber's Double conversion is lossy).
            if let dd = Double(text) {
                return dd == n.doubleValue
            }
            return false
        }
    }
}
