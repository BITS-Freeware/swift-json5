import Foundation

/// Helpers for encoding `Float`/`Double` values into `Value` numbers, honoring
/// the encoder's non-conforming-float strategy.
internal enum JSON5Number {
    static func encodeDouble(_ value: Double, strategy: JSON5Encoder.NonConformingFloatEncodingStrategy, codingPath: [CodingKey]) throws -> Value {
        if value.isFinite {
            return .number(String(value))
        }
        return try encodeNonFinite(value, strategy: strategy, codingPath: codingPath)
    }

    static func encodeFloat(_ value: Float, strategy: JSON5Encoder.NonConformingFloatEncodingStrategy, codingPath: [CodingKey]) throws -> Value {
        if value.isFinite {
            return .number(String(value))
        }
        return try encodeNonFinite(value, strategy: strategy, codingPath: codingPath)
    }

    private static func encodeNonFinite<T: BinaryFloatingPoint>(_ value: T, strategy: JSON5Encoder.NonConformingFloatEncodingStrategy, codingPath: [CodingKey]) throws -> Value {
        switch strategy {
        case .throw:
            throw JSON5Error(
                message: "cannot encode non-finite floating-point value \(value) at coding path \(codingPath.map { $0.stringValue })",
                offset: 0, line: 1, column: 1
            )
        case .convertToString(let allowInvalidStrings):
            if !allowInvalidStrings {
                throw JSON5Error(
                    message: "cannot encode non-finite floating-point value \(value) at coding path \(codingPath.map { $0.stringValue })",
                    offset: 0, line: 1, column: 1
                )
            }
            // JSON5's non-finite literals, matching the parser's accepted spellings.
            if value.isNaN {
                return .string("NaN")
            }
            return value < 0 ? .string("-Infinity") : .string("Infinity")
        }
    }
}

/// Helpers for transforming object keys per the encoder's key strategy.
internal enum JSON5KeyEncodingStrategy {
    static func transform(_ key: String, strategy: JSON5Encoder.KeyEncodingStrategy) -> String {
        switch strategy {
        case .useDefaultKeys:
            return key
        case .convertToSnakeCase:
            return convertToSnakeCase(key)
        case .convertFromSnakeCase:
            return convertFromSnakeCase(key)
        case .custom(let f):
            return f(key)
        }
    }

    /// Convert upper camel case to lower snake case, matching Foundation's
    /// `JSONEncoder.KeyEncodingStrategy.convertToSnakeCase`.
    static func convertToSnakeCase(_ key: String) -> String {
        var result = ""
        var previousWasLowercaseOrNumber = false
        for (i, c) in key.enumerated() {
            if i == 0 {
                result.append(c.lowercased())
                continue
            }
            let isLowercase = c.isLowercase
            if isLowercase {
                previousWasLowercaseOrNumber = true
                result.append(c)
            } else {
                if previousWasLowercaseOrNumber {
                    result.append("_")
                }
                previousWasLowercaseOrNumber = false
                result.append(c.lowercased())
            }
        }
        return result
    }

    /// Convert lower snake case to upper camel case, matching Foundation's
    /// `JSONEncoder.KeyEncodingStrategy.convertFromSnakeCase`.
    static func convertFromSnakeCase(_ key: String) -> String {
        var result = ""
        var capitalizeNext = false
        for c in key {
            if c == "_" {
                capitalizeNext = true
            } else if capitalizeNext {
                result.append(c.uppercased())
                capitalizeNext = false
            } else {
                result.append(c.lowercased())
            }
        }
        return result
    }
}
