/// A JSON5 parser with configurable limits.
///
/// Recursive-descent parser producing a `Value`. Numbers keep their source
/// text so no precision is lost. Errors carry line, column and byte offset.
public struct Parser: Sendable {
    /// Maximum nesting depth of arrays and objects.
    public var maxDepth: Int
    /// Maximum input size in bytes.
    public var maxInputBytes: Int

    public init(maxDepth: Int = 512, maxInputBytes: Int = 64 * 1024 * 1024) {
        self.maxDepth = maxDepth
        self.maxInputBytes = maxInputBytes
    }

    /// Parse a JSON5 document.
    public func parse(_ text: String) throws -> Value {
        let bytes = Array(text.utf8)
        if bytes.count > maxInputBytes {
            throw JSON5Error(message: "input exceeds maxInputBytes", offset: maxInputBytes, line: 1, column: 1)
        }
        var p = State(bytes: bytes, maxDepth: maxDepth)
        try p.skipWS()
        let v = try p.parseValue(depth: 0)
        try p.skipWS()
        if p.i < p.bytes.count {
            throw p.error("unexpected trailing content")
        }
        return v
    }
}

// MARK: - Parser state

private struct State {
    let bytes: [UInt8]
    let maxDepth: Int
    var i: Int = 0

    init(bytes: [UInt8], maxDepth: Int) {
        self.bytes = bytes
        self.maxDepth = maxDepth
    }

    var eof: Bool { i >= bytes.count }

    /// 0-based byte offset of the current position.
    var offset: Int { i }

    /// 1-based line number of the current position.
    var line: Int {
        var n = 1
        var j = 0
        while j < i && j < bytes.count {
            if bytes[j] == 0x0A { n += 1 }
            j += 1
        }
        return n
    }

    /// 1-based column (in bytes) of the current position.
    var column: Int {
        var col = 1
        var j = i - 1
        while j >= 0 && bytes[j] != 0x0A {
            col += 1
            j -= 1
        }
        return col
    }

    func error(_ msg: String) -> JSON5Error {
        JSON5Error(message: msg, offset: offset, line: line, column: column)
    }

    // MARK: Whitespace and comments

    /// JSON5 whitespace: tab, LF, CR, space, NBSP, form feed, and the
    /// Unicode space separators. Form feed is accepted because the
    /// conformance suite's `valid-whitespace.json5` uses it.
    mutating func isWS(_ b: UInt8) -> Bool {
        if b == 0x09 || b == 0x0A || b == 0x0D || b == 0x20 || b == 0x0C {
            return true
        }
        // NBSP (U+00A0) and the Unicode space separators.
        if b == 0xC2 { return i + 1 < bytes.count && bytes[i + 1] == 0xA0 }
        if b == 0xE1 { return i + 2 < bytes.count && bytes[i + 1] == 0x9A && (bytes[i + 2] == 0x80 || bytes[i + 2] == 0x81) }
        if b == 0xE2 {
            if i + 2 < bytes.count {
                let b1 = bytes[i + 1], b2 = bytes[i + 2]
                if b1 == 0x80 {
                    // U+2000–U+200A, U+2028, U+2029, U+202F
                    return (b2 >= 0x80 && b2 <= 0x8A) || b2 == 0xA8 || b2 == 0xA9 || b2 == 0xAF
                }
                if b1 == 0x81 { return b2 == 0x9F }                 // U+205F
            }
            return false
        }
        if b == 0xE3 { return i + 2 < bytes.count && bytes[i + 1] == 0x80 && bytes[i + 2] == 0x80 } // U+3000
        return false
    }

    mutating func skipWS() throws {
        while i < bytes.count {
            let b = bytes[i]
            if isWS(b) {
                if b == 0xC2 || b == 0xE1 || b == 0xE2 || b == 0xE3 {
                    // Advance past the full UTF-8 sequence.
                    let len = utf8Len(b)
                    i += len
                } else {
                    i += 1
                }
                continue
            }
            if b == 0x2F { // '/'
                if i + 1 < bytes.count {
                    let n = bytes[i + 1]
                    if n == 0x2F { // line comment
                        i += 2
                        while i < bytes.count && bytes[i] != 0x0A && bytes[i] != 0x0D { i += 1 }
                        continue
                    }
                    if n == 0x2A { // block comment
                        i += 2
                        var closed = false
                        while i < bytes.count {
                            if bytes[i] == 0x2A && i + 1 < bytes.count && bytes[i + 1] == 0x2F {
                                i += 2
                                closed = true
                                break
                            }
                            i += 1
                        }
                        if !closed { throw error("unterminated block comment") }
                        continue
                    }
                }
                throw error("unexpected '/'")
            }
            break
        }
    }

