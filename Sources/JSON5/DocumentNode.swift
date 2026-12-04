/// A byte span in the original source.
struct Span: Sendable, Equatable {
    var start: Int
    var end: Int
    var isEmpty: Bool { start == end }
}

/// A node in the document tree, carrying the byte span it occupied in the
/// original source.
indirect enum Node: Sendable {
    /// A scalar (null, bool, number or string) with its source span.
    case scalar(span: Span, value: Value)
    /// An array with its span and items.
    case array(span: Span, items: [Item])
    /// An object with its span and entries.
    case object(span: Span, entries: [Entry])
}

/// An array item with its value span.
struct Item: Sendable {
    var span: Span
    var node: Node
}

/// An object entry with its key, value and (optional) comma spans.
struct Entry: Sendable {
    /// Offset of the first byte of the key.
    var keyStart: Int
    /// Offset just past the last byte of the value.
    var valueEnd: Int
    /// The key text.
    var key: String
    /// The entry's value node.
    var node: Node
    /// Offset of the entry's following comma, if any.
    var comma: Int?
}

extension Node {
    /// The value this node represents.
    var value: Value {
        switch self {
        case .scalar(_, let v): return v
        case .array(_, let items): return .array(items.map { $0.node.value })
        case .object(_, let entries):
            return .object(entries.map { ObjectEntry(key: $0.key, value: $0.node.value) })
        }
    }
}

/// A span-tracking parser. It mirrors `Parser`'s grammar but records the byte
/// span each value, entry and item occupies in the source.
final class SpanParser {
    private let bytes: [UInt8]
    private var pos: Int = 0

    init(_ source: String) {
        self.bytes = Array(source.utf8)
    }

    func parse() throws -> Node {
        let node = try parseValue()
        try skipWhitespace()
        guard pos == bytes.count else {
            throw error("unexpected trailing characters", at: pos)
        }
        return node
    }

    // MARK: - Values

    private func parseValue() throws -> Node {
        try skipWhitespace()
        let start = pos
        guard pos < bytes.count else { throw error("unexpected end of input", at: pos) }
        let b = bytes[pos]
        let node: Node
        switch b {
        case 0x7B: node = try parseObject()
        case 0x5B: node = try parseArray()
        case 0x22, 0x27: node = .scalar(span: Span(start: start, end: 0), value: .string(try parseString()))
        case 0x74: node = try parseLiteral("true", .bool(true), start: start)
        case 0x66: node = try parseLiteral("false", .bool(false), start: start)
        case 0x6E: node = try parseLiteral("null", .null, start: start)
        case 0x49: node = try parseLiteral("Infinity", .number("Infinity"), start: start)
        case 0x4E: node = try parseLiteral("NaN", .number("NaN"), start: start)
        default:
            if isDigit(b) || b == 0x2B || b == 0x2D || b == 0x2E {
                node = .scalar(span: Span(start: start, end: 0), value: .number(try parseNumber()))
            } else {
                throw error("unexpected character", at: pos)
            }
        }
        return finalize(node, start: start)
    }

    /// Fill in the end of a scalar span and return the node.
    private func finalize(_ node: Node, start: Int) -> Node {
        switch node {
        case .scalar(_, let v): return .scalar(span: Span(start: start, end: pos), value: v)
        case .array(_, let items): return .array(span: Span(start: start, end: pos), items: items)
        case .object(_, let entries): return .object(span: Span(start: start, end: pos), entries: entries)
        }
    }

    private func parseLiteral(_ text: String, _ value: Value, start: Int) throws -> Node {
        for c in text.utf8 {
            if pos >= bytes.count || bytes[pos] != c {
                throw error("invalid literal", at: pos)
            }
            pos += 1
        }
        return .scalar(span: Span(start: start, end: pos), value: value)
    }

    // MARK: - Containers

