import Foundation

/// The interpreted value of a JSON5 number literal.
///
/// Finite numbers are kept as an exact `Decimal` so no precision is lost;
/// `Infinity`, `-Infinity` and `NaN` are represented directly.
enum NumberValue: Equatable, Sendable {
    case finite(Decimal, isInteger: Bool)
    case infinite(negative: Bool)
    case nan

    /// Interpret a number's source text. Returns `nil` if the text is not a
    /// valid JSON5 number literal.
    static func interpret(_ text: String) -> NumberValue? {
        // Special values.
        if text == "Infinity" { return .infinite(negative: false) }
        if text == "-Infinity" { return .infinite(negative: true) }
        if text == "NaN" { return .nan }

        var chars = Array(text)
        var negative = false
        if !chars.isEmpty, chars[0] == "+" || chars[0] == "-" {
            negative = chars[0] == "-"
            chars.removeFirst()
        }
        guard !chars.isEmpty else { return nil }

        // Radix prefixes.
        if chars.count >= 2, chars[0] == "0",
           chars[1] == "x" || chars[1] == "X" {
            return radixValue(
                digits: String(chars[2...]), radix: 16, negative: negative)
        }
        if chars.count >= 2, chars[0] == "0",
           chars[1] == "o" || chars[1] == "O" {
            return radixValue(
                digits: String(chars[2...]), radix: 8, negative: negative)
        }
        if chars.count >= 2, chars[0] == "0",
           chars[1] == "b" || chars[1] == "B" {
            return radixValue(
                digits: String(chars[2...]), radix: 2, negative: negative)
        }

        // Decimal number: [digits][.digits][e[+-]digits].
        return interpretDecimal(chars, negative: negative)
    }

    /// Parse a digit string in the given radix as an exact integer.
    private static func radixValue(
        digits: String, radix: Int, negative: Bool
    ) -> NumberValue? {
        guard !digits.isEmpty else { return nil }
        var value = Decimal(0)
        for ch in digits {
            let digit = digitValue(ch, radix: radix)
            guard let d = digit else { return nil }
            value = value * Decimal(radix) + Decimal(d)
        }
        if negative { value = -value }
        return .finite(value, isInteger: true)
    }

    /// Parse a decimal number (no radix prefix) into an exact value.
    private static func interpretDecimal(
        _ chars: [Character], negative: Bool
    ) -> NumberValue? {
        var integerPart = ""
        var fractionalPart = ""
        var exponentDigits = ""
        var exponentNegative = false
        var i = 0
        var seenDigit = false
        var seenDot = false
        var seenExponent = false

        while i < chars.count {
            let ch = chars[i]
            if ch.isASCII, ch.isNumber {
                if seenExponent {
                    exponentDigits.append(ch)
                } else if seenDot {
                    fractionalPart.append(ch)
                } else {
                    integerPart.append(ch)
                }
                seenDigit = true
            } else if ch == "." && !seenDot && !seenExponent {
                seenDot = true
            } else if (ch == "e" || ch == "E") && !seenExponent && seenDigit {
                seenExponent = true
            } else if seenExponent && (ch == "+" || ch == "-") {
                if ch == "-" { exponentNegative = true }
            } else {
                return nil
            }
            i += 1
        }
        guard seenDigit else { return nil }
        // An exponent marker must be followed by at least one digit.
        if seenExponent, exponentDigits.isEmpty { return nil }

        // The significand is integerPart + fractionalPart.
        let significand = integerPart + fractionalPart
        guard let sig = Decimal(string: significand) else { return nil }
        // Net power of ten: the signed exponent minus the number of
        // fractional digits.
        let exponent = Int(exponentDigits) ?? 0
        let signedExponent = exponentNegative ? -exponent : exponent
        let power = signedExponent - fractionalPart.count
        var value = sig
        if power >= 0 {
            for _ in 0..<power { value *= 10 }
        } else {
            for _ in 0..<(-power) { value /= 10 }
        }
        if negative { value = -value }
        // An integer is a value with no fractional part: either a
        // non-negative net power of ten, or a significand whose trailing
        // digits are all zero (e.g. `100.0`, `10e-1`).
        let isInteger: Bool
        if power >= 0 {
            isInteger = true
        } else {
            let needed = -power
            let allZero = significand.allSatisfy { $0 == "0" }
            isInteger = allZero
                || (significand.count >= needed
                    && significand.suffix(needed).allSatisfy { $0 == "0" })
        }
        return .finite(value, isInteger: isInteger)
    }

    /// The numeric value of a digit character in the given radix, or `nil`.
    private static func digitValue(_ ch: Character, radix: Int) -> Int? {
        if ch.isASCII, ch.isNumber {
            let d = Int(String(ch)) ?? 0
            return d < radix ? d : nil
        }
        if radix > 10 {
            switch ch.lowercased() {
            case "a": return 10
            case "b": return 11
            case "c": return 12
            case "d": return 13
            case "e": return 14
            case "f": return 15
            default: return nil
            }
        }
        return nil
    }
}
