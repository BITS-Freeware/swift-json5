# 0030 — Trivia-preserving `JSON5.Document` via source-span edits

## Context

M6 requires `JSON5.Document` to parse a configuration file with its comments
and whitespace, allow replacing, adding and removing values by path, and
write back with everything else unchanged. The "Done when" bar is that the
diff of the output touches only the edited values.

The existing `Parser` produces a `Value` tree and discards all trivia
(whitespace and comments). Re-serializing a `Value` with the `Writer` would
reformat the whole file, which fails the requirement.

## Decision

`JSON5.Document` keeps the original source text and records **edits as byte
spans of that source**. It builds a node tree in which every value, object
entry and array item carries the byte span it occupied in the original
text. Mutations do not rewrite the tree; they append an edit:

- `replace(path, value)` → edit `(valueSpan, rendered(value))`
- `remove(path)` → edit `(removalSpan, "")`, where `removalSpan` is the
  entry's whole line (including its trailing newline) when the entry owns
  its line, otherwise the entry plus one adjacent comma
- `add(path, key, value)` → edit `(zero-width span, text)`, where the text
  and position depend on the container's last value:
  - empty container → `rendered` right after the opening bracket
  - last value has a trailing comma → a new line, indented like the closing
    bracket, inserted just before the closing bracket's line (no comma)
  - last value has no trailing comma → `", " + rendered` right after the
    last value

`write()` applies the edits to the original source in descending offset
order, so untouched bytes are the original bytes verbatim and the diff
touches only the edited regions.

Line rule for `remove`: an entry "owns its line" when the bytes between the
line start and the entry's start, and between the entry's end (including its
own trailing comma, when present) and the line end, are all whitespace. Then
the whole line is deleted, which is the natural behaviour for a
line-oriented configuration file. When the entry shares its line with other
content, the minimal span (entry plus one adjacent comma) is deleted instead.
This keeps the result valid for first, middle and last entries and for
trailing commas, and leaves any comment between the value and the comma in
place.

New values are rendered with a compact JSON5 `Writer` (double quotes, no
unquoted keys, no trailing comma) so an inserted or replaced value is
self-contained and valid on its own.

## Consequences

- Untouched formatting, comments and key quoting are preserved exactly.
- A replaced value is re-rendered (its original formatting is not kept),
  which is the expected behaviour for an edit.
- Paths are sequences of object keys and array indices; a path that does not
  resolve throws a `JSON5Error`.
- Edits are validated against the parsed tree at mutation time; `write()`
  only applies them.
