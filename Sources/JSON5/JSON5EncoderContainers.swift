import Foundation

// MARK: - Storage

/// A stack of value frames owned by one encoder. Nested values use child
/// encoders with their own storages; a parent stores a *pending* reference to
/// a child and resolves it (bottom-up) when its own `rootValue()` is read.
internal final class ValueStorage {
    enum Entry {
        case value(Value)
        case pendingChild(JSON5ValueEncoder)
    }

    struct ObjectEntry {
        let key: String
        let entry: Entry
    }

    enum Frame {
        case scalar(Value)
        case object([ObjectEntry])
        case array([Entry])
    }

    private var frames: [Frame] = []

    func pushObject() { frames.append(.object([])) }
    func pushArray() { frames.append(.array([])) }

    func appendValue(key: String, value: Value) {
        guard case .object(var entries) = frames[frames.count - 1] else { return }
        entries.append(.init(key: key, entry: .value(value)))
        frames[frames.count - 1] = .object(entries)
    }

    func appendPendingChild(key: String, child: JSON5ValueEncoder) {
        guard case .object(var entries) = frames[frames.count - 1] else { return }
        entries.append(.init(key: key, entry: .pendingChild(child)))
        frames[frames.count - 1] = .object(entries)
    }

    func appendValueElement(value: Value) {
        guard case .array(var elements) = frames[frames.count - 1] else { return }
        elements.append(.value(value))
        frames[frames.count - 1] = .array(elements)
    }

    func appendPendingChildElement(child: JSON5ValueEncoder) {
        guard case .array(var elements) = frames[frames.count - 1] else { return }
        elements.append(.pendingChild(child))
        frames[frames.count - 1] = .array(elements)
    }

    func setScalar(_ value: Value) {
        if frames.isEmpty {
            frames.append(.scalar(value))
        } else {
            frames[frames.count - 1] = .scalar(value)
        }
    }

    func rootValue() throws -> Value {
        guard let frame = frames.last else {
            throw JSON5Error(message: "no value was encoded", offset: 0, line: 1, column: 1)
        }
        switch frame {
        case .scalar(let v):
            return v
        case .object(let entries):
            var out: [JSON5.ObjectEntry] = []
            for objectEntry in entries {
                switch objectEntry.entry {
                case .value(let v):
                    out.append(.init(key: objectEntry.key, value: v))
                case .pendingChild(let child):
                    out.append(.init(key: objectEntry.key, value: try child.rootValue()))
                }
            }
            return .object(out)
        case .array(let entries):
            var out: [Value] = []
            for entry in entries {
                switch entry {
                case .value(let v):
                    out.append(v)
                case .pendingChild(let child):
                    out.append(try child.rootValue())
                }
            }
            return .array(out)
        }
    }
}

// MARK: - Keyed container

internal struct JSON5KeyedEncodingContainer<Key: CodingKey>: KeyedEncodingContainerProtocol {
    private let encoder: JSON5ValueEncoder
    private var path: [CodingKey]

    init(encoder: JSON5ValueEncoder) {
        self.encoder = encoder
        self.path = encoder.codingPath
        encoder.storage.pushObject()
    }

    var codingPath: [CodingKey] { path }

    private func transformKey(_ key: Key) -> String {
        return JSON5KeyEncodingStrategy.transform(key.stringValue, strategy: encoder.encoder.keyEncodingStrategy)
    }

