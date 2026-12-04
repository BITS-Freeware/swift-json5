# Status

- **Current milestone:** M2 (Parser) — done, pushing.
- **Last done:** M2 parser + grammar-rule unit tests (2026-12-03) — full lexer + parser: whitespace (incl. all Unicode space separators), single-line/block comments, identifiers as keys (Unicode escapes), single/double-quoted strings (all escapes + line continuation), hex numbers, leading/trailing decimal points, explicit `+` sign, trailing commas, exact numbers (source text). ParserTests: 37 tests, every grammar rule has a passing and a failing test. Fixed isWS UTF-8 bytes for U+1680, U+2028, U+2029, U+202F. Conformance: json5-tests 114/114 pass, JSONTestSuite 256 y_ pass + 27 n_ expected-failing (documented in docs/COMPATIBILITY.md). check.sh green.
- **Next step:** M3 (JSON compatibility) — every grammar-related `y_` case in JSONTestSuite must parse to the same value as `JSONSerialization`; the 27 `n_` cases are already listed in docs/COMPATIBILITY.md with reasons.
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-03: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-03: M0 — package, M0 API stubs, vendored suites + SOURCE.md, conformance harness, check.sh, CI. Local green: json5-tests 31 passed / 83 expected-failing, JSONTestSuite 188 passed / 95 expected-failing.
- 2026-12-03: M0 pushed (ff65e07); CI green on ubuntu-latest and macos-latest. M0 done.
- 2026-12-03: M1 — exact number interpretation (Decimal, no Double), typed accessors, `-0`, overflow, `1e308` fallback; 18 ValueTests + conformance green. ADR 0001.
- 2026-12-03: M2 — full lexer + parser; conformance regenerated (json5-tests 114/114, JSONTestSuite 256 y_ + 27 n_ expected-failing). Pushed (11153fb); CI pending.
- 2026-12-03: M2 — ParserTests (37 tests, every grammar rule pass+fail); fixed isWS bytes for U+1680/U+2028/U+2029/U+202F. Pushed (0cc955f). M2 done when CI green.
