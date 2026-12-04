// json5-bench: parse and write a generated JSON5 document and report timings.
//
// Usage:
//   json5-bench [targetMB]
//
// `targetMB` is the approximate size of the generated document in megabytes
// (default 10). The document is a JSON5 object with sections of entries,
// each entry carrying a string, a number, and a small array, plus comments
// and trailing commas. It prints one line with the size and the parse and
// write times, and one line with throughput.

import Foundation
import JSON5

func generate(targetMB: Int) -> String {
    // One entry (its comment line plus its entry line) is roughly this many
    // bytes. Used to size the document to the target.
    let perEntry = 90
    let targetBytes = targetMB * 1024 * 1024
    let sections = 10
    let entriesPerSection = max(1, targetBytes / (sections * perEntry))

    var out = ""
    out.reserveCapacity(targetBytes)
    out.append("{\n")
    out.append("  // Generated JSON5 benchmark document.\n")
    out.append("  root: {\n")

    for s in 0..<sections {
        out.append("    // Section \(s)\n")
        out.append("    section\(s): {\n")
        for e in 0..<entriesPerSection {
            out.append("      // entry \(e)\n")
            out.append("      entry\(e): { name: \"name-\(s)-\(e)\", count: \(e), tags: [\"a\", \"b\", \"c\"], },\n")
        }
        out.append("    },\n")
    }
    out.append("  },\n")
    out.append("}\n")
    return out
}

func mb(_ bytes: Int) -> String {
    String(format: "%.1f", Double(bytes) / (1024.0 * 1024.0))
}

func ms(_ seconds: Double) -> String {
    String(format: "%.1f", seconds * 1000.0)
}

let args = Array(CommandLine.arguments.dropFirst())
let targetMB = args.first.flatMap { Int($0) } ?? 10

let text = generate(targetMB: targetMB)
let size = text.utf8.count

// Parse.
let t0 = Date()
let value = try Parser().parse(text)
let parseSeconds = Date().timeIntervalSince(t0)

// Write back (compact JSON5).
let t1 = Date()
let written = try Writer.compact(value)
let writeSeconds = Date().timeIntervalSince(t1)

let parseMBps = Double(size) / (1024.0 * 1024.0) / parseSeconds
let writeMBps = Double(written.utf8.count) / (1024.0 * 1024.0) / writeSeconds

print("json5-bench: size=\(mb(size))MB parse=\(ms(parseSeconds))ms write=\(ms(writeSeconds))ms")
print("json5-bench: parse=\(String(format: "%.1f", parseMBps))MB/s write=\(String(format: "%.1f", writeMBps))MB/s")