    mutating func encodeNil(forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .null)
    }

    mutating func encode(_ value: Bool, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .bool(value))
    }

    mutating func encode(_ value: String, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .string(value))
    }

    mutating func encode(_ value: Double, forKey key: Key) throws {
        let v = try JSON5Number.encodeDouble(value, strategy: encoder.encoder.nonConformingFloatEncodingStrategy, codingPath: path + [key])
        encoder.storage.appendValue(key: transformKey(key), value: v)
    }

    mutating func encode(_ value: Float, forKey key: Key) throws {
        let v = try JSON5Number.encodeFloat(value, strategy: encoder.encoder.nonConformingFloatEncodingStrategy, codingPath: path + [key])
        encoder.storage.appendValue(key: transformKey(key), value: v)
    }

    mutating func encode(_ value: Int, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }

    mutating func encode(_ value: Int8, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }

    mutating func encode(_ value: Int16, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }

    mutating func encode(_ value: Int32, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }

    mutating func encode(_ value: Int64, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }

    mutating func encode(_ value: UInt8, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }

    mutating func encode(_ value: UInt16, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }

    mutating func encode(_ value: UInt32, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }

    mutating func encode(_ value: UInt64, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }

    mutating func encode(_ value: UInt, forKey key: Key) throws {
        encoder.storage.appendValue(key: transformKey(key), value: .number(String(value)))
    }


    mutating func encode<T: Encodable>(_ value: T, forKey key: Key) throws {
        let v = try encoder.encodeValue(value, codingPath: path + [key], codingKey: key)
        encoder.storage.appendValue(key: transformKey(key), value: v)
    }

    mutating func nestedContainer<NestedKey: CodingKey>(keyedBy type: NestedKey.Type, forKey key: Key) -> KeyedEncodingContainer<NestedKey> {
        let child = JSON5ValueEncoder(
            encoder: encoder.encoder,
            codingPath: path + [key],
            codingKey: key
        )
        encoder.storage.appendPendingChild(key: transformKey(key), child: child)
        return KeyedEncodingContainer(JSON5KeyedEncodingContainer<NestedKey>(encoder: child))
    }

    mutating func nestedUnkeyedContainer(forKey key: Key) -> UnkeyedEncodingContainer {
        let child = JSON5ValueEncoder(
            encoder: encoder.encoder,
            codingPath: path + [key],
            codingKey: key
        )
        encoder.storage.appendPendingChild(key: transformKey(key), child: child)
        return JSON5UnkeyedEncodingContainer(encoder: child)
    }

    mutating func superEncoder() -> Encoder {
        let child = JSON5ValueEncoder(
            encoder: encoder.encoder,
            codingPath: codingPath,
            codingKey: nil
        )
        return child
    }

    mutating func superEncoder(forKey key: Key) -> Encoder {
        let child = JSON5ValueEncoder(
            encoder: encoder.encoder,
            codingPath: path + [key],
            codingKey: key
        )
        encoder.storage.appendPendingChild(key: transformKey(key), child: child)
        return child
    }
}

// MARK: - Unkeyed container

internal struct JSON5UnkeyedEncodingContainer: UnkeyedEncodingContainer {
    private let encoder: JSON5ValueEncoder
    private var path: [CodingKey]
    private var elementCount: Int

    init(encoder: JSON5ValueEncoder) {
        self.encoder = encoder
        self.path = encoder.codingPath
        self.elementCount = 0
        encoder.storage.pushArray()
    }

    var count: Int { elementCount }

    var codingPath: [CodingKey] { path }

    private func key(at index: Int) -> CodingKey {
        return _JSON5IndexKey(intValue: index)
    }

    mutating func encodeNil() throws {
        encoder.storage.appendValueElement(value: .null)
        elementCount += 1
    }

    mutating func encode(_ value: Bool) throws {
        encoder.storage.appendValueElement(value: .bool(value))
        elementCount += 1
    }

    mutating func encode(_ value: String) throws {
        encoder.storage.appendValueElement(value: .string(value))
        elementCount += 1
    }

    mutating func encode(_ value: Double) throws {
        let v = try JSON5Number.encodeDouble(value, strategy: encoder.encoder.nonConformingFloatEncodingStrategy, codingPath: path + [key(at: elementCount)])
        encoder.storage.appendValueElement(value: v)
        elementCount += 1
    }

    mutating func encode(_ value: Float) throws {
        let v = try JSON5Number.encodeFloat(value, strategy: encoder.encoder.nonConformingFloatEncodingStrategy, codingPath: path + [key(at: elementCount)])
        encoder.storage.appendValueElement(value: v)
        elementCount += 1
    }

