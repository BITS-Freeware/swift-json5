# swift-json5

JSON5 for Swift: a parser and serializer for the [JSON5](https://json5.org/)
data interchange format (comments, trailing commas, unquoted keys,
single-quoted strings, hexadecimal numbers, `Infinity` and `NaN`), with
`Codable` support and comment-preserving edits for configuration files. No
dependencies. Works on macOS, iOS and Linux.

Status: 0.1.0. See `ROADMAP.md` and `STATUS.md`. License: MIT.

## Installation

Add the package to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/BITS-Freeware/swift-json5.git", from: "0.1.0"),
],
targets: [
    .target(name: "MyTarget", dependencies: [
        .product(name: "JSON5", package: "swift-json5"),
    ]),
]
```

## Parsing

```swift
import JSON5

let text = """
// A configuration file.
{
  name: "app",   // unquoted key, trailing comma
  version: 1.2,
  flags: ["a", "b",],
}
"""

let value = try Parser().parse(text)   // Value
```

`Parser` has two limits, both configurable:

```swift
let parser = Parser(maxDepth: 100, maxInputBytes: 10_000_000)
```

### Reading values

`Value` is an enum with `null`, `bool`, `number`, `string`, `array` and
`object` cases. Numbers keep their source text so no precision is lost;
typed accessors convert on demand:

```swift
if case .object(let entries) = value {
    for entry in entries {
        print(entry.key, entry.value)
    }
}

// Typed accessors (all optional, nil when the kind differs):
value.stringValue          // String?
value.boolValue            // Bool?
value.numberText           // String?  the exact source text
value.decimalValue         // Decimal?
value.intValue             // Int?
value.doubleValue          // Double?
value.arrayValue           // [Value]?
value.objectValue          // [ObjectEntry]?
value.duplicates           // [String]?  keys that occur more than once
```

## Writing

`Writer` renders a `Value` back to text. Three presets cover the common
cases:

```swift
try Writer.strictJSON(value)   // strict JSON (no JSON5 extensions)
try Writer.compact(value)      // compact JSON5
try Writer.pretty(value)       // pretty-printed JSON5 (2-space indent)
```

`strictJSON` is safe to feed to any strict JSON parser. For more control,
configure the options:

```swift
var options = Writer.Options()
options.indent = "  "
options.quote = .single          // .double or .single
options.unquotedKeys = true
options.trailingComma = true
options.sortedKeys = true
let writer = Writer(options: options)
let text = try writer.write(value)
```

## Codable

`JSON5Encoder` and `JSON5Decoder` mirror `JSONEncoder`/`JSONDecoder` for the
common strategies (dates, keys, non-conforming floats) and support
`Date`, `Data` and `UUID` in addition to the usual `Codable` types.

```swift
struct Config: Codable {
    var name: String
    var version: Int
    var flags: [String]
}

let encoder = JSON5Encoder()
let data = try encoder.encode(Config(name: "app", version: 1, flags: ["a"]))
let text = String(data: data, encoding: .utf8)!

let decoder = JSON5Decoder()
let config = try decoder.decode(Config.self, from: text)
```

Strategies are settable, as with Foundation:

```swift
encoder.dateEncodingStrategy = .iso8601
decoder.dateDecodingStrategy = .iso8601
encoder.keyEncodingStrategy = .convertToSnakeCase
decoder.keyDecodingStrategy = .convertFromSnakeCase
```

## Editing configuration files

`JSON5.Document` parses a file with its comments and whitespace attached,
lets you replace, add and remove values by path, and writes back with
everything else byte-for-byte unchanged. This is the right tool for
round-tripping configuration files without reformatting them.

```swift
let source = """
{
  name: "app",
  version: 1,
  server: { host: "localhost" },
  flags: ["a", "b"],
}
"""

var doc = try JSON5.Document(source)

// Read a value by path.
let name = try doc.value(at: Path([.key("name")]))

// Replace, add and remove.
try doc.replace(Path([.key("version")]), with: .number("2"))
try doc.add(Path([.key("server")]), key: "port", value: .number("8080"))
try doc.remove(Path([.key("flags")]))

// Write back: only the edited values changed.
let output = doc.write()
```

Paths are built from components:

```swift
Path([.key("server")]).appendingKey("tls")   // server.tls
Path([.key("flags")]).appendingIndex(0)      // flags[0]
```

New and replaced values are rendered with the compact JSON5 writer; the
rest of the file is preserved exactly.

## Errors

All throwing APIs throw `JSON5Error`, which carries a message and the
1-based line and column (and 0-based byte offset) of the problem:

```swift
do {
    _ = try Parser().parse("{ bad }")
} catch let error as JSON5Error {
    print(error.message, "at line", error.line, "column", error.column)
}
```

## Performance

`scripts/check.sh` runs a quick benchmark after the tests. For the full
numbers (parse and write a 10 MB generated document) see `docs/PERF.md`.
