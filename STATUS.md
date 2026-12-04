# Status

- **Current milestone:** M2 (Parser)
- **Last done:** M1 (2026-12-03) — `JSON5.Value` + exact `NumberValue` interpretation, typed accessors, `-0`, overflow, `1e308` fallback. 18 ValueTests + conformance green; CI green (bfa2157). M1 done.
- **Next step:** M2 — read ROADMAP M2, implement the parser (whitespace, comments, unquoted keys, trailing commas, exact numbers), wire into conformance harness, add parser unit tests.
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-03: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-03: M0 — package, M0 API stubs, vendored suites + SOURCE.md, conformance harness, check.sh, CI. Local green: json5-tests 31 passed / 83 expected-failing, JSONTestSuite 188 passed / 95 expected-failing.
- 2026-12-03: M0 pushed (ff65e07); CI green on ubuntu-latest and macos-latest. M0 done.
- 2026-12-03: M1 — exact number interpretation (Decimal, no Double), typed accessors, `-0`, overflow, `1e308` fallback; 18 ValueTests + conformance green. ADR 0001.
