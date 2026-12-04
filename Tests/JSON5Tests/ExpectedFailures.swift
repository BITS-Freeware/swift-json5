// Generated from the vendored suites; regenerated when they are
// updated from upstream. Every case that the parser cannot yet
// handle is listed here so the conformance harness reports it as
// expected-failing instead of silently skipping it.
//
// M0: the stub parser threw for every input, so every case that
// must parse was listed; every case that must be rejected already
// passed (the stub rejected everything).
// M2: the parser now handles every json5-tests case and every
// JSONTestSuite `y_` case, so `mustParse` is empty. The `mustReject`
// set holds the JSONTestSuite `n_` cases that are invalid as strict
// JSON but valid as JSON5 (comments, trailing commas, unquoted keys,
// single quotes, form feed, `+` sign, hex, Infinity/NaN, leading or
// trailing decimal points, repeated keys). The parser correctly
// accepts them, so they are expected failures of the strict-JSON
// expectation. Each one is documented in docs/COMPATIBILITY.md with
// the JSON5 feature that makes it valid.
// A case must never be listed here without a reason.

enum ExpectedFailures {
    /// Cases that must parse but the parser does not handle yet.
    static let mustParse: Set<String> = [
    ]

    /// Cases that must be rejected but the parser accepts yet.
    ///
    /// These are JSONTestSuite `n_` cases that are invalid as strict
    /// JSON but valid as JSON5. The parser correctly accepts them, so
    /// they are expected failures of the strict-JSON expectation.
    static let mustReject: Set<String> = [
        "JSONTestSuite/test_parsing/n_array_extra_comma.json",
        "JSONTestSuite/test_parsing/n_array_number_and_comma.json",
        "JSONTestSuite/test_parsing/n_number_+1.json",
        "JSONTestSuite/test_parsing/n_number_-2..json",
        "JSONTestSuite/test_parsing/n_number_.2e-3.json",
        "JSONTestSuite/test_parsing/n_number_0.e1.json",
        "JSONTestSuite/test_parsing/n_number_2.e+3.json",
        "JSONTestSuite/test_parsing/n_number_2.e-3.json",
        "JSONTestSuite/test_parsing/n_number_2.e3.json",
        "JSONTestSuite/test_parsing/n_number_NaN.json",
        "JSONTestSuite/test_parsing/n_number_hex_1_digit.json",
        "JSONTestSuite/test_parsing/n_number_hex_2_digits.json",
        "JSONTestSuite/test_parsing/n_number_infinity.json",
        "JSONTestSuite/test_parsing/n_number_minus_infinity.json",
        "JSONTestSuite/test_parsing/n_number_neg_real_without_int_part.json",
        "JSONTestSuite/test_parsing/n_number_real_without_fractional_part.json",
        "JSONTestSuite/test_parsing/n_number_starting_with_dot.json",
        "JSONTestSuite/test_parsing/n_object_key_with_single_quotes.json",
        "JSONTestSuite/test_parsing/n_object_repeated_null_null.json",
        "JSONTestSuite/test_parsing/n_object_single_quote.json",
        "JSONTestSuite/test_parsing/n_object_trailing_comma.json",
        "JSONTestSuite/test_parsing/n_object_trailing_comment.json",
        "JSONTestSuite/test_parsing/n_object_trailing_comment_slash_open.json",
        "JSONTestSuite/test_parsing/n_object_unquoted_key.json",
        "JSONTestSuite/test_parsing/n_string_single_quote.json",
        "JSONTestSuite/test_parsing/n_structure_object_with_comment.json",
        "JSONTestSuite/test_parsing/n_structure_whitespace_formfeed.json",
    ]
}
