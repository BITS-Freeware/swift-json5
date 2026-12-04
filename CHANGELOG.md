# Changelog

All notable changes to swift-json5 are listed here. The format is based on
[Keep a Changelog](https://keepachangelog.com/), and the project follows
[Semantic Versioning](https://semver.org/).

## [0.1.0] - 2026-12-04

First release.

### Added

- **Parser** (`Parser`): a JSON5 parser that accepts comments, trailing
  commas, unquoted keys, single-quoted strings, hexadecimal numbers,
  `Infinity` and `NaN`, and keeps numbers as their exact source text.
  Configurable `maxDepth` and `maxInputBytes` limits. Throws `JSON5Error`
  with 1-based line/column and 0-based byte offset.
- **Value** (`Value`): an enum with `null`, `bool`, `number`, `string`,
  `array` and `object` cases. Numbers keep their source text; typed
  accessors (`stringValue`, `boolValue`, `numberText`, `decimalValue`,
  `intValue`, `doubleValue`, `arrayValue`, `objectValue`) convert on demand.
  Objects keep ordered keys and report duplicates.
- **Writer** (`Writer`): renders a `Value` back to text. Presets
  `strictJSON` (strict JSON), `compact` (compact JSON5) and `pretty`
  (pretty-printed JSON5), plus configurable options (indent, quote style,
  unquoted keys, trailing commas, sorted keys).
- **Codable** (`JSON5Encoder`, `JSON5Decoder`): mirror `JSONEncoder` /
  `JSONDecoder` for the common strategies (dates, keys, non-conforming
  floats) and support `Date`, `Data` and `UUID` in addition to the usual
  `Codable` types.
- **Document** (`JSON5.Document`): trivia-preserving edits for
  configuration files. Parses with comments and whitespace attached, then
  `replace` / `add` / `remove` by `Path` and `write()` back with everything
  else byte-for-byte unchanged (ADR 0030).
- **Benchmark** (`json5-bench`): generates a JSON5 document of a target
  size, times parsing and writing it, and prints size, times and
  throughput. Runs in quick mode from `scripts/check.sh`.
- **Conformance**: held to the public `json5-tests` suite (114/114) and the
  `JSONTestSuite` (256 passing, 27 documented expected-failing).
