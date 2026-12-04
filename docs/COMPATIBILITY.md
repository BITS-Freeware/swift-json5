# JSON5 / strict-JSON compatibility

JSONTestSuite's `test_parsing/n_*.json` cases are inputs that **strict JSON must
reject**. Our parser accepts them because each one is **valid JSON5**. This file
records, for every such case, the JSON5 feature that makes it valid, so the
conformance harness can report them as expected failures of the strict-JSON
expectation (see `Tests/JSON5Tests/ExpectedFailures.swift`).

A case must never be listed in `ExpectedFailures` without a reason recorded
here. If a future change makes the parser reject one of these, remove it from
both `ExpectedFailures.mustReject` and this file.

## Number syntax

JSON5 extends JSON's number grammar. The cases below are rejected by strict
JSON but accepted by JSON5.

| Case | Input | JSON5 feature |
| --- | --- | --- |
| `n_number_+1.json` | `[+1]` | explicit `+` sign on a number |
| `n_number_-2..json` | `[-2.]` | trailing decimal point (`2.`) |
| `n_number_.2e-3.json` | `[.2e-3]` | leading decimal point (`.2`) |
| `n_number_0.e1.json` | `[0.e1]` | trailing decimal point |
| `n_number_2.e+3.json` | `[2.e+3]` | trailing decimal point |
| `n_number_2.e-3.json` | `[2.e-3]` | trailing decimal point |
| `n_number_2.e3.json` | `[2.e3]` | trailing decimal point |
| `n_number_neg_real_without_int_part.json` | `[-.123]` | leading decimal point, negative |
| `n_number_real_without_fractional_part.json` | `[1.]` | trailing decimal point |
| `n_number_starting_with_dot.json` | `[.123]` | leading decimal point |
| `n_number_hex_1_digit.json` | `[0x1]` | hexadecimal number |
| `n_number_hex_2_digits.json` | `[0x42]` | hexadecimal number |
| `n_number_NaN.json` | `[NaN]` | `NaN` literal |
| `n_number_infinity.json` | `[Infinity]` | `Infinity` literal |
| `n_number_minus_infinity.json` | `[-Infinity]` | `-Infinity` literal |

## Strings and object keys

JSON5 allows single-quoted strings and unquoted (identifier) keys.

| Case | Input | JSON5 feature |
| --- | --- | --- |
| `n_object_key_with_single_quotes.json` | `{key: 'value'}` | unquoted key + single-quoted value |
| `n_object_single_quote.json` | `{'a':0}` | single-quoted key |
| `n_string_single_quote.json` | `['single quote']` | single-quoted string |
| `n_object_unquoted_key.json` | `{a: "b"}` | unquoted (identifier) key |
| `n_object_repeated_null_null.json` | `{null:null,null:null}` | unquoted key (`null` as an identifier) |

## Trailing commas

JSON5 allows a trailing comma in arrays and objects.

| Case | Input | JSON5 feature |
| --- | --- | --- |
| `n_array_extra_comma.json` | `["",]` | trailing comma in array |
| `n_array_number_and_comma.json` | `[1,]` | trailing comma in array |
| `n_object_trailing_comma.json` | `{"a": "b",}` | trailing comma in object |

## Comments

JSON5 allows `//` and `/* */` comments.

| Case | Input | JSON5 feature |
| --- | --- | --- |
| `n_structure_object_with_comment.json` | `{"a":/*comment*/"b"}` | block comment |
| `n_object_trailing_comment.json` | `{"a":"b"}/**/` | trailing block comment |
| `n_object_trailing_comment_slash_open.json` | `{"a":"b"}//` | trailing `//` line comment |

## Whitespace

JSON5 treats form feed as whitespace; strict JSON does not.

| Case | Input | JSON5 feature |
| --- | --- | --- |
| `n_structure_whitespace_formfeed.json` | `[\f]` | form feed (U+000C) as whitespace |
