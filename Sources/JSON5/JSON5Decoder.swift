import Foundation

/// Decodes JSON5 (or strict JSON) into `Decodable` values.
///
/// Mirrors Foundation's `JSONDecoder` API: the same `Date`, `Data`, key and
/// non-conforming-float strategies. Decoding parses the text into a `Value`
/// tree and reads it back, so it accepts exactly what the parser accepts.
public final class JSON5Decoder {
    // MARK: Strategies (mirroring Foundation's JSONDecoder)

    /// How `Date` values are decoded.
    public enum DateDecodingStrategy {
        /// Decode dates from a `Double` of seconds since the reference date
        /// (2001-01-01), using `Date`'s default `Decodable` conformance.
        case deferredToDate
        /// Decode dates from a `Double` of seconds since 1970-01-01 00:00:00 UTC.
        case secondsSince1970
        /// Decode dates from an `Int` of milliseconds since 1970-01-01 00:00:00 UTC.
        case millisecondsSince1970
        /// Decode dates from an ISO-8601 formatted `String`.
        case iso8601
        /// Decode dates from a `String` using the given formatter.
        case formatted(DateFormatter)
        /// Decode dates using the given closure.
        case custom((Double) throws -> Date)
    }

    /// How `Data` values are decoded.
    public enum DataDecodingStrategy {
        /// Decode data from a base64 `String`.
        case base64
        /// Decode data using the given closure.
        case custom((Data) throws -> Data)
    }

    /// How object keys are decoded.
    public enum KeyDecodingStrategy {
        /// Use the keys provided by the decoded values.
        case useDefaultKeys
        /// Convert lower snake case keys to upper camel case.
        case convertFromSnakeCase
        /// Convert upper camel case keys to lower snake case.
        case convertToSnakeCase
        /// Decode keys using the given closure.
        case custom((String) -> String)
    }

    /// How non-finite `Float`/`Double` values are decoded.
    public enum NonConformingFloatDecodingStrategy {
        /// Throw an error when a non-finite float is encountered.
        case `throw`
        /// Decode non-finite floats from `String`s.
        case convertString(
            positiveInfinity: String,
            negativeInfinity: String,
            nan: String
        )
    }

    // MARK: Configuration

    public var dateDecodingStrategy: DateDecodingStrategy = .deferredToDate
    public var dataDecodingStrategy: DataDecodingStrategy = .base64
    public var keyDecodingStrategy: KeyDecodingStrategy = .useDefaultKeys
    public var nonConformingFloatDecodingStrategy: NonConformingFloatDecodingStrategy = .throw

    public init() {}

    // MARK: Decoding

    /// Decode a value from a JSON5 `String`.
    public func decode<T: Decodable>(_ type: T.Type, from string: String) throws -> T {
        let value = try Parser().parse(string)
        let decoder = JSON5ValueDecoder(decoder: self, value: value, codingPath: [], codingKey: nil)
        if let special = T.self as? _JSON5SpecialDecodable.Type {
            return try special.json5Decode(from: decoder) as! T
        }
        return try T(from: decoder)
    }