    private func parseObject() throws -> Node {
        let start = pos
        pos += 1 // {
        var entries: [Entry] = []
        try skipWhitespace()
        if pos < bytes.count, bytes[pos] == 0x7D {
            pos += 1
            return .object(span: Span(start: start, end: pos), entries: entries)
        }
        while true {
            try skipWhitespace()
            let keyStart = pos
            let key = try parseKey()
            try skipWhitespace()
            guard pos < bytes.count, bytes[pos] == 0x3A else {
                throw error("expected ':' after key", at: pos)
            }
            pos += 1
            let valueNode = try parseValue()
            let valueEnd = pos
            try skipWhitespace()
            var comma: Int? = nil
            if pos < bytes.count, bytes[pos] == 0x2C {
                comma = pos
                pos += 1
                try skipWhitespace()
                if pos < bytes.count, bytes[pos] == 0x7D {
                    pos += 1
                    return .object(span: Span(start: start, end: pos), entries: entries + [
                        Entry(keyStart: keyStart, valueEnd: valueEnd, key: key, node: valueNode, comma: comma)
                    ])
                }
            } else if pos < bytes.count, bytes[pos] == 0x7D {
                pos += 1
                return .object(span: Span(start: start, end: pos), entries: entries + [
                    Entry(keyStart: keyStart, valueEnd: valueEnd, key: key, node: valueNode, comma: comma)
                ])
            } else {
                throw error("expected ',' or '}'", at: pos)
            }
            entries.append(Entry(keyStart: keyStart, valueEnd: valueEnd, key: key, node: valueNode, comma: comma))
        }
    }

    private func parseArray() throws -> Node {
        let start = pos
        pos += 1 // [
        var items: [Item] = []
        try skipWhitespace()
        if pos < bytes.count, bytes[pos] == 0x5D {
            pos += 1
            return .array(span: Span(start: start, end: pos), items: items)
        }
        while true {
            try skipWhitespace()
            let node = try parseValue()
            items.append(Item(span: Span(start: node.spanStart, end: node.spanEnd), node: node))
            try skipWhitespace()
            if pos < bytes.count, bytes[pos] == 0x2C {
                pos += 1
                try skipWhitespace()
                if pos < bytes.count, bytes[pos] == 0x5D {
                    pos += 1
                    return .array(span: Span(start: start, end: pos), items: items)
                }
                continue
            } else if pos < bytes.count, bytes[pos] == 0x5D {
                pos += 1
                return .array(span: Span(start: start, end: pos), items: items)
            } else {
                throw error("expected ',' or ']'", at: pos)
            }
        }
    }

    // MARK: - Keys, strings, numbers (mirror Parser)

    private func parseKey() throws -> String {
        guard pos < bytes.count else { throw error("unexpected end of input", at: pos) }
        let b = bytes[pos]
        if b == 0x22 || b == 0x27 { return try parseString() }
        return try parseUnquotedKey()
    }

    private func parseUnquotedKey() throws -> String {
        let start = pos
        while pos < bytes.count, isKeyChar(bytes[pos]) { pos += 1 }
        guard pos > start else { throw error("invalid key", at: start) }
        return String(bytes: Array(bytes[start..<pos]), encoding: .utf8) ?? ""
    }

    private func parseString() throws -> String {
        let quote = bytes[pos]
        pos += 1
        var out = ""
        while true {
            if pos >= bytes.count { throw error("unterminated string", at: pos) }
            let b = bytes[pos]
            if b == quote { pos += 1; break }
            if b == 0x5C { // backslash
                pos += 1
                if pos >= bytes.count { throw error("unterminated string", at: pos) }
                let e = bytes[pos]
                switch e {
                case 0x6E: out.append("\n"); pos += 1
                case 0x72: out.append("\r"); pos += 1
                case 0x74: out.append("\t"); pos += 1
                case 0x62: out.append("\u{08}"); pos += 1
                case 0x66: out.append("\u{0C}"); pos += 1
                case 0x76: out.append("\u{0B}"); pos += 1
                case 0x22: out.append("\""); pos += 1
                case 0x27: out.append("'"); pos += 1
                case 0x5C: out.append("\\"); pos += 1
                case 0x2F: out.append("/"); pos += 1
                case 0x0A: pos += 1 // line continuation: \ + LF
                case 0x0D:
                    pos += 1
                    if pos < bytes.count && bytes[pos] == 0x0A { pos += 1 } // CRLF
                case 0x75: // \uXXXX
                    pos += 1
                    let cp = try parseHex4()
                    // Surrogate pair: a high surrogate must be followed by a
                    // low surrogate. A lone high surrogate is invalid.
                    if (0xD800...0xDBFF).contains(cp) {
                        guard pos + 6 <= bytes.count,
                              bytes[pos] == 0x5C, bytes[pos + 1] == 0x75,
                              (0xDC00...0xDFFF).contains(try parseHex4Peek(at: pos + 2))
                        else { throw error("lone surrogate in string", at: pos) }
                        pos += 2
                        let lo = try parseHex4()
                        let hi = UInt32(cp & 0x3FF) << 10 | UInt32(lo & 0x3FF)
                        let code = 0x10000 + hi
                        if let scalar = Unicode.Scalar(code) {
                            out.unicodeScalars.append(scalar)
                        }
                    } else if (0xDC00...0xDFFF).contains(cp) {
                        throw error("lone surrogate in string", at: pos)
                    } else if let scalar = Unicode.Scalar(cp) {
                        out.unicodeScalars.append(scalar)
                    }
                default:
                    throw error("invalid escape sequence", at: pos - 1)
                }
                continue
            }
            // Raw control characters must be escaped.
            if b < 0x20 { throw error("unescaped control character in string", at: pos) }
            // Regular character: consume the full UTF-8 sequence.
            let len = utf8Len(b)
            if pos + len > bytes.count { throw error("invalid UTF-8 in string", at: pos) }
            let chunk = Array(bytes[pos..<pos + len])
            if let s = String(bytes: chunk, encoding: .utf8) {
                out += s
            } else {
                throw error("invalid UTF-8 in string", at: pos)
            }
            pos += len
        }
        return out
    }