    mutating func encode(_ value: Int) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }

    mutating func encode(_ value: Int8) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }

    mutating func encode(_ value: Int16) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }

    mutating func encode(_ value: Int32) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }

    mutating func encode(_ value: Int64) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }

    mutating func encode(_ value: UInt8) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }

    mutating func encode(_ value: UInt16) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }

    mutating func encode(_ value: UInt32) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }

    mutating func encode(_ value: UInt64) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }

    mutating func encode(_ value: UInt) throws {
        encoder.storage.appendValueElement(value: .number(String(value)))
        elementCount += 1
    }


    mutating func encode<T: Encodable>(_ value: T) throws {
        let v = try encoder.encodeValue(value, codingPath: path + [key(at: elementCount)], codingKey: nil)
        encoder.storage.appendValueElement(value: v)
        elementCount += 1
    }

    mutating func nestedContainer<NestedKey: CodingKey>(keyedBy type: NestedKey.Type) -> KeyedEncodingContainer<NestedKey> {
        let child = JSON5ValueEncoder(
            encoder: encoder.encoder,
            codingPath: path + [key(at: elementCount)],
            codingKey: nil
        )
        encoder.storage.appendPendingChildElement(child: child)
        elementCount += 1
        return KeyedEncodingContainer(JSON5KeyedEncodingContainer<NestedKey>(encoder: child))
    }

    mutating func nestedUnkeyedContainer() -> UnkeyedEncodingContainer {
        let child = JSON5ValueEncoder(
            encoder: encoder.encoder,
            codingPath: path + [key(at: elementCount)],
            codingKey: nil
        )
        encoder.storage.appendPendingChildElement(child: child)
        elementCount += 1
        return JSON5UnkeyedEncodingContainer(encoder: child)
    }

    mutating func superEncoder() -> Encoder {
        let child = JSON5ValueEncoder(
            encoder: encoder.encoder,
            codingPath: path + [key(at: elementCount)],
            codingKey: nil
        )
        return child
    }
}

// MARK: - Single value container

internal struct JSON5SingleValueEncodingContainer: SingleValueEncodingContainer {
    let encoder: JSON5ValueEncoder

    init(encoder: JSON5ValueEncoder) {
        self.encoder = encoder
    }

    private var path: [CodingKey] { encoder.codingPath }

    var codingPath: [CodingKey] { path }

    mutating func encodeNil() throws {
        encoder.storeValue(.null)
    }

    mutating func encode(_ value: Bool) throws {
        encoder.storeValue(.bool(value))
    }

    mutating func encode(_ value: String) throws {
        encoder.storeValue(.string(value))
    }

    mutating func encode(_ value: Double) throws {
        let v = try JSON5Number.encodeDouble(value, strategy: encoder.encoder.nonConformingFloatEncodingStrategy, codingPath: codingPath)
        encoder.storeValue(v)
    }

    mutating func encode(_ value: Float) throws {
        let v = try JSON5Number.encodeFloat(value, strategy: encoder.encoder.nonConformingFloatEncodingStrategy, codingPath: codingPath)
        encoder.storeValue(v)
    }

    mutating func encode(_ value: Int) throws {
        encoder.storeValue(.number(String(value)))
    }

    mutating func encode(_ value: Int8) throws {
        encoder.storeValue(.number(String(value)))
    }

    mutating func encode(_ value: Int16) throws {
        encoder.storeValue(.number(String(value)))
    }

    mutating func encode(_ value: Int32) throws {
        encoder.storeValue(.number(String(value)))
    }

    mutating func encode(_ value: Int64) throws {
        encoder.storeValue(.number(String(value)))
    }

    mutating func encode(_ value: UInt8) throws {
        encoder.storeValue(.number(String(value)))
    }

    mutating func encode(_ value: UInt16) throws {
        encoder.storeValue(.number(String(value)))
    }

    mutating func encode(_ value: UInt32) throws {
        encoder.storeValue(.number(String(value)))
    }

    mutating func encode(_ value: UInt64) throws {
        encoder.storeValue(.number(String(value)))
    }

    mutating func encode(_ value: UInt) throws {
        encoder.storeValue(.number(String(value)))
    }


    mutating func encode<T: Encodable>(_ value: T) throws {
        let v = try encoder.encodeValue(value, codingPath: path, codingKey: encoder.codingKey)
        encoder.storeValue(v)
    }
}

// MARK: - Index key

internal struct _JSON5IndexKey: CodingKey {
    var intValue: Int?
    init(intValue: Int) { self.intValue = intValue }
    init?(stringValue: String) { return nil }
    var stringValue: String { String(intValue ?? 0) }
}
