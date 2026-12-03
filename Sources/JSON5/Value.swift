import Foundation

/// A JSON5 value.
///
/// Numbers keep their source text so no precision is lost; typed accessors
/// convert on demand.
public enum Value: Equatable, Sendable {
    case null
    case bool(Bool)
    case number(String)
    case string(String)
    case array([Value])
    /// An object with ordered keys. Duplicate keys are kept;
    /// `duplicates` reports which keys occur more than once.
    case object([ObjectEntry])

    // MARK: Kind checks

    /// `true` if this value is a number.
    public var isNumber: Bool {
        if case .number = self { return true }
        return false
    }

    // MARK: Typed accessors

    /// The keys of an object value, in order. `nil` for non-objects.
    public var keys: [String]? {
        guard case .object(let entries) = self else { return nil }
        return entries.map(\.key)
    }

    /// The object's entries, in document order. `nil` for non-objects.
    public var entries: [ObjectEntry]? {
        guard case .object(let entries) = self else { return nil }
        return entries
    }

    /// The keys that occur more than once in an object value, in the order
    /// they first repeat. `nil` for non-objects.
    public var duplicates: [String]? {
        guard case .object(let entries) = self else { return nil }
        var seen = Set<String>()
        var dups: [String] = []
        for entry in entries {
            if seen.contains(entry.key) {
                if !dups.contains(entry.key) { dups.append(entry.key) }
            } else {
                seen.insert(entry.key)
            }
        }
        return dups
    }

    /// The boolean value, or `nil` if this is not a boolean.
    public var boolValue: Bool? {
        guard case .bool(let b) = self else { return nil }
        return b
    }

    /// The string value, or `nil` if this is not a string.
    public var stringValue: String? {
        guard case .string(let s) = self else { return nil }
        return s
    }

    /// The array value, or `nil` if this is not an array.
    public var arrayValue: [Value]? {
        guard case .array(let a) = self else { return nil }
        return a
    }

    /// The object value, or `nil` if this is not an object.
    public var objectValue: [ObjectEntry]? {
        guard case .object(let o) = self else { return nil }
        return o
    }

    /// The number's source text, or `nil` if this is not a number.
    public var numberText: String? {
        guard case .number(let t) = self else { return nil }
        return t
    }

    /// The exact `Decimal` value of a number. `nil` for non-numbers and for
    /// `NaN` and `Infinity` (which have no exact `Decimal`).
    public var decimalValue: Decimal? {
        guard case .number(let text) = self,
              let nv = NumberValue.interpret(text),
              case .finite(let d, _) = nv
        else { return nil }
        return d
    }

    /// The `Int` value of a number, or `nil` if this is not a number or the
    /// value is not an integer that fits in `Int`.
    public var intValue: Int? {
        int64Value.map(Int.init)
    }

    /// The `Int64` value of a number, or `nil` if this is not a number or
    /// the value is not an integer that fits in `Int64`.
    public var int64Value: Int64? {
        guard case .number(let text) = self,
              let nv = NumberValue.interpret(text),
              case .finite(let d, let isInt) = nv,
              isInt,
              d >= Decimal(Int64.min), d <= Decimal(Int64.max)
        else { return nil }
        return NSDecimalNumber(decimal: d).int64Value
    }

    /// The `UInt64` value of a number, or `nil` if this is not a number, is
    /// negative, or the value is not an integer that fits in `UInt64`.
    public var uint64Value: UInt64? {
        guard case .number(let text) = self,
              let nv = NumberValue.interpret(text),
              case .finite(let d, let isInt) = nv,
              isInt,
              d >= 0, d <= Decimal(UInt64.max)
        else { return nil }
        return NSDecimalNumber(decimal: d).uint64Value
    }

    /// The `Double` value of a number. `nil` for non-numbers. `Infinity`,
    /// `-Infinity` and `NaN` map to the matching `Double` values.
    public var doubleValue: Double? {
        guard case .number(let text) = self,
              let nv = NumberValue.interpret(text)
        else { return nil }
        switch nv {
        case .finite(let d, _):
            // `Decimal` cannot carry the sign of zero; restore it from the
            // source text so `-0` reads back as `-0.0`.
            if d == 0, text.hasPrefix("-") {
                return -0.0
            }
            // `Decimal` overflows to `NaN` past ~3.4e38; for those extreme
            // exponents fall back to parsing the source text directly, which
            // covers the full `Double` range (e.g. `1e308`).
            if d.isNaN {
                return Double(text)
            }
            return NSDecimalNumber(decimal: d).doubleValue
        case .infinite(let negative):
            return negative ? -.infinity : .infinity
        case .nan:
            return .nan
        }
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
