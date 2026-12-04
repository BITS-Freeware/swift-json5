# 0002: Comparing a lossless JSON5 value to a strict-JSON value

## Context

M3 requires that every grammar-related `y_` case in JSONTestSuite "parses to
the same value as `JSONSerialization`". But our `Value` is deliberately
**lossless**: it keeps duplicate object keys (in source order, with
`duplicates` reporting the repeats) and keeps numbers as their exact source
text. `JSONSerialization` is not lossless: it collapses duplicate keys to a
single value and represents numbers as `NSNumber`. So a naive structural
comparison would report false mismatches.

## Decision

The compatibility test reduces each side to the value a strict-JSON reader
would produce before comparing. `JSONSerialization` behaves differently on
Darwin and on Linux (corelibs-foundation), so the comparison is written to
hold on both:

- **Duplicate object keys** — Darwin `JSONSerialization` keeps the first
  value for a repeated key; corelibs-foundation keeps the last. The test
  reduces ours to each (first-wins and last-wins) and passes if either
  matches, so it stays faithful to the reference on both platforms.
- **Numbers** — compared as `Decimal` first (exact), then as `Double`. The
  `Double` fallback compares `Double(text) == n.doubleValue`: both are the
  nearest `Double` to the same source text. This is required because
  corelibs-foundation parses non-integer numbers to the nearest `Double`
  (its `fromJSONNumber` only uses `Decimal` when the digit count exceeds
  17), and converting that `Double` back through `NSDecimalNumber` is lossy
  on Linux. `Double(text)` is a pure stdlib parse, so the comparison is
  consistent across platforms.
- **Booleans** — compared via `n.boolValue == b`. Both sides parse the same
  text, so a boolean is always a boolean `NSNumber` and no type-id check is
  needed. (An earlier version used `kCFBooleanTrue`/`kCFBooleanFalse`
  identity, which does not compile on Linux; the AGENTS.md rule also
  forbids CoreFoundation.)

## Consequences

- The test asserts value-equivalence in the strict-JSON sense, which is what
  the milestone asks for, while the library itself stays lossless.
- The comparison is written against the platform that is stricter about
  each difference, so it holds on both Darwin and Linux.
- If the parser's duplicate-key or number semantics ever change, the test
  will catch a divergence from `JSONSerialization` rather than silently
  passing.
