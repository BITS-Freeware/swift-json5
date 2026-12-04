/// A JSON5 writer.
///
/// Serializes a `Value` as strict JSON, compact JSON5, or pretty-printed
/// JSON5. Numbers keep their source text, so a value written in a JSON5
/// style and parsed back is identical to the original.
public struct Writer: Sendable {
    /// How strings are quoted.
    public enum QuoteStyle: Sendable {
        case double
        case single
    }

    /// Writer options.
    public struct Options: Sendable {
        /// `true` for strict JSON output (no JSON5 extensions).
        public var strict: Bool
        /// Pretty-print with this indent string; `nil` for compact output.
        public var indent: String?
        /// Quote style for strings and quoted keys.
        public var quote: QuoteStyle
        /// Write valid-identifier keys without quotes (JSON5 only).
        public var unquotedKeys: Bool
        /// Add a trailing comma to arrays and objects (JSON5 only).
        public var trailingComma: Bool
        /// Sort object keys; `false` keeps document order.
        public var sortedKeys: Bool

        public init(
            strict: Bool = false,
            indent: String? = nil,
            quote: QuoteStyle = .double,
            unquotedKeys: Bool = false,
            trailingComma: Bool = false,
            sortedKeys: Bool = false
        ) {
            self.strict = strict
            self.indent = indent
            self.quote = quote
            self.unquotedKeys = unquotedKeys
            self.trailingComma = trailingComma
            self.sortedKeys = sortedKeys
        }
    }

    public let options: Options

    public init(options: Options = Options()) {
        self.options = options
    }

    /// Write a value using the writer's options.
    public func write(_ value: Value) throws -> String {
        var out = ""
        try writeValue(value, into: &out, depth: 0)
        return out
    }

    // MARK: - Presets

    /// Strict JSON, compact. Throws if the value has a number that is not a
    /// valid JSON number literal (e.g. `Infinity`, `NaN`, or a hex literal).
    public static func strictJSON(_ value: Value) throws -> String {
        try Writer(options: .init(strict: true)).write(value)
    }

    /// Compact JSON5: no extra whitespace, double quotes, no unquoted keys,
    /// no trailing commas.
    public static func compact(_ value: Value) throws -> String {
        try Writer(options: .init()).write(value)
    }

    /// Pretty-printed JSON5 with the given indent (default two spaces).
    public static func pretty(
        _ value: Value, indent: String = "  "
    ) throws -> String {
        try Writer(options: .init(indent: indent)).write(value)
    }

    // MARK: - Core

    private func writeValue(
        _ value: Value, into out: inout String, depth: Int
    ) throws {
        switch value {
        case .null:
            out += "null"
        case .bool(let b):
            out += b ? "true" : "false"
        case .number(let text):
            try writeNumber(text, into: &out)
        case .string(let s):
            writeString(s, into: &out)
        case .array(let items):
            try writeArray(items, into: &out, depth: depth)
        case .object(let entries):
            try writeObject(entries, into: &out, depth: depth)
        }
    }

    private func writeNumber(_ text: String, into out: inout String) throws {
        if options.strict {
            guard isValidJSONNumber(text) else {
                throw JSON5Error(
                    message: "number is not valid strict JSON: \(text)",
                    offset: 0, line: 1, column: 1
                )
            }
        }
        out += text
    }

    private func writeString(_ s: String, into out: inout String) {
        let q = options.quote == .single ? "'" : "\""
        out.append(q)
        for scalar in s.unicodeScalars {
            switch scalar {
            case "\"":
                if options.quote == .double { out += "\\\"" } else { out.append("\"") }
            case "'":
                if options.quote == .single { out += "\\'" } else { out.append("'") }
            case "\\":
                out += "\\\\"
            case "\n":
                out += "\\n"
            case "\r":
                out += "\\r"
            case "\t":
                out += "\\t"
            case "\u{08}":
                out += "\\b"
            case "\u{0C}":
                out += "\\f"
            default:
                if scalar.value < 0x20 {
                    out += String(format: "\\u%04x", scalar.value)
                } else {
                    out.unicodeScalars.append(scalar)
                }
            }
        }
        out.append(q)
    }

    private func writeKey(_ key: String, into out: inout String) {
        if !options.strict && options.unquotedKeys && isValidIdentifier(key) {
            out += key
        } else {
            writeString(key, into: &out)
        }
    }