    // MARK: Value

    mutating func parseValue(depth: Int) throws -> Value {
        try skipWS()
        if eof { throw error("unexpected end of input") }
        let b = bytes[i]
        switch b {
        case 0x5B: return try parseArray(depth)   // [
        case 0x7B: return try parseObject(depth)  // {
        case 0x22, 0x27: return .string(try parseString()) // " '
        case 0x74: return try literal("true", .bool(true))
        case 0x66: return try literal("false", .bool(false))
        case 0x6E: return try literal("null", .null)
        case 0x49: return try literal("Infinity", .number("Infinity"))
        case 0x4E: return try literal("NaN", .number("NaN"))
        default:
            // Number: - + digit .
            if b == 0x2D || b == 0x2B || (b >= 0x30 && b <= 0x39) || b == 0x2E {
                return .number(try parseNumber())
            }
            throw error("unexpected character \(String(bytes: [b], encoding: .utf8) ?? "?")")
        }
    }

    mutating func literal(_ word: String, _ value: Value) throws -> Value {
        let w = Array(word.utf8)
        if i + w.count > bytes.count { throw error("unexpected end of input") }
        for k in 0..<w.count where bytes[i + k] != w[k] {
            throw error("unexpected character")
        }
        i += w.count
        return value
    }

    // MARK: Array

    mutating func parseArray(_ depth: Int) throws -> Value {
        if depth > maxDepth { throw error("maximum depth exceeded") }
        i += 1 // [
        var items: [Value] = []
        try skipWS()
        if !eof && bytes[i] == 0x5D { i += 1; return .array(items) } // []
        while true {
            items.append(try parseValue(depth: depth + 1))
            try skipWS()
            if eof { throw error("unterminated array") }
            let b = bytes[i]
            if b == 0x2C { // ,
                i += 1
                try skipWS()
                if !eof && bytes[i] == 0x5D { i += 1; return .array(items) } // trailing comma
                continue
            }
            if b == 0x5D { i += 1; return .array(items) }
            throw error("expected ',' or ']' in array")
        }
    }

    // MARK: Object

    mutating func parseObject(_ depth: Int) throws -> Value {
        if depth > maxDepth { throw error("maximum depth exceeded") }
        i += 1 // {
        var entries: [ObjectEntry] = []
        try skipWS()
        if !eof && bytes[i] == 0x7D { i += 1; return .object(entries) } // {}
        while true {
            try skipWS()
            if eof { throw error("unterminated object") }
            let b = bytes[i]
            let key: String
            if b == 0x22 || b == 0x27 {
                key = try parseString()
            } else {
                key = try parseUnquotedKey()
            }
            try skipWS()
            if eof || bytes[i] != 0x3A { throw error("expected ':' after key") }
            i += 1
            let value = try parseValue(depth: depth + 1)
            entries.append(ObjectEntry(key: key, value: value))
            try skipWS()
            if eof { throw error("unterminated object") }
            let c = bytes[i]
            if c == 0x2C { // ,
                i += 1
                try skipWS()
                if !eof && bytes[i] == 0x7D { i += 1; return .object(entries) } // trailing comma
                continue
            }
            if c == 0x7D { i += 1; return .object(entries) }
            throw error("expected ',' or '}' in object")
        }
    }

    // MARK: String