    /// Decode a value from a JSON5 `Data` (UTF-8). Mirrors Foundation's
    /// `JSONDecoder.decode(_:from:)`.
    public func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        guard let string = String(data: data, encoding: .utf8) else {
            throw JSON5Error(
                message: "top-level type not compatible with UTF-8",
                offset: 0, line: 1, column: 1
            )
        }
        return try decode(type, from: string)
    }

    // MARK: Special-type decoding

    /// Decode a `Date` from a `Value` using the configured strategy.
    func decodeDate(_ value: Value, codingPath: [CodingKey]) throws -> Date {
        switch dateDecodingStrategy {
        case .deferredToDate:
            // Use Date's default Decodable conformance (seconds since the
            // reference date).
            let child = JSON5ValueDecoder(
                decoder: self, value: value, codingPath: codingPath, codingKey: nil
            )
            return try Date(from: child)
        case .secondsSince1970:
            let seconds = try decodeDouble(value, codingPath: codingPath)
            return Date(timeIntervalSince1970: seconds)
        case .millisecondsSince1970:
            let millis = try decodeInt64(value, codingPath: codingPath)
            return Date(timeIntervalSince1970: TimeInterval(millis) / 1000)
        case .iso8601:
            let text = try decodeString(value, codingPath: codingPath)
            let formatter = ISO8601DateFormatter()
            guard let date = formatter.date(from: text) else {
                throw JSON5Error(
                    message: "cannot decode ISO-8601 date from \(text)",
                    offset: 0, line: 1, column: 1
                )
            }
            return date
        case .formatted(let formatter):
            let text = try decodeString(value, codingPath: codingPath)
            guard let date = formatter.date(from: text) else {
                throw JSON5Error(
                    message: "cannot decode formatted date from \(text)",
                    offset: 0, line: 1, column: 1
                )
            }
            return date
        case .custom(let closure):
            let seconds = try decodeDouble(value, codingPath: codingPath)
            return try closure(seconds)
        }
    }

    /// Decode `Data` from a `Value` using the configured strategy.
    func decodeData(_ value: Value, codingPath: [CodingKey]) throws -> Data {
        switch dataDecodingStrategy {
        case .base64:
            let text = try decodeString(value, codingPath: codingPath)
            guard let data = Data(base64Encoded: text) else {
                throw JSON5Error(
                    message: "cannot decode base64 data from \(text)",
                    offset: 0, line: 1, column: 1
                )
            }
            return data
        case .custom(let closure):
            let data = try decodeDataBase64(value, codingPath: codingPath)
            return try closure(data)
        }
    }

    private func decodeDataBase64(_ value: Value, codingPath: [CodingKey]) throws -> Data {
        let text = try decodeString(value, codingPath: codingPath)
        guard let data = Data(base64Encoded: text) else {
            throw JSON5Error(
                message: "cannot decode base64 data from \(text)",
                offset: 0, line: 1, column: 1
            )
        }
        return data
    }

    // MARK: Scalar decoding

    func decodeString(_ value: Value, codingPath: [CodingKey]) throws -> String {
        guard case .string(let s) = value else {
            throw typeMismatch(String.self, value, codingPath)
        }
        return s
    }

    func decodeBool(_ value: Value, codingPath: [CodingKey]) throws -> Bool {
        guard case .bool(let b) = value else {
            throw typeMismatch(Bool.self, value, codingPath)
        }
        return b
    }

    func decodeDouble(_ value: Value, codingPath: [CodingKey]) throws -> Double {
        guard case .number(let text) = value else {
            // A non-finite float encoded as a string.
            if case .string(let s) = value,
               let d = decodeNonFiniteString(s, codingPath: codingPath) {
                return d
            }
            throw typeMismatch(Double.self, value, codingPath)
        }
        return try decodeNumber(text, codingPath: codingPath)
    }

    func decodeFloat(_ value: Value, codingPath: [CodingKey]) throws -> Float {
        guard case .number(let text) = value else {
            if case .string(let s) = value,
               let d = decodeNonFiniteString(s, codingPath: codingPath) {
                return Float(d)
            }
            throw typeMismatch(Float.self, value, codingPath)
        }
        return Float(try decodeNumber(text, codingPath: codingPath))
    }

    func decodeInt64(_ value: Value, codingPath: [CodingKey]) throws -> Int64 {
        guard case .number(let text) = value,
              let nv = NumberValue.interpret(text),
              case .finite(let d, let isInt) = nv,
              isInt,
              d >= Decimal(Int64.min), d <= Decimal(Int64.max)
        else {
            throw typeMismatch(Int64.self, value, codingPath)
        }
        return NSDecimalNumber(decimal: d).int64Value
    }

    func decodeInt(_ value: Value, codingPath: [CodingKey]) throws -> Int {
        let v = try decodeInt64(value, codingPath: codingPath)
        guard let result = Int(exactly: v) else {
            throw typeMismatch(Int.self, value, codingPath)
        }
        return result
    }

    /// Decode a number's source text into a `Double`, honoring the
    /// non-conforming-float strategy.
    func decodeNumber(_ text: String, codingPath: [CodingKey]) throws -> Double {
        guard let nv = NumberValue.interpret(text) else {
            throw JSON5Error(
                message: "invalid number literal \(text)",
                offset: 0, line: 1, column: 1
            )
        }
        switch nv {
        case .finite(let d, _):
            if d.isNaN {
                return Double(text) ?? .nan
            }
            return NSDecimalNumber(decimal: d).doubleValue
        case .infinite(let negative):
            return try decodeNonFinite(.infinite(negative: negative), codingPath: codingPath)
        case .nan:
            return try decodeNonFinite(.nan, codingPath: codingPath)
        }
    }

    private func decodeNonFinite(
        _ nv: NumberValue, codingPath: [CodingKey]
    ) throws -> Double {
        switch nonConformingFloatDecodingStrategy {
        case .throw:
            throw JSON5Error(
                message: "cannot decode non-finite floating-point value at coding path \(codingPath.map { $0.stringValue })",
                offset: 0, line: 1, column: 1
            )
        case .convertString:
            switch nv {
            case .infinite(false):
                return .infinity
            case .infinite(true):
                return -.infinity
            case .nan:
                return .nan
            case .finite:
                fatalError("decodeNonFinite called with a finite value")
            }
        }
    }

    /// Decode a non-finite float that was encoded as a `String`.
    private func decodeNonFiniteString(
        _ s: String, codingPath: [CodingKey]
    ) -> Double? {
        switch nonConformingFloatDecodingStrategy {
        case .throw:
            return nil
        case .convertString(let pos, let neg, let nan):
            if s == pos { return .infinity }
            if s == neg { return -.infinity }
            if s == nan { return .nan }
            return nil
        }
    }

    func typeMismatch<T>(_ type: T.Type, _ value: Value, _ codingPath: [CodingKey]) -> JSON5Error {
        let description: String
        switch value {
        case .null: description = "null"
        case .bool: description = "boolean"
        case .number: description = "number"
        case .string: description = "string"
        case .array: description = "array"
        case .object: description = "object"
        }
        return JSON5Error(
            message: "type mismatch decoding \(type) from \(description) at coding path \(codingPath.map { $0.stringValue })",
            offset: 0, line: 1, column: 1
        )
    }
}

