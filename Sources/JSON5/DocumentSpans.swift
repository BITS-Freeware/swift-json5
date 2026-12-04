// Byte-span helpers for JSON5.Document.

extension Document {

/// The whole line that contains `[start, end)`, extended to the trailing
/// newline, when that line is whitespace-only outside the span. Returns
/// `nil` when the line holds other significant content.
func lineSpan(start: Int, end: Int) -> (Int, Int)? {
    let bytes = Array(source.utf8)
    var lineStart = start
    while lineStart > 0, bytes[lineStart - 1] != 0x0A { lineStart -= 1 }
    var lineEnd = end
    while lineEnd < bytes.count, bytes[lineEnd] != 0x0A { lineEnd += 1 }
    // The line must be whitespace-only before the span and after it.
    for i in lineStart..<start where !isWS(bytes[i]) { return nil }
    for i in end..<lineEnd where !isWS(bytes[i]) { return nil }
    // Include the trailing newline so the line disappears entirely.
    if lineEnd < bytes.count, bytes[lineEnd] == 0x0A { lineEnd += 1 }
    return (lineStart, lineEnd)
}

/// The minimal span for an object entry: the entry plus one adjacent
/// comma (its following comma if present, otherwise the preceding one).
func minimalEntrySpan(_ entry: Entry) -> (Int, Int) {
    let bytes = Array(source.utf8)
    if let comma = entry.comma {
        return (entry.keyStart, comma + 1)
    }
    var i = entry.keyStart - 1
    while i >= 0 {
        let b = bytes[i]
        if isWS(b) { i -= 1; continue }
        if b == 0x2C { return (i, entry.valueEnd) }
        break
    }
    return (entry.keyStart, entry.valueEnd)
}

/// The minimal span for an array item: the item plus one adjacent comma.
func minimalItemSpan(items: [Item], index: Int) -> (Int, Int) {
    let bytes = Array(source.utf8)
    let item = items[index]
    var i = item.span.end
    while i < bytes.count {
        let b = bytes[i]
        if isWS(b) { i += 1; continue }
        if b == 0x2C { return (item.span.start, i + 1) }
        break
    }
    if index > 0 {
        var j = item.span.start - 1
        while j >= 0 {
            let b = bytes[j]
            if isWS(b) { j -= 1; continue }
            if b == 0x2C { return (j, item.span.end) }
            break
        }
    }
    return (item.span.start, item.span.end)
}

/// The (position, text) to insert `rendered` into a container.
///
/// - Empty container: inserted right after the opening bracket, inline.
/// - Last value has a trailing comma: a new line, indented to match the
///   closing bracket, with no comma.
/// - Last value has no trailing comma: inserted inline after the last
///   value, with a leading comma.
func insertion(rendered: String, span: Span, lastValueEnd: Int?) -> (Int, String) {
    guard let last = lastValueEnd else {
        return (span.start + 1, rendered)
    }
    let closing = span.end - 1
    if hasTrailingComma(after: last, closingAt: closing) {
        // The last value already carries a trailing comma, so the new
        // entry becomes its own line (indented like the closing bracket)
        // just before the closing bracket's line.
        let indent = indentation(before: closing)
        return (lineStart(before: closing), "\(indent)\(rendered)\n")
    }
    return (last, ", \(rendered)")
}

/// The run of spaces/tabs that indents the line containing `offset`.
func indentation(before offset: Int) -> String {
    let bytes = Array(source.utf8)
    var i = offset
    while i > 0, bytes[i - 1] != 0x0A { i -= 1 }
    var j = i
    while j < bytes.count, (bytes[j] == 0x20 || bytes[j] == 0x09) { j += 1 }
    return String(decoding: bytes[i..<j], as: UTF8.self)
}

/// The offset of the first byte of the line containing `offset`.
func lineStart(before offset: Int) -> Int {
    let bytes = Array(source.utf8)
    var i = offset
    while i > 0, bytes[i - 1] != 0x0A { i -= 1 }
    return i
}

/// The offset just past a trailing comma following the value ending at
/// `start`, when the comma sits on the same line (only whitespace
/// between). Returns `nil` when there is no same-line trailing comma.
func trailingCommaEnd(after start: Int) -> Int? {
    let bytes = Array(source.utf8)
    var i = start
    while i < bytes.count, bytes[i] != 0x0A {
        let b = bytes[i]
        if b == 0x20 || b == 0x09 { i += 1; continue }
        if b == 0x2C { return i + 1 }
        return nil
    }
    return nil
}

/// Whether a comma follows the value ending at `start` before the closing
/// bracket at `closingAt`, skipping trivia (whitespace and comments).
func hasTrailingComma(after start: Int, closingAt: Int) -> Bool {
    let bytes = Array(source.utf8)
    var i = start
    while i < closingAt {
        let b = bytes[i]
        if isWS(b) { i += 1; continue }
        if b == 0x2F, i + 1 < closingAt {
            let n = bytes[i + 1]
            if n == 0x2F {
                var j = i
                while j < closingAt, bytes[j] != 0x0A { j += 1 }
                i = j
                continue
            }
            if n == 0x2A {
                var j = i + 2
                while j + 1 < closingAt, !(bytes[j] == 0x2A && bytes[j + 1] == 0x2F) {
                    j += 1
                }
                i = j + 2
                continue
            }
        }
        return b == 0x2C
    }
    return false
}

func isWS(_ b: UInt8) -> Bool {
    b == 0x20 || b == 0x09 || b == 0x0A || b == 0x0D
}
}
