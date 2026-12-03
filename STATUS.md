# Status

- **Current milestone:** M1 (Values)
- **Last done:** M1 — `JSON5.Value` + exact `NumberValue` interpretation (Decimal, no Double in the path), typed accessors (Int/Int64/UInt64/Double/Decimal), `-0` sign, overflow, `1e308` fallback. 18 ValueTests pass; conformance 0 problems.
- **Next step:** M1 — commit, push, check CI; then start M2 (Parser).
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-03: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-03: M0 — package, M0 API stubs, vendored suites + SOURCE.md, conformance harness, check.sh, CI. Local green: json5-tests 31 passed / 83 expected-failing, JSONTestSuite 188 passed / 95 expected-failing.
- 2026-12-03: M0 pushed (ff65e07); CI green on ubuntu-latest and macos-latest. M0 done.
- 2026-12-03: M1 — exact number interpretation (Decimal, no Double), typed accessors, `-0`, overflow, `1e308` fallback; 18 ValueTests + conformance green. ADR 0001.