    private func parseHex4() throws -> UInt32 {
        guard pos + 4 <= bytes.count else { throw error("invalid \\u escape", at: pos) }
        var v: UInt32 = 0
        for k in 0..<4 {
            let c = bytes[pos + k]
            let d: UInt32
            if c >= 0x30 && c <= 0x39 { d = UInt32(c - 0x30) }
            else if c >= 0x41 && c <= 0x46 { d = UInt32(c - 0x41 + 10) }
            else if c >= 0x61 && c <= 0x66 { d = UInt32(c - 0x61 + 10) }
            else { throw error("invalid \\u escape", at: pos) }
            v = v * 16 + d
        }
        pos += 4
        return v
    }

    /// Read the 4 hex digits at `offset` without consuming them.
    private func parseHex4Peek(at offset: Int) throws -> UInt32 {
        guard offset + 4 <= bytes.count else { throw error("invalid \\u escape", at: offset) }
        var v: UInt32 = 0
        for k in 0..<4 {
            let c = bytes[offset + k]
            let d: UInt32
            if c >= 0x30 && c <= 0x39 { d = UInt32(c - 0x30) }
            else if c >= 0x41 && c <= 0x46 { d = UInt32(c - 0x41 + 10) }
            else if c >= 0x61 && c <= 0x66 { d = UInt32(c - 0x61 + 10) }
            else { throw error("invalid \\u escape", at: offset) }
            v = v * 16 + d
        }
        return v
    }

    private func parseNumber() throws -> String {
        let start = pos
        // Sign.
        if pos < bytes.count && (bytes[pos] == 0x2D || bytes[pos] == 0x2B) { pos += 1 }
        if pos >= bytes.count { throw error("unexpected end of number", at: start) }
        let b = bytes[pos]
        // Signed Infinity. (NaN is unsigned; a signed NaN is invalid.)
        if b == 0x49 {
            return try matchWord("Infinity", start: start)
        }
        if b == 0x4E {
            throw error("NaN cannot be signed", at: start)
        }
        // Hexadecimal.
        if b == 0x30 && pos + 1 < bytes.count
            && (bytes[pos + 1] == 0x78 || bytes[pos + 1] == 0x58) {
            pos += 2
            if pos >= bytes.count || !isHexDigit(bytes[pos]) { throw error("expected hex digit", at: pos) }
            while pos < bytes.count && isHexDigit(bytes[pos]) { pos += 1 }
            return slice(start)
        }
        // Decimal integer part.
        if b == 0x30 { // 0
            pos += 1
            // No leading zeros in decimal integers.
            if pos < bytes.count {
                let n = bytes[pos]
                if n >= 0x30 && n <= 0x39 { throw error("leading zeros are not allowed", at: pos) }
            }
        } else if b >= 0x31 && b <= 0x39 {
            while pos < bytes.count && bytes[pos] >= 0x30 && bytes[pos] <= 0x39 { pos += 1 }
        } else if b == 0x2E { // leading decimal point
            pos += 1
            if pos >= bytes.count || !(bytes[pos] >= 0x30 && bytes[pos] <= 0x39) {
                throw error("expected digit after '.'", at: pos)
            }
            while pos < bytes.count && bytes[pos] >= 0x30 && bytes[pos] <= 0x39 { pos += 1 }
        } else {
            throw error("invalid number", at: start)
        }
        // Fraction. A trailing decimal point (`5.`) is valid, so zero
        // digits after the point are allowed here.
        if pos < bytes.count && bytes[pos] == 0x2E {
            pos += 1
            while pos < bytes.count && bytes[pos] >= 0x30 && bytes[pos] <= 0x39 { pos += 1 }
        }
        // Exponent.
        if pos < bytes.count && (bytes[pos] == 0x65 || bytes[pos] == 0x45) {
            pos += 1
            if pos < bytes.count && (bytes[pos] == 0x2D || bytes[pos] == 0x2B) { pos += 1 }
            if pos >= bytes.count || !(bytes[pos] >= 0x30 && bytes[pos] <= 0x39) {
                throw error("expected digit in exponent", at: pos)
            }
            while pos < bytes.count && bytes[pos] >= 0x30 && bytes[pos] <= 0x39 { pos += 1 }
        }
        return slice(start)
    }

