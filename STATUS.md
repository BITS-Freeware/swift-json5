# Status

- **Current milestone:** M3 (JSON compatibility) — done, pushing.
- **Last done:** M3 (2026-12-03) — `JSONCompatTests` asserts every grammar-related `y_` case in JSONTestSuite parses to the same value as `JSONSerialization` (95 cases, 0 mismatches; duplicate keys first-wins, numbers compared as Decimal then Double — ADR 0002). `docs/COMPATIBILITY.md` documents all 27 `n_` cases the parser accepts (valid JSON5, invalid strict JSON) with the exact input and the JSON5 feature that makes each valid. check.sh green; 56 tests pass; conformance json5-tests 114/114, JSONTestSuite 256 y_ + 27 n_ expected-failing.
- **Next step:** M4 (Writer) — read the M4 section of ROADMAP.md and build the JSON5 writer.
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-03: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-03: M0 — package, M0 API stubs, vendored suites + SOURCE.md, conformance harness, check.sh, CI. Local green: json5-tests 31 passed / 83 expected-failing, JSONTestSuite 188 passed / 95 expected-failing.
- 2026-12-03: M0 pushed (ff65e07); CI green on ubuntu-latest and macos-latest. M0 done.
- 2026-12-03: M1 — exact number interpretation (Decimal, no Double), typed accessors, `-0`, overflow, `1e308` fallback; 18 ValueTests + conformance green. ADR 0001.
- 2026-12-03: M2 — full lexer + parser; conformance regenerated (json5-tests 114/114, JSONTestSuite 256 y_ + 27 n_ expected-failing). Pushed (11153fb); CI green.
- 2026-12-03: M2 — ParserTests (37 tests, every grammar rule pass+fail); fixed isWS bytes for U+1680/U+2028/U+2029/U+202F. Pushed (0cc955f); CI green. M2 done.
- 2026-12-03: M3 — JSONCompatTests (y_ == JSONSerialization, 95/95) + docs/COMPATIBILITY.md (27 n_ cases) + ADR 0002. Pushed; CI pending.
