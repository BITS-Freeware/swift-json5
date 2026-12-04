import Foundation

// MARK: - Keyed decoding container

internal final class JSON5KeyedDecodingContainer<K: CodingKey>: KeyedDecodingContainerProtocol {
    let decoder: JSON5ValueDecoder
    let entries: [ObjectEntry]
    /// The transformed key -> value map, in document order.
    private let map: [(key: String, value: Value)]

    init(decoder: JSON5ValueDecoder, entries: [ObjectEntry]) {
        self.decoder = decoder
        self.entries = entries
        var map: [(key: String, value: Value)] = []
        for entry in entries {
            let key = Self.transformKey(entry.key, strategy: decoder.decoder.keyDecodingStrategy)
            map.append((key: key, value: entry.value))
        }
        self.map = map
    }

    var codingPath: [CodingKey] { return decoder.codingPath }

    private static func transformKey(_ key: String, strategy: JSON5Decoder.KeyDecodingStrategy) -> String {
        switch strategy {
        case .useDefaultKeys:
            return key
        case .convertFromSnakeCase:
            return JSON5KeyEncodingStrategy.convertFromSnakeCase(key)
        case .convertToSnakeCase:
            return JSON5KeyEncodingStrategy.convertToSnakeCase(key)
        case .custom(let f):
            return f(key)
        }
    }

    var codingKeys: [K] {
        return map.compactMap { K(stringValue: $0.key) }
    }

    var allKeys: [K] {
        return map.compactMap { K(stringValue: $0.key) }
    }

    func contains(_ key: K) -> Bool {
        return map.contains { $0.key == key.stringValue }
    }

    func decodeNil(forKey key: K) throws -> Bool {
        guard let value = value(forKey: key) else { return true }
        guard case .null = value else { return false }
        return true
    }

    private func value(forKey key: K) -> Value? {
        return map.first { $0.key == key.stringValue }?.value
    }

    private func childDecoder(for value: Value, key: K) -> JSON5ValueDecoder {
        return JSON5ValueDecoder(
            decoder: decoder.decoder,
            value: value,
            codingPath: decoder.codingPath + [key],
            codingKey: key
        )
    }

