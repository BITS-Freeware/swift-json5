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
would produce before comparing:

- **Duplicate object keys** — first occurrence wins. This matches what
  `JSONSerialization` actually returns (it keeps the first value for a
  repeated key), so the comparison is faithful to the reference, not just a
  convenience.
- **Numbers** — compared as `Decimal` first (exact), falling back to `Double`
  for values that do not fit exactly in a `Decimal`. This keeps the test
  meaningful for the large/small numbers in the suite without requiring bit
  identity of floating-point representations.
- **Booleans** — compared via `kCFBooleanTrue`/`kCFBooleanFalse` identity so
  a `true`/`false` is never confused with the `NSNumber` `1`/`0`.

## Consequences

- The test asserts value-equivalence in the strict-JSON sense, which is what
  the milestone asks for, while the library itself stays lossless.
- If the parser's duplicate-key or number semantics ever change, the test
  will catch a divergence from `JSONSerialization` rather than silently
  passing.
