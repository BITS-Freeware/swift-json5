import Foundation

/// Encodes `Encodable` values as JSON5 (or strict JSON).
///
/// Mirrors Foundation's `JSONEncoder` API: the same `Date`, `Data`, key and
/// non-conforming-float strategies, plus JSON5 writer options. Encoding builds
/// a `Value` tree and serializes it with `Writer`, so output round-trips
/// through the parser exactly.
public final class JSON5Encoder {
    // MARK: Strategies (mirroring Foundation's JSONEncoder)

    /// How `Date` values are encoded.
    public enum DateEncodingStrategy {
        /// Encode dates using `Date`'s default `Encodable` conformance
        /// (seconds since the reference date, 2001-01-01).
        case deferredToDate
        /// Encode dates as a `Double` of seconds since 1970-01-01 00:00:00 UTC.
        case secondsSince1970
        /// Encode dates as an `Int` of milliseconds since 1970-01-01 00:00:00 UTC.
        case millisecondsSince1970
        /// Encode dates as an ISO-8601 formatted `String`.
        case iso8601
        /// Encode dates as a `String` using the given formatter.
        case formatted(DateFormatter)
        /// Encode dates using the given closure.
        case custom((Date) throws -> Encodable)
    }

    /// How `Data` values are encoded.
    public enum DataEncodingStrategy {
        /// Encode data as a base64 `String`.
        case base64
        /// Encode data using the given closure.
        case custom((Data) throws -> Encodable)
    }

    /// How object keys are encoded.
    public enum KeyEncodingStrategy {
        /// Use the keys provided by the encoded values.
        case useDefaultKeys
        /// Convert upper camel case keys to lower snake case.
        case convertToSnakeCase
        /// Convert lower snake case keys to upper camel case.
        case convertFromSnakeCase
        /// Encode keys using the given closure.
        case custom((String) -> String)
    }

    /// How non-finite `Float`/`Double` values are encoded.
    public enum NonConformingFloatEncodingStrategy {
        /// Throw an error when a non-finite float is encountered.
        case `throw`
        /// Encode non-finite floats as `String`s.
        case convertToString(allowInvalidStrings: Bool)
    }

    // MARK: Configuration

    public var dateEncodingStrategy: DateEncodingStrategy = .deferredToDate
    public var dataEncodingStrategy: DataEncodingStrategy = .base64
    public var keyEncodingStrategy: KeyEncodingStrategy = .useDefaultKeys
    public var nonConformingFloatEncodingStrategy: NonConformingFloatEncodingStrategy = .throw
    /// Writer options for the serialized output.
    public var writerOptions: Writer.Options = Writer.Options()

    public init() {}

    // MARK: Encoding

    /// Encode a value to a JSON5 `String`.
    public func encodeString<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSON5ValueEncoder(encoder: self)
        if let special = value as? _JSON5SpecialEncodable {
            try special.json5Encode(to: encoder)
        } else {
            try value.encode(to: encoder)
        }
        let value = try encoder.rootValue()
        return try Writer(options: writerOptions).write(value)
    }

    /// Encode a value to a JSON5 `Data` (UTF-8). Mirrors Foundation's
    /// `JSONEncoder.encode(_:)`.
    public func encode<T: Encodable>(_ value: T) throws -> Data {
        let string: String = try encodeString(value)
        return Data(string.utf8)
    }
}

// MARK: - Value encoder

internal final class JSON5ValueEncoder: Encoder {
    let encoder: JSON5Encoder
    let storage: ValueStorage
    var codingPath: [CodingKey]
    var codingKey: CodingKey?
    var userInfo: [CodingUserInfoKey: Any] = [:]

    init(encoder: JSON5Encoder, codingPath: [CodingKey] = [], codingKey: CodingKey? = nil) {
        self.encoder = encoder
        self.storage = ValueStorage()
        self.codingPath = codingPath
        self.codingKey = codingKey
    }

    /// The completed root value. Valid only after `encode(to:)` has run.
    func rootValue() throws -> Value {
        return try storage.rootValue()
    }

    func container<Key: CodingKey>(keyedBy: Key.Type) -> KeyedEncodingContainer<Key> {
        return KeyedEncodingContainer(JSON5KeyedEncodingContainer<Key>(encoder: self))
    }

    func unkeyedContainer() -> UnkeyedEncodingContainer {
        return JSON5UnkeyedEncodingContainer(encoder: self)
    }

    func singleValueContainer() -> SingleValueEncodingContainer {
        return JSON5SingleValueEncodingContainer(encoder: self)
    }

    /// Store a scalar value at this encoder's level.
    func storeValue(_ value: Value) {
        storage.setScalar(value)
    }

    /// Encode a value into a child encoder (special-casing `Date`, `Data` and
    /// `UUID`) and return the resulting `Value`.
    func encodeValue<T: Encodable>(_ value: T, codingPath: [CodingKey], codingKey: CodingKey?) throws -> Value {
        let child = JSON5ValueEncoder(encoder: encoder, codingPath: codingPath, codingKey: codingKey)
        if let special = value as? _JSON5SpecialEncodable {
            try special.json5Encode(to: child)
        } else {
            try value.encode(to: child)
        }
        return try child.rootValue()
    }
}