    func decode(_ type: Bool.Type, forKey key: K) throws -> Bool {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(Bool.self, .null, decoder.codingPath + [key])
        }
        return try decoder.decoder.decodeBool(value, codingPath: decoder.codingPath + [key])
    }

    func decode(_ type: String.Type, forKey key: K) throws -> String {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(String.self, .null, decoder.codingPath + [key])
        }
        return try decoder.decoder.decodeString(value, codingPath: decoder.codingPath + [key])
    }

    func decode(_ type: Double.Type, forKey key: K) throws -> Double {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(Double.self, .null, decoder.codingPath + [key])
        }
        return try decoder.decoder.decodeDouble(value, codingPath: decoder.codingPath + [key])
    }

    func decode(_ type: Float.Type, forKey key: K) throws -> Float {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(Float.self, .null, decoder.codingPath + [key])
        }
        return try decoder.decoder.decodeFloat(value, codingPath: decoder.codingPath + [key])
    }

    func decode(_ type: Int.Type, forKey key: K) throws -> Int {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(Int.self, .null, decoder.codingPath + [key])
        }
        return try decoder.decoder.decodeInt(value, codingPath: decoder.codingPath + [key])
    }

    func decode(_ type: Int8.Type, forKey key: K) throws -> Int8 {
        return try decodeFixedWidth(type, forKey: key, lower: Decimal(Int8.min), upper: Decimal(Int8.max), signed: true)
    }

    func decode(_ type: Int16.Type, forKey key: K) throws -> Int16 {
        return try decodeFixedWidth(type, forKey: key, lower: Decimal(Int16.min), upper: Decimal(Int16.max), signed: true)
    }

    func decode(_ type: Int32.Type, forKey key: K) throws -> Int32 {
        return try decodeFixedWidth(type, forKey: key, lower: Decimal(Int32.min), upper: Decimal(Int32.max), signed: true)
    }

    func decode(_ type: Int64.Type, forKey key: K) throws -> Int64 {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(Int64.self, .null, decoder.codingPath + [key])
        }
        return try decoder.decoder.decodeInt64(value, codingPath: decoder.codingPath + [key])
    }

    func decode(_ type: UInt.Type, forKey key: K) throws -> UInt {
        return try decodeFixedWidth(type, forKey: key, lower: Decimal(UInt.min), upper: Decimal(UInt.max), signed: false)
    }

    func decode(_ type: UInt8.Type, forKey key: K) throws -> UInt8 {
        return try decodeFixedWidth(type, forKey: key, lower: Decimal(UInt8.min), upper: Decimal(UInt8.max), signed: false)
    }

    func decode(_ type: UInt16.Type, forKey key: K) throws -> UInt16 {
        return try decodeFixedWidth(type, forKey: key, lower: Decimal(UInt16.min), upper: Decimal(UInt16.max), signed: false)
    }

    func decode(_ type: UInt32.Type, forKey key: K) throws -> UInt32 {
        return try decodeFixedWidth(type, forKey: key, lower: Decimal(UInt32.min), upper: Decimal(UInt32.max), signed: false)
    }

    func decode(_ type: UInt64.Type, forKey key: K) throws -> UInt64 {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(UInt64.self, .null, decoder.codingPath + [key])
        }
        guard case .number(let text) = value,
              let nv = NumberValue.interpret(text),
              case .finite(let d, let isInt) = nv,
              isInt,
              d >= 0, d <= Decimal(UInt64.max)
        else {
            throw decoder.decoder.typeMismatch(UInt64.self, value, decoder.codingPath + [key])
        }
        return NSDecimalNumber(decimal: d).uint64Value
    }

    private func decodeFixedWidth<T: FixedWidthInteger>(
        _ type: T.Type, forKey key: K, lower: Decimal, upper: Decimal, signed: Bool
    ) throws -> T {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(T.self, .null, decoder.codingPath + [key])
        }
        guard case .number(let text) = value,
              let nv = NumberValue.interpret(text),
              case .finite(let d, let isInt) = nv,
              isInt,
              d >= lower, d <= upper
        else {
            throw decoder.decoder.typeMismatch(T.self, value, decoder.codingPath + [key])
        }
        let ns = NSDecimalNumber(decimal: d)
        let result: T
        if signed {
            guard let v = T(exactly: ns.int64Value) else {
                throw decoder.decoder.typeMismatch(T.self, value, decoder.codingPath + [key])
            }
            result = v
        } else {
            guard let v = T(exactly: ns.uint64Value) else {
                throw decoder.decoder.typeMismatch(T.self, value, decoder.codingPath + [key])
            }
            result = v
        }
        return result
    }

    func decode<T: Decodable>(_ type: T.Type, forKey key: K) throws -> T {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(T.self, .null, decoder.codingPath + [key])
        }
        let child = childDecoder(for: value, key: key)
        if let special = T.self as? _JSON5SpecialDecodable.Type {
            return try special.json5Decode(from: child) as! T
        }
        return try T(from: child)
    }

    func superDecoder() throws -> Decoder {
        return decoder
    }

    func nestedContainer<NestedKey: CodingKey>(
        keyedBy type: NestedKey.Type, forKey key: K
    ) throws -> KeyedDecodingContainer<NestedKey> {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(
                KeyedDecodingContainer<NestedKey>.self, .null, decoder.codingPath + [key]
            )
        }
        let child = childDecoder(for: value, key: key)
        return try child.container(keyedBy: type)
    }

    func nestedUnkeyedContainer(forKey key: K) throws -> UnkeyedDecodingContainer {
        guard let value = value(forKey: key) else {
            throw decoder.decoder.typeMismatch(
                UnkeyedDecodingContainer.self, .null, decoder.codingPath + [key]
            )
        }
        let child = childDecoder(for: value, key: key)
        return try child.unkeyedContainer()
    }

    func superDecoder(forKey key: K) throws -> Decoder {
        return childDecoder(for: .null, key: key)
    }
}

// MARK: - Unkeyed decoding container

internal final class JSON5UnkeyedDecodingContainer: UnkeyedDecodingContainer {
    let decoder: JSON5ValueDecoder
    let values: [Value]
    private var index = 0

    init(decoder: JSON5ValueDecoder, values: [Value]) {
        self.decoder = decoder
        self.values = values
    }

    var codingPath: [CodingKey] { return decoder.codingPath }

    var count: Int? { return values.count }
    var isAtEnd: Bool { return index >= values.count }
    var currentIndex: Int { return index }

    private func nextValue() throws -> Value {
        guard index < values.count else {
            throw JSON5Error(
                message: "unkeyed container is at end",
                offset: 0, line: 1, column: 1
            )
        }
        let value = values[index]
        index += 1
        return value
    }

