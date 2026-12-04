# Status

- **Current milestone:** M6 (Configuration files) — not started.
- **Last done:** M5 (Codable) (2026-12-04) — `JSON5Encoder` + `JSON5Decoder`: scalars, structs, enums, optionals, arrays, dictionaries, `Date`/`Data`/`UUID` strategies, key strategies (snake case), non-conforming floats (default `.throw`, matching Foundation; `.convertString` accepts both the string forms and the native `Infinity`/`NaN` literals the Writer emits). Fixed a real bug: the top-level `decode<T>` bypassed the `_JSON5SpecialDecodable` dispatch that the keyed/unkeyed containers use, so a top-level `Date`/`Data`/`UUID` ignored the configured strategies. Nested model round-trips in every writer style (strict, compact, pretty). 117 tests green, conformance json5-tests 114/114, JSONTestSuite 256 y_ + 27 n_.
- **Next step:** M6 — `JSON5.Document`: parse with trivia (comments + whitespace) attached, replace/add/remove values by path, write back with everything else unchanged. Tests edit sample config files (with comments) and the output diff touches only the edited values.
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
- 2026-12-04: M4 (Writer) — JSON5.Writer (strict JSON, compact + pretty JSON5; indent, quote style, unquoted keys, trailing commas, sorted keys; strict rejects non-JSON numbers). 22 unit tests + 1,000 seeded round-trips per style; strict output accepted by JSONSerialization. check.sh green (78 tests). Pushed (31d8579).
- 2026-12-04: M5 decoder — JSON5Decoder mirroring the encoder (scalars, structs, enums, optionals, Date/Data/UUID + key + non-conforming-float strategies). 26 unit tests. Fixed top-level decode<T> to route through _JSON5SpecialDecodable so top-level Date/Data/UUID honor the configured strategies. 116 tests green; conformance json5-tests 114/114, JSONTestSuite 256 y_ + 27 n_. Pushed (9d3ab35).
- 2026-12-04: M5 done — added nested-model round-trip test across strict/compact/pretty writer styles (117 tests green). M5 complete. Pushed (a675833).