// MARK: - Value decoder

internal final class JSON5ValueDecoder: Decoder {
    let decoder: JSON5Decoder
    let value: Value
    var codingPath: [CodingKey]
    var codingKey: CodingKey?
    var userInfo: [CodingUserInfoKey: Any] = [:]

    init(
        decoder: JSON5Decoder,
        value: Value,
        codingPath: [CodingKey],
        codingKey: CodingKey?
    ) {
        self.decoder = decoder
        self.value = value
        self.codingPath = codingPath
        self.codingKey = codingKey
    }

    func container<Key: CodingKey>(keyedBy: Key.Type) throws -> KeyedDecodingContainer<Key> {
        guard case .object(let entries) = value else {
            throw decoder.typeMismatch(
                KeyedDecodingContainer<Key>.self, value, codingPath
            )
        }
        return KeyedDecodingContainer(
            JSON5KeyedDecodingContainer<Key>(decoder: self, entries: entries)
        )
    }

    func unkeyedContainer() throws -> UnkeyedDecodingContainer {
        guard case .array(let a) = value else {
            throw decoder.typeMismatch(
                UnkeyedDecodingContainer.self, value, codingPath
            )
        }
        return JSON5UnkeyedDecodingContainer(decoder: self, values: a)
    }

    func singleValueContainer() throws -> SingleValueDecodingContainer {
        return JSON5SingleValueDecodingContainer(decoder: self, value: value)
    }
}
