# Performance

`json5-bench` (the `Sources/json5-bench` executable) generates a JSON5
document of a target size, then times parsing it and writing the resulting
value back with the compact JSON5 writer. It prints the size, the parse and
write times, and the throughput.

## How to run

```sh
# Quick mode (1 MB) — this is what scripts/check.sh runs.
swift run json5-bench 1

# Full benchmark (10 MB) — the numbers below.
swift run json5-bench 10
```

The generated document is a JSON5 object with ten sections; each section
holds many entries, and every entry carries a string, a number, and a small
array, plus a comment line and a trailing comma. So the document exercises
unquoted keys, comments, trailing commas, and nested objects and arrays —
the full JSON5 surface, not just strict JSON.

## Numbers

Recorded 2026-12-04 on an Apple silicon (arm64) macOS host, debug build
(`swift run`, `-Onone`).

| Size | Parse | Write | Parse throughput | Write throughput |
|------|-------|-------|------------------|------------------|
| 11.0 MB | 1026 ms | 229 ms | 10.7 MB/s | 33.6 MB/s |

Quick mode (1 MB) on the same host: parse ~98 ms, write ~23 ms.

## Notes

- These are debug-build numbers. A release build (`-O`) is faster; the
  relative shape (parse slower than write) is expected, because parsing
  must validate and build the value tree while writing walks an already
  parsed tree.
- The benchmark measures a single parse and a single write; it is a
  throughput sanity check, not a micro-benchmark. Times vary a few percent
  between runs.
