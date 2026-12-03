# Status

- **Current milestone:** M0 (skeleton and CI)
- **Last done:** M0 locally green (2026-12-03): package, `scripts/check.sh`, CI workflow, vendored suites + `SOURCE.md`, conformance harness.
- **Next step:** push M0, confirm CI green on ubuntu + macos.
- **Blocked on:** nothing.

## Needs the Maintainer

- Nothing yet.

## Log

- 2026-12-03: repository set up with README, AGENTS, ROADMAP and STATUS.
- 2026-12-03: M0 — `Package.swift` (product `JSON5`), M0 API stubs (`Value`, `Error`, `Parser`), vendored json5-tests + JSONTestSuite with `SOURCE.md`, conformance harness (`ConformanceSuite`, `ConformanceTests`, `ExpectedFailures`), `scripts/check.sh`, `.github/workflows/ci.yml`. Local check green: json5-tests 31 passed / 83 expected-failing, JSONTestSuite 188 passed / 95 expected-failing, 0 problems.