    mutating func parseString() throws -> String {
        let quote = bytes[i]
        i += 1
        var out = ""
        while true {
            if eof { throw error("unterminated string") }
            let b = bytes[i]
            if b == quote { i += 1; break }
            if b == 0x5C { // backslash
                i += 1
                if eof { throw error("unterminated string") }
                let e = bytes[i]
                switch e {
                case 0x6E: out.append("\n"); i += 1
                case 0x72: out.append("\r"); i += 1
                case 0x74: out.append("\t"); i += 1
                case 0x62: out.append("\u{08}"); i += 1
                case 0x66: out.append("\u{0C}"); i += 1
                case 0x76: out.append("\u{0B}"); i += 1
                case 0x22: out.append("\""); i += 1
                case 0x27: out.append("'"); i += 1
                case 0x5C: out.append("\\"); i += 1
                case 0x2F: out.append("/"); i += 1
                case 0x0A: i += 1 // line continuation: \ + LF
                case 0x0D:
                    i += 1
                    if i < bytes.count && bytes[i] == 0x0A { i += 1 } // CRLF
                case 0x75: // \uXXXX
                    i += 1
                    let cp = try parseHex4()
                    // Surrogate pair: a high surrogate must be followed by a
                    // low surrogate. A lone high surrogate is invalid.
                    if (0xD800...0xDBFF).contains(cp) {
                        guard i + 6 <= bytes.count,
                              bytes[i] == 0x5C, bytes[i + 1] == 0x75,
                              (0xDC00...0xDFFF).contains(try parseHex4Peek(at: i + 2))
                        else { throw error("lone surrogate in string") }
                        i += 2
                        let lo = try parseHex4()
                        let hi = UInt32(cp & 0x3FF) << 10 | UInt32(lo & 0x3FF)
                        let code = 0x10000 + hi
                        if let scalar = Unicode.Scalar(code) {
                            out.unicodeScalars.append(scalar)
                        }
                    } else if (0xDC00...0xDFFF).contains(cp) {
                        throw error("lone surrogate in string")
                    } else if let scalar = Unicode.Scalar(cp) {
                        out.unicodeScalars.append(scalar)
                    }
                default:
                    throw error("invalid escape sequence")
                }
                continue
            }
            // Raw control characters must be escaped.
            if b < 0x20 { throw error("unescaped control character in string") }
            // Regular character: consume the full UTF-8 sequence.
            let len = utf8Len(b)
            if i + len > bytes.count { throw error("invalid UTF-8 in string") }
            let chunk = Array(bytes[i..<i + len])
            if let s = String(bytes: chunk, encoding: .utf8) {
                out += s
            } else {
                throw error("invalid UTF-8 in string")
            }
            i += len
        }
        return out
    }

    mutating func parseHex4() throws -> UInt32 {
        guard i + 4 <= bytes.count else { throw error("invalid \\u escape") }
        var v: UInt32 = 0
        for k in 0..<4 {
            let c = bytes[i + k]
            let d: UInt32
            if c >= 0x30 && c <= 0x39 { d = UInt32(c - 0x30) }
            else if c >= 0x41 && c <= 0x46 { d = UInt32(c - 0x41 + 10) }
            else if c >= 0x61 && c <= 0x66 { d = UInt32(c - 0x61 + 10) }
            else { throw error("invalid \\u escape") }
            v = v * 16 + d
        }
        i += 4
        return v
    }

    /// Read the 4 hex digits at `offset` without consuming them.
    func parseHex4Peek(at offset: Int) throws -> UInt32 {
        guard offset + 4 <= bytes.count else { throw error("invalid \\u escape") }
        var v: UInt32 = 0
        for k in 0..<4 {
            let c = bytes[offset + k]
            let d: UInt32
            if c >= 0x30 && c <= 0x39 { d = UInt32(c - 0x30) }
            else if c >= 0x41 && c <= 0x46 { d = UInt32(c - 0x41 + 10) }
            else if c >= 0x61 && c <= 0x66 { d = UInt32(c - 0x61 + 10) }
            else { throw error("invalid \\u escape") }
            v = v * 16 + d
        }
        return v
    }

    // MARK: Unquoted key

    mutating func parseUnquotedKey() throws -> String {
        var out = ""
        // An unquoted key is an ECMAScript IdentifierName: it must not start
        // with a digit.
        if !eof {
            let first = bytes[i]
            if first >= 0x30 && first <= 0x39 {
                throw error("unquoted key cannot start with a digit")
            }
        }
        while !eof {
            let b = bytes[i]
            if b == 0x5C { // escape in unquoted key
                i += 1
                if eof { throw error("unterminated key") }
                let e = bytes[i]
                if e == 0x75 {
                    i += 1
                    let cp = try parseHex4()
                    if let scalar = Unicode.Scalar(cp) {
                        out.unicodeScalars.append(scalar)
                    }
                } else {
                    throw error("invalid escape in unquoted key")
                }
                continue
            }
            if isKeyChar(b) {
                let len = utf8Len(b)
                if i + len > bytes.count { throw error("invalid UTF-8 in key") }
                if let s = String(bytes: Array(bytes[i..<i + len]), encoding: .utf8) {
                    out += s
                }
                i += len
                continue
            }
            break
        }
        if out.isEmpty { throw error("empty key") }
        return out
    }