    private func childDecoder(for value: Value) -> JSON5ValueDecoder {
        return JSON5ValueDecoder(
            decoder: decoder.decoder,
            value: value,
            codingPath: decoder.codingPath + [AnyCodingKey(intValue: index - 1)],
            codingKey: nil
        )
    }

    func decodeNil() throws -> Bool {
        let value = try nextValue()
        guard case .null = value else { return false }
        return true
    }

    func decode(_ type: Bool.Type) throws -> Bool {
        let value = try nextValue()
        return try decoder.decoder.decodeBool(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: String.Type) throws -> String {
        let value = try nextValue()
        return try decoder.decoder.decodeString(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: Double.Type) throws -> Double {
        let value = try nextValue()
        return try decoder.decoder.decodeDouble(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: Float.Type) throws -> Float {
        let value = try nextValue()
        return try decoder.decoder.decodeFloat(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: Int.Type) throws -> Int {
        let value = try nextValue()
        return try decoder.decoder.decodeInt(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: Int8.Type) throws -> Int8 {
        return try decodeFixedWidth(type, lower: Decimal(Int8.min), upper: Decimal(Int8.max), signed: true)
    }

    func decode(_ type: Int16.Type) throws -> Int16 {
        return try decodeFixedWidth(type, lower: Decimal(Int16.min), upper: Decimal(Int16.max), signed: true)
    }

    func decode(_ type: Int32.Type) throws -> Int32 {
        return try decodeFixedWidth(type, lower: Decimal(Int32.min), upper: Decimal(Int32.max), signed: true)
    }

    func decode(_ type: Int64.Type) throws -> Int64 {
        let value = try nextValue()
        return try decoder.decoder.decodeInt64(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: UInt.Type) throws -> UInt {
        return try decodeFixedWidth(type, lower: Decimal(UInt.min), upper: Decimal(UInt.max), signed: false)
    }

    func decode(_ type: UInt8.Type) throws -> UInt8 {
        return try decodeFixedWidth(type, lower: Decimal(UInt8.min), upper: Decimal(UInt8.max), signed: false)
    }

    func decode(_ type: UInt16.Type) throws -> UInt16 {
        return try decodeFixedWidth(type, lower: Decimal(UInt16.min), upper: Decimal(UInt16.max), signed: false)
    }

    func decode(_ type: UInt32.Type) throws -> UInt32 {
        return try decodeFixedWidth(type, lower: Decimal(UInt32.min), upper: Decimal(UInt32.max), signed: false)
    }

    func decode(_ type: UInt64.Type) throws -> UInt64 {
        let value = try nextValue()
        guard case .number(let text) = value,
              let nv = NumberValue.interpret(text),
              case .finite(let d, let isInt) = nv,
              isInt,
              d >= 0, d <= Decimal(UInt64.max)
        else {
            throw decoder.decoder.typeMismatch(UInt64.self, value, decoder.codingPath)
        }
        return NSDecimalNumber(decimal: d).uint64Value
    }

    private func decodeFixedWidth<T: FixedWidthInteger>(
        _ type: T.Type, lower: Decimal, upper: Decimal, signed: Bool
    ) throws -> T {
        let value = try nextValue()
        guard case .number(let text) = value,
              let nv = NumberValue.interpret(text),
              case .finite(let d, let isInt) = nv,
              isInt,
              d >= lower, d <= upper
        else {
            throw decoder.decoder.typeMismatch(T.self, value, decoder.codingPath)
        }
        let ns = NSDecimalNumber(decimal: d)
        let result: T
        if signed {
            guard let v = T(exactly: ns.int64Value) else {
                throw decoder.decoder.typeMismatch(T.self, value, decoder.codingPath)
            }
            result = v
        } else {
            guard let v = T(exactly: ns.uint64Value) else {
                throw decoder.decoder.typeMismatch(T.self, value, decoder.codingPath)
            }
            result = v
        }
        return result
    }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        let value = try nextValue()
        let child = childDecoder(for: value)
        if let special = T.self as? _JSON5SpecialDecodable.Type {
            return try special.json5Decode(from: child) as! T
        }
        return try T(from: child)
    }

    func superDecoder() throws -> Decoder {
        return decoder
    }

    func nestedContainer<NestedKey: CodingKey>(
        keyedBy type: NestedKey.Type
    ) throws -> KeyedDecodingContainer<NestedKey> {
        let value = try nextValue()
        let child = childDecoder(for: value)
        return try child.container(keyedBy: type)
    }

    func nestedUnkeyedContainer() throws -> UnkeyedDecodingContainer {
        let value = try nextValue()
        let child = childDecoder(for: value)
        return try child.unkeyedContainer()
    }
}

// MARK: - Single-value decoding container

internal final class JSON5SingleValueDecodingContainer: SingleValueDecodingContainer {
    let decoder: JSON5ValueDecoder
    let value: Value

    var codingPath: [CodingKey] { return decoder.codingPath }

    init(decoder: JSON5ValueDecoder, value: Value) {
        self.decoder = decoder
        self.value = value
    }

    func decodeNil() -> Bool {
        guard case .null = value else { return false }
        return true
    }

    func decode(_ type: Bool.Type) throws -> Bool {
        return try decoder.decoder.decodeBool(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: String.Type) throws -> String {
        return try decoder.decoder.decodeString(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: Double.Type) throws -> Double {
        return try decoder.decoder.decodeDouble(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: Float.Type) throws -> Float {
        return try decoder.decoder.decodeFloat(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: Int.Type) throws -> Int {
        return try decoder.decoder.decodeInt(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: Int8.Type) throws -> Int8 {
        return try decodeFixedWidth(type, lower: Decimal(Int8.min), upper: Decimal(Int8.max), signed: true)
    }

    func decode(_ type: Int16.Type) throws -> Int16 {
        return try decodeFixedWidth(type, lower: Decimal(Int16.min), upper: Decimal(Int16.max), signed: true)
    }

    func decode(_ type: Int32.Type) throws -> Int32 {
        return try decodeFixedWidth(type, lower: Decimal(Int32.min), upper: Decimal(Int32.max), signed: true)
    }

    func decode(_ type: Int64.Type) throws -> Int64 {
        return try decoder.decoder.decodeInt64(value, codingPath: decoder.codingPath)
    }

    func decode(_ type: UInt.Type) throws -> UInt {
        return try decodeFixedWidth(type, lower: Decimal(UInt.min), upper: Decimal(UInt.max), signed: false)
    }

    func decode(_ type: UInt8.Type) throws -> UInt8 {
        return try decodeFixedWidth(type, lower: Decimal(UInt8.min), upper: Decimal(UInt8.max), signed: false)
    }

    func decode(_ type: UInt16.Type) throws -> UInt16 {
        return try decodeFixedWidth(type, lower: Decimal(UInt16.min), upper: Decimal(UInt16.max), signed: false)
    }

    func decode(_ type: UInt32.Type) throws -> UInt32 {
        return try decodeFixedWidth(type, lower: Decimal(UInt32.min), upper: Decimal(UInt32.max), signed: false)
    }

    func decode(_ type: UInt64.Type) throws -> UInt64 {
        guard case .number(let text) = value,
              let nv = NumberValue.interpret(text),
              case .finite(let d, let isInt) = nv,
              isInt,
              d >= 0, d <= Decimal(UInt64.max)
        else {
            throw decoder.decoder.typeMismatch(UInt64.self, value, decoder.codingPath)
        }
        return NSDecimalNumber(decimal: d).uint64Value
    }

    private func decodeFixedWidth<T: FixedWidthInteger>(
        _ type: T.Type, lower: Decimal, upper: Decimal, signed: Bool
    ) throws -> T {
        guard case .number(let text) = value,
              let nv = NumberValue.interpret(text),
              case .finite(let d, let isInt) = nv,
              isInt,
              d >= lower, d <= upper
        else {
            throw decoder.decoder.typeMismatch(T.self, value, decoder.codingPath)
        }
        let ns = NSDecimalNumber(decimal: d)
        let result: T
        if signed {
            guard let v = T(exactly: ns.int64Value) else {
                throw decoder.decoder.typeMismatch(T.self, value, decoder.codingPath)
            }
            result = v
        } else {
            guard let v = T(exactly: ns.uint64Value) else {
                throw decoder.decoder.typeMismatch(T.self, value, decoder.codingPath)
            }
            result = v
        }
        return result
    }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        if let special = T.self as? _JSON5SpecialDecodable.Type {
            return try special.json5Decode(from: decoder) as! T
        }
        return try T(from: decoder)
    }

    func superDecoder() throws -> Decoder {
        return decoder
    }
}

// MARK: - Any coding key

internal struct AnyCodingKey: CodingKey {
    let index: Int
    var stringValue: String { return "\(index)" }
    var intValue: Int? { return index }
    init(stringValue: String) { self.index = Int(stringValue) ?? 0 }
    init(intValue: Int) { self.index = intValue }
}
