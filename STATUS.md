# Status

- **Current milestone:** M4 (Writer) — starting.
- **Last done:** M3 (2026-12-04) — `JSONCompatTests` asserts every grammar-related `y_` case in JSONTestSuite parses to the same value as `JSONSerialization` (95 cases, 0 mismatches; ADR 0002). `docs/COMPATIBILITY.md` documents all 27 `n_` cases the parser accepts (valid JSON5, invalid strict JSON) with the exact input and the JSON5 feature that makes each valid. check.sh green; 56 tests pass; conformance json5-tests 114/114, JSONTestSuite 256 y_ + 27 n_ expected-failing. CI green on ubuntu-latest and macos-latest (a75e8cf, d318c98). M3 done.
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
- 2026-12-04: M3 CI fix — Linux build failed on Darwin-only kCFBooleanTrue/False. Per the new AGENTS.md rule (no CoreFoundation/Darwin/Obj-C bridging on Linux), the `.bool` comparison now uses a plain `n.boolValue == b`: both sides parse the same text, so a boolean is always a boolean NSNumber and no type-id check is needed. No CF/Darwin/Obj-C anywhere. Pushed (69630d5).
- 2026-12-04: M3 CI fix — Linux test failed on two Darwin-vs-corelibs Foundation differences: (1) corelibs JSONSerialization parses non-integer numbers to the nearest Double (its fromJSONNumber only uses Decimal when digitCount > 17), so the number comparison now uses `Double(text) == n.doubleValue` (both the nearest Double to the same text) instead of a lossy NSDecimalNumber conversion; (2) corelibs keeps the last value for a duplicate key, Darwin keeps the first, so the object comparison reduces ours to each and passes if either matches. Pushed (a75e8cf).
- 2026-12-04: M3 done — CI green on ubuntu-latest and macos-latest (a75e8cf, d318c98). ADR 0002 updated for the cross-platform comparison. 56 tests; conformance json5-tests 114/114, JSONTestSuite 256 y_ + 27 n_ expected-failing.
