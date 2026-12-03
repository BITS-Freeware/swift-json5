# Roadmap

Goal: `swift-json5` 0.1.0, a dependency-free Swift library (5.10+, macOS 13+, iOS 16+, Linux) that parses and writes JSON5 exactly as the JSON5 specification (version 1.0.0) defines it, keeps numbers exact, reports errors with line and column, and maps Swift types to and from JSON5 through `Codable`.

Fixed choices: Swift Package Manager only; one library product, `JSON5`; no dependencies outside the Swift standard library and Foundation; MIT license; `scripts/check.sh` runs exactly what CI runs (`ubuntu-latest` and `macos-latest`, free on public repositories). Numbers are kept as their source text until the caller asks for a type, so no precision is lost. The parser has configurable limits on nesting depth and input size.

Oracles:
- The JSON5 test suite (github.com/json5/json5-tests: `.json5` and `.json` files that must parse, and `.js` and `.txt` files that must not), vendored under `Tests/Conformance/json5-tests/` with a `SOURCE.md` naming the upstream commit and license.
- Every example and grammar rule in the JSON5 specification (spec.json5.org), written into tests with the section number in each test name.
- Every valid JSON text is valid JSON5: the `y_` and `n_` cases of JSONTestSuite (github.com/nst/JSONTestSuite) that are about JSON's grammar, vendored with their own `SOURCE.md`, where each `y_` case must parse to the same value as Foundation's `JSONSerialization`.
- Round trips: for seeded random values, `parse(write(value)) == value` in every writer style.

## M0: Skeleton and CI
Package `JSON5`, `scripts/check.sh` (swift build, swift test), `.github/workflows/ci.yml` on `ubuntu-latest` and `macos-latest`, and the vendored suites with their `SOURCE.md` files. A test harness that loads every case and runs it (cases expected to fail for now are listed, not skipped silently).
Done when: `scripts/check.sh` passes locally and on CI.

## M1: Values
`JSON5.Value`: null, bool, number (source text plus typed accessors for `Int`, `Int64`, `UInt64`, `Double` and `Decimal`, with `Infinity`, `-Infinity` and `NaN`), string, array, and an object that keeps key order and reports duplicate keys.
Done when: unit tests cover every kind and every number accessor, including overflow and `-0`.

## M2: Lexer and parser
Whitespace (including the Unicode space separators the spec lists), single-line and block comments, identifiers as keys (with Unicode escapes), single- and double-quoted strings with every escape and line continuation, hexadecimal numbers, leading and trailing decimal points, explicit plus signs, and trailing commas. Errors carry line, column and byte offset.
Done when: every case in json5-tests passes, and every grammar rule in the spec has a passing and a failing test.

## M3: JSON compatibility
Done when: every grammar-related `y_` case in JSONTestSuite parses to the same value as `JSONSerialization`, and every `n_` case is rejected or listed in `docs/COMPATIBILITY.md` with the reason JSON5 accepts it (for example a trailing comma).

## M4: Writer
Write a value as strict JSON (when it has no `Infinity` or `NaN`), as compact JSON5, or pretty-printed JSON5 with options: indent, quote style, unquoted keys where they are valid identifiers, trailing commas, and sorted keys.
Done when: for 1,000 seeded random values in each style, parsing the output gives back the value, and strict-JSON output is accepted by `JSONSerialization`.

## M5: Codable
`JSON5Encoder` and `JSON5Decoder`: structs, enums, optionals, arrays, dictionaries, `Date` and `Data` strategies like Foundation's JSON coders, key strategies (including snake case), and non-conforming float strategies mapped to JSON5's `Infinity` and `NaN`.
Done when: unit tests cover each supported type and each error, and a nested model round-trips in every writer style.

## M6: Configuration files
The common use is configuration: keep comments and formatting when a document is edited. `JSON5.Document` parses with trivia (comments and whitespace) attached, allows replacing, adding and removing values by path, and writes back with everything else unchanged.
Done when: tests edit sample configuration files (written in the repository, with comments) and the diff of the output touches only the edited values.

## M7: Performance
A benchmark (parse and write a 10 MB generated document; record the times in `docs/PERF.md`) with a quick mode in `scripts/check.sh`.
Done when: the benchmark runs in `scripts/check.sh` and `docs/PERF.md` records the numbers.

## M8: Documentation and 0.1.0
README API guide with examples verified against the real API, `CHANGELOG.md`, and tag `v0.1.0`.
Done when: the tag is pushed with CI green. Then list "Move to BITS-Freeware" under Needs the Maintainer.
