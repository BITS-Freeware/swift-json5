# Status

- **Current milestone:** M2 (Parser)
- **Last done:** M2 parser (2026-12-03) — full lexer + parser: whitespace (incl. Unicode space separators), single-line/block comments, identifiers as keys (Unicode escapes), single/double-quoted strings (all escapes + line continuation), hex numbers, leading/trailing decimal points, explicit `+` sign, trailing commas, exact numbers (source text). Conformance: json5-tests 114/114 pass, JSONTestSuite 256 y_ pass + 27 n_ expected-failing (valid JSON5, documented in docs/COMPATIBILITY.md). check.sh green.
- **Next step:** M2 — add parser unit tests so every grammar rule in the spec has a passing and a failing test (M2 "Done when"). Then M3 (JSON compatibility).
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-03: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-03: M0 — package, M0 API stubs, vendored suites + SOURCE.md, conformance harness, check.sh, CI. Local green: json5-tests 31 passed / 83 expected-failing, JSONTestSuite 188 passed / 95 expected-failing.
- 2026-12-03: M0 pushed (ff65e07); CI green on ubuntu-latest and macos-latest. M0 done.
- 2026-12-03: M1 — exact number interpretation (Decimal, no Double), typed accessors, `-0`, overflow, `1e308` fallback; 18 ValueTests + conformance green. ADR 0001.
- 2026-12-03: M2 — full lexer + parser; conformance regenerated (json5-tests 114/114, JSONTestSuite 256 y_ + 27 n_ expected-failing). Pushed (11153fb); CI pending.
