/// A JSON5 value.
///
/// Numbers keep their source text so no precision is lost; typed accessors
/// (M1) convert on demand.
public enum Value: Equatable, Sendable {
    case null
    case bool(Bool)
    case number(String)
    case string(String)
    case array([Value])
    /// An object with ordered keys. Duplicate keys are kept;
    /// `duplicates` reports which keys occur more than once.
    case object([ObjectEntry])

    /// The keys of an object value, in order. `nil` for non-objects.
    public var keys: [String]? {
        guard case .object(let entries) = self else { return nil }
        return entries.map(\.key)
    }
}

/// One key/value pair of a `Value.object`, in document order.
public struct ObjectEntry: Equatable, Sendable {
    /// The key, as written (unquoted keys are stored unquoted).
    public let key: String
    /// The value.
    public let value: Value

    public init(key: String, value: Value) {
        self.key = key
        self.value = value
    }
}
