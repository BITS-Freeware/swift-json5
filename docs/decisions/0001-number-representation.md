# 0001 — Number representation: exact `Decimal` from source text

## Context

`JSON5.Value.number` keeps a number's source text (ROADMAP M1: "source text
plus typed accessors"). The accessors must convert on demand without losing
precision, and `Decimal` is the only Foundation type that can hold the exact
value of a JSON5 literal (e.g. `0.1`, `18446744073709551615`).

`Decimal` has limits that matter here (verified on macOS 27.2, Swift 6.4):

- `Decimal(string:)` rounds to 38–39 significant digits and returns `nil`
  past ~39 digits.
- `*` and `/` overflow/underflow to `NaN` past ~38 digits.
- `NSDecimalNumber(...).int64Value` silently wraps on overflow
  (`2^63` → `Int64.min`), so range checks must happen before conversion.
- `Decimal` cannot carry the sign of zero.

## Decision

- Interpret each number literal exactly: radix literals digit by digit
  (`value = value * radix + digit`), decimal literals as significand × 10^power
  with the power applied one step at a time. No `Double` anywhere in the
  path.
- `isInteger` is decided from the source text (trailing-zero rule), not from
  the `Decimal`, so `100.0` and `10e-1` are integers and `1.0e-1` is not.
- Integer accessors check the value against the target range with `Decimal`
  comparisons *before* converting through `NSDecimalNumber`.
- `intValue` is derived from `int64Value` (`Int64` == `Int` on all supported
  platforms).
- `-0` restores its sign in `doubleValue` from the source text.
- Digits are ASCII only (`ch.isASCII && ch.isNumber`): `Character.isNumber`
  accepts non-ASCII digits (e.g. `٣`) that `Int(String)` cannot parse.

## Consequences

- Numbers with more than ~39 significant digits are rounded by `Decimal`
  (the `Decimal` accessors) and read back as `NaN` if the power overflows.
  The source text is always preserved, so the writer (M4) and `numberText`
  are unaffected. `doubleValue` degrades gracefully (rounds).
- The integer range checks make overflow a `nil` instead of a wrapped value.
