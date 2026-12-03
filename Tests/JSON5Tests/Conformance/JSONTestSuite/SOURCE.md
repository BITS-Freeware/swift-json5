# Vendored: JSONTestSuite

- Upstream: https://github.com/nst/JSONTestSuite
- Commit: `1ef36fa01286573e846ac449e8683f8833c5b26a`
- License: MIT (see `LICENSE` in this directory)

Only `test_parsing/` is vendored (the grammar cases). `test_transform/` is
about value semantics, not grammar, and is not used.

File names signal the expected behavior:

- `y_` — must be accepted by a JSON parser.
- `n_` — must be rejected by a JSON parser.
- `i_` — implementation choice; not tested.