    /// Consume `word` starting at the current position; return the number
    /// text from `start`.
    private func matchWord(_ word: String, start: Int) throws -> String {
        let w = Array(word.utf8)
        if pos + w.count > bytes.count { throw error("unexpected end of input", at: pos) }
        for k in 0..<w.count where bytes[pos + k] != w[k] {
            throw error("invalid number", at: pos)
        }
        pos += w.count
        return slice(start)
    }

    private func slice(_ start: Int) -> String {
        String(bytes: Array(bytes[start..<pos]), encoding: .utf8) ?? ""
    }

    // MARK: - Whitespace and comments (mirror Parser)

    private func skipWhitespace() throws {
        while pos < bytes.count {
            let b = bytes[pos]
            if b == 0x20 || b == 0x09 || b == 0x0A || b == 0x0D {
                pos += 1
            } else if b == 0x2F, pos + 1 < bytes.count {
                let n = bytes[pos + 1]
                if n == 0x2F { skipLineComment() }
                else if n == 0x2A { try skipBlockComment() }
                else { break }
            } else {
                break
            }
        }
    }

    private func skipLineComment() {
        while pos < bytes.count, bytes[pos] != 0x0A { pos += 1 }
    }

    private func skipBlockComment() throws {
        pos += 2
        while pos + 1 < bytes.count {
            if bytes[pos] == 0x2A, bytes[pos + 1] == 0x2F {
                pos += 2
                return
            }
            pos += 1
        }
        throw error("unterminated comment", at: pos)
    }

    // MARK: - Helpers

    private func isDigit(_ b: UInt8) -> Bool { b >= 0x30 && b <= 0x39 }

    private func isHexDigit(_ b: UInt8) -> Bool {
        isDigit(b) || (b >= 0x41 && b <= 0x46) || (b >= 0x61 && b <= 0x66)
    }

    private func isKeyChar(_ b: UInt8) -> Bool {
        if b == 0x24 || b == 0x5F { return true }
        if b >= 0x30 && b <= 0x39 { return true }
        if b >= 0x41 && b <= 0x5A { return true }
        if b >= 0x61 && b <= 0x7A { return true }
        if b >= 0xC2 && b <= 0xDF { return true }
        if b >= 0xE0 && b <= 0xEF { return true }
        if b >= 0xF0 && b <= 0xF4 { return true }
        return false
    }

    private func error(_ message: String, at offset: Int) -> JSON5Error {
        let line = bytes.prefix(offset).filter { $0 == 0x0A }.count + 1
        let lastNewline = bytes.prefix(offset).lastIndex { $0 == 0x0A }
        let column = lastNewline.map { offset - $0 - 1 } ?? offset
        return JSON5Error(message: message, offset: offset, line: line, column: column)
    }
}

extension Node {
    var spanStart: Int {
        switch self {
        case .scalar(let s, _): return s.start
        case .array(let s, _): return s.start
        case .object(let s, _): return s.start
        }
    }
    var spanEnd: Int {
        switch self {
        case .scalar(let s, _): return s.end
        case .array(let s, _): return s.end
        case .object(let s, _): return s.end
        }
    }
}