    private func writeArray(
        _ items: [Value], into out: inout String, depth: Int
    ) throws {
        if items.isEmpty {
            out += "[]"
            return
        }
        let pretty = options.indent != nil
        out.append("[")
        for (i, item) in items.enumerated() {
            if i > 0 { out.append(pretty ? "," : ",") }
            if pretty {
                out.append("\n")
                out += indentString(depth + 1)
            }
            try writeValue(item, into: &out, depth: depth + 1)
        }
        if options.trailingComma && !options.strict {
            out.append(",")
        }
        if pretty {
            out.append("\n")
            out += indentString(depth)
        }
        out.append("]")
    }

    private func writeObject(
        _ entries: [ObjectEntry], into out: inout String, depth: Int
    ) throws {
        if entries.isEmpty {
            out += "{}"
            return
        }
        let pretty = options.indent != nil
        var ordered = entries
        if options.sortedKeys {
            ordered.sort { $0.key < $1.key }
        }
        out.append("{")
        for (i, entry) in ordered.enumerated() {
            if i > 0 { out.append(pretty ? "," : ",") }
            if pretty {
                out.append("\n")
                out += indentString(depth + 1)
            }
            writeKey(entry.key, into: &out)
            out.append(":")
            if pretty { out.append(" ") }
            try writeValue(entry.value, into: &out, depth: depth + 1)
        }
        if options.trailingComma && !options.strict {
            out.append(",")
        }
        if pretty {
            out.append("\n")
            out += indentString(depth)
        }
        out.append("}")
    }

    private func indentString(_ depth: Int) -> String {
        guard let indent = options.indent else { return "" }
        return String(repeating: indent, count: depth)
    }

    // MARK: - Validation

    /// A key that the parser will accept unquoted: non-empty, does not start
    /// with a digit, and every character is a key character. Mirrors
    /// `Parser.parseUnquotedKey` / `Parser.isKeyChar` byte-for-byte.
    private func isValidIdentifier(_ key: String) -> Bool {
        var scalars = key.unicodeScalars.makeIterator()
        guard let first = scalars.next() else { return false }
        guard let firstByte = String(first).utf8.first else { return false }
        if firstByte >= 0x30 && firstByte <= 0x39 { return false }
        guard isKeyChar(firstByte) else { return false }
        while let s = scalars.next() {
            guard let b = String(s).utf8.first else { return false }
            guard isKeyChar(b) else { return false }
        }
        return true
    }

    /// A key character: letter, digit, `$`, `_`. Mirrors `Parser.isKeyChar`.
    private func isKeyChar(_ b: UInt8) -> Bool {
        if b == 0x24 || b == 0x5F { return true } // $ _
        if b >= 0x30 && b <= 0x39 { return true } // 0-9
        if b >= 0x41 && b <= 0x5A { return true } // A-Z
        if b >= 0x61 && b <= 0x7A { return true } // a-z
        // Non-ASCII letters (UTF-8 multi-byte lead bytes).
        if b >= 0xC2 && b <= 0xDF { return true }
        if b >= 0xE0 && b <= 0xEF { return true }
        if b >= 0xF0 && b <= 0xF4 { return true }
        return false
    }

    /// A valid strict-JSON number literal:
    /// `-?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][+-]?[0-9]+)?`
    private func isValidJSONNumber(_ text: String) -> Bool {
        var i = text.startIndex
        if text[i] == "-" { i = text.index(after: i) }
        guard i != text.endIndex else { return false }
        let first = text[i]
        if first == "0" {
            i = text.index(after: i)
        } else if first >= "1" && first <= "9" {
            i = text.index(after: i)
            while i != text.endIndex, text[i].isNumber {
                i = text.index(after: i)
            }
        } else {
            return false
        }
        // Fraction.
        if i != text.endIndex, text[i] == "." {
            i = text.index(after: i)
            guard i != text.endIndex, text[i].isNumber else { return false }
            while i != text.endIndex, text[i].isNumber {
                i = text.index(after: i)
            }
        }
        // Exponent.
        if i != text.endIndex, text[i] == "e" || text[i] == "E" {
            i = text.index(after: i)
            if i != text.endIndex, text[i] == "+" || text[i] == "-" {
                i = text.index(after: i)
            }
            guard i != text.endIndex, text[i].isNumber else { return false }
            while i != text.endIndex, text[i].isNumber {
                i = text.index(after: i)
            }
        }
        return i == text.endIndex
    }
}

// MARK: - Convenience

extension Value {
    /// Write this value as strict JSON (compact). Throws if the value has a
    /// number that is not a valid JSON number literal.
    public func strictJSON() throws -> String {
        try Writer.strictJSON(self)
    }

    /// Write this value as compact JSON5.
    public func compactJSON5() throws -> String {
        try Writer.compact(self)
    }

    /// Write this value as pretty-printed JSON5 with the given indent.
    public func prettyJSON5(indent: String = "  ") throws -> String {
        try Writer.pretty(self, indent: indent)
    }
}