    /// A key character: letter, digit, `$`, `_`.
    func isKeyChar(_ b: UInt8) -> Bool {
        if b == 0x24 || b == 0x5F { return true } // $ _
        if b >= 0x30 && b <= 0x39 { return true } // 0-9
        if b >= 0x41 && b <= 0x5A { return true } // A-Z
        if b >= 0x61 && b <= 0x7A { return true } // a-z
        // Non-ASCII letters (UTF-8 multi-byte).
        if b >= 0xC2 && b <= 0xDF { return true }
        if b >= 0xE0 && b <= 0xEF { return true }
        if b >= 0xF0 && b <= 0xF4 { return true }
        return false
    }

    // MARK: Number

    mutating func parseNumber() throws -> String {
        let start = i
        // Sign.
        if !eof && (bytes[i] == 0x2D || bytes[i] == 0x2B) { i += 1 }
        if eof { throw error("unexpected end of number") }
        let b = bytes[i]
        // Signed Infinity. (NaN is unsigned; a signed NaN is invalid.)
        if b == 0x49 {
            return try matchWord("Infinity", start: start)
        }
        if b == 0x4E {
            throw error("NaN cannot be signed")
        }
        // Hexadecimal.
        if b == 0x30 && i + 1 < bytes.count
            && (bytes[i + 1] == 0x78 || bytes[i + 1] == 0x58) {
            i += 2
            if eof || !isHexDigit(bytes[i]) { throw error("expected hex digit") }
            while !eof && isHexDigit(bytes[i]) { i += 1 }
            return slice(start)
        }
        // Decimal integer part.
        if b == 0x30 { // 0
            i += 1
            // No leading zeros in decimal integers.
            if !eof {
                let n = bytes[i]
                if n >= 0x30 && n <= 0x39 { throw error("leading zeros are not allowed") }
            }
        } else if b >= 0x31 && b <= 0x39 {
            while !eof && bytes[i] >= 0x30 && bytes[i] <= 0x39 { i += 1 }
        } else if b == 0x2E { // leading decimal point
            i += 1
            if eof || !(bytes[i] >= 0x30 && bytes[i] <= 0x39) {
                throw error("expected digit after '.'")
            }
            while !eof && bytes[i] >= 0x30 && bytes[i] <= 0x39 { i += 1 }
        } else {
            throw error("invalid number")
        }
        // Fraction. A trailing decimal point (`5.`) is valid, so zero
        // digits after the point are allowed here.
        if !eof && bytes[i] == 0x2E {
            i += 1
            while !eof && bytes[i] >= 0x30 && bytes[i] <= 0x39 { i += 1 }
        }
        // Exponent.
        if !eof && (bytes[i] == 0x65 || bytes[i] == 0x45) {
            i += 1
            if !eof && (bytes[i] == 0x2D || bytes[i] == 0x2B) { i += 1 }
            if eof || !(bytes[i] >= 0x30 && bytes[i] <= 0x39) {
                throw error("expected digit in exponent")
            }
            while !eof && bytes[i] >= 0x30 && bytes[i] <= 0x39 { i += 1 }
        }
        return slice(start)
    }

    /// Consume `word` starting at the current position; return the number
    /// text from `start`.
    mutating func matchWord(_ word: String, start: Int) throws -> String {
        let w = Array(word.utf8)
        if i + w.count > bytes.count { throw error("unexpected end of input") }
        for k in 0..<w.count where bytes[i + k] != w[k] {
            throw error("invalid number")
        }
        i += w.count
        return slice(start)
    }

    func isHexDigit(_ b: UInt8) -> Bool {
        (b >= 0x30 && b <= 0x39)
            || (b >= 0x41 && b <= 0x46)
            || (b >= 0x61 && b <= 0x66)
    }

    /// The number text from `start` to the current position.
    func slice(_ start: Int) -> String {
        String(bytes: Array(bytes[start..<i]), encoding: .utf8) ?? ""
    }
}

// MARK: - UTF-8 sequence length

/// The number of bytes in the UTF-8 sequence whose lead byte is `b`.
/// Shared by `Parser` and `SpanParser`.
func utf8Len(_ b: UInt8) -> Int {
    if b < 0x80 { return 1 }
    if b & 0xE0 == 0xC0 { return 2 }
    if b & 0xF0 == 0xE0 { return 3 }
    if b & 0xF8 == 0xF0 { return 4 }
    return 1
}
