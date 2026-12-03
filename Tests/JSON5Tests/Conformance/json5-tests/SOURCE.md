# Vendored: json5-tests

- Upstream: https://github.com/json5/json5-tests
- Commit: `ceb24d4080137d70833f86c25659c1331b80a387`
- License: MIT (see `LICENSE.md` in this directory)

File extensions signal the expected behavior:

- `.json` — valid JSON, must parse as JSON5.
- `.json5` — JSON5, must parse.
- `.js` — valid ES5 that JSON5 explicitly disallows; must be rejected.
- `.txt` — invalid; must be rejected.
- `.errorSpec` — the error location the upstream suite expects for the
  adjacent `.txt`/`.js` file (byte offset `at`, `lineNumber`, `columnNumber`).
  Used as a reference; our parser reports its own error positions.
