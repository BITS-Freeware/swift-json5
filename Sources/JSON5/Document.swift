import Foundation

/// A path into a document: a sequence of object keys and array indices.
public struct Path: Sendable, Equatable, CustomStringConvertible {
    /// One step of a path.
    public enum Component: Sendable, Equatable {
        /// An object key.
        case key(String)
        /// An array index.
        case index(Int)
    }

    public var components: [Component]

    /// The empty path (the document root).
    public init() { components = [] }

    public init(_ components: [Component]) { self.components = components }

    /// A one-step path to an object key.
    public static func key(_ key: String) -> Path {
        Path([.key(key)])
    }

    /// A one-step path to an array index.
    public static func index(_ index: Int) -> Path {
        Path([.index(index)])
    }

    /// A new path with the given component appended.
    public func appending(_ component: Component) -> Path {
        Path(components + [component])
    }

    /// A new path with the given object key appended.
    public func appendingKey(_ key: String) -> Path {
        appending(.key(key))
    }

    /// A new path with the given array index appended.
    public func appendingIndex(_ index: Int) -> Path {
        appending(.index(index))
    }

    public var description: String {
        components.map { c in
            switch c {
            case .key(let k): return "\"\(k)\""
            case .index(let i): return "[\(i)]"
            }
        }.joined()
    }
}

/// A JSON5 document that preserves its original formatting.
///
/// `Document` parses a source text into a span tree (see `Node`) and records
/// edits as byte spans of that source. `write()` applies the edits to the
/// original text in descending offset order, so every byte that was not
/// edited is reproduced verbatim: comments, whitespace, key quoting and
/// number formatting are all preserved.
///
/// Mutations (`replace`, `remove`, `add`) do not rewrite the tree; they
/// append an edit. New values are rendered with a compact JSON5 `Writer`
/// (double quotes, no unquoted keys, no trailing comma) so an inserted or
/// replaced value is self-contained and valid on its own.
public struct Document: Sendable {
    let source: String
    private let root: Node
    private var edits: [Edit]

    /// One recorded edit: replace the source bytes `[start, end)` with `text`.
    private struct Edit: Sendable {
        var start: Int
        var end: Int
        var text: String
    }

    /// Parse a JSON5 source text into a document.
    ///
    /// - Throws: `JSON5Error` if the text is not valid JSON5.
    public init(_ source: String) throws {
        self.source = source
        self.root = try SpanParser(source).parse()
        self.edits = []
    }

    /// The value of the document, ignoring any pending edits.
    public var value: Value { root.value }

    /// The value at the given path, ignoring any pending edits.
    ///
    /// - Throws: `JSON5Error` if the path does not resolve.
    public func value(at path: Path) throws -> Value {
        try resolve(path).node.value
    }

    /// Replace the value at the given path with `value`.
    ///
    /// The original formatting of the replaced value is not kept; the new
    /// value is rendered compactly. Everything else is unchanged.
    ///
    /// - Throws: `JSON5Error` if the path does not resolve or the edit would
    ///   overlap a previous edit.
    public mutating func replace(_ path: Path, with value: Value) throws {
        let r = try resolve(path)
        let span = Span(start: r.node.spanStart, end: r.node.spanEnd)
        let text = try render(value)
        try appendEdit(start: span.start, end: span.end, text: text)
    }

    /// Remove the value at the given path.
    ///
    /// When the entry (or array item) occupies its own line — whitespace only
    /// on either side on that line — the whole line is removed, so a
    /// line-oriented configuration file loses exactly one line. Otherwise the
    /// minimal span is removed: the entry plus one adjacent comma (its
    /// following comma if present, otherwise the preceding one), leaving any
    /// comment between the value and the comma in place.
    ///
    /// - Throws: `JSON5Error` if the path does not resolve, the path is the
    ///   root, or the edit would overlap a previous edit.
    public mutating func remove(_ path: Path) throws {
        guard !path.components.isEmpty else {
            throw pathError("cannot remove the document root")
        }
        let r = try resolve(path)
        let (start, end) = try removalSpan(r)
        try appendEdit(start: start, end: end, text: "")
    }

    /// Add `key: value` to the object at the given path.
    ///
    /// The entry is inserted before the object's closing brace. In a
    /// line-oriented file it becomes its own line, indented to match the
    /// closing brace, and a trailing comma is added when the preceding entry
    /// has none. An empty object gets the entry inline.
    ///
    /// - Throws: `JSON5Error` if the path does not resolve to an object or
    ///   the edit would overlap a previous edit.
    public mutating func add(_ path: Path, key: String, value: Value) throws {
        let r = try resolve(path)
        guard case .object(let span, let entries) = r.node else {
            throw pathError("path does not resolve to an object")
        }
        let rendered = try render(key: key, value: value)
        let (pos, text) = insertion(
            rendered: rendered,
            span: span,
            lastValueEnd: entries.last?.valueEnd
        )
        try appendEdit(start: pos, end: pos, text: text)
    }

    /// Append `value` to the array at the given path.
    ///
    /// The element is inserted before the array's closing bracket. In a
    /// line-oriented file it becomes its own line, indented to match the
    /// closing bracket, and a trailing comma is added when the preceding
    /// element has none. An empty array gets the element inline.
    ///
    /// - Throws: `JSON5Error` if the path does not resolve to an array or
    ///   the edit would overlap a previous edit.
    public mutating func add(_ path: Path, value: Value) throws {
        let r = try resolve(path)
        guard case .array(let span, let items) = r.node else {
            throw pathError("path does not resolve to an array")
        }
        let rendered = try render(value)
        let (pos, text) = insertion(
            rendered: rendered,
            span: span,
            lastValueEnd: items.last?.span.end
        )
        try appendEdit(start: pos, end: pos, text: text)
    }

    /// Write the document with all pending edits applied.
    ///
    /// Untouched bytes are the original bytes verbatim.
    public func write() -> String {
        var out = Array(source.utf8)
        // Apply in descending offset order so earlier offsets stay valid.
        for edit in edits.sorted(by: { $0.start > $1.start }) {
            let replacement = Array(edit.text.utf8)
            out.replaceSubrange(edit.start..<edit.end, with: replacement)
        }
        return String(decoding: out, as: UTF8.self)
    }

    // MARK: - Path resolution

    private struct Resolved {
        var node: Node
        /// Set when the node is a direct child of an object.
        var entry: Entry?
        /// The parent array's items, when the node is a direct array child.
        var parentItems: [Item]?
        /// The node's index within `parentItems`, if any.
        var itemIndex: Int?
    }

    private func resolve(_ path: Path) throws -> Resolved {
        var node = root
        var entry: Entry? = nil
        var parentItems: [Item]? = nil
        var itemIndex: Int? = nil
        for comp in path.components {
            switch comp {
            case .key(let key):
                guard case .object(_, let entries) = node else {
                    throw pathError("expected an object at key \"\(key)\"")
                }
                guard let idx = entries.firstIndex(where: { $0.key == key }) else {
                    throw pathError("no such key \"\(key)\"")
                }
                let e = entries[idx]
                node = e.node
                entry = e
                parentItems = nil
                itemIndex = nil
            case .index(let i):
                guard case .array(_, let items) = node else {
                    throw pathError("expected an array at index \(i)")
                }
                guard i >= 0, i < items.count else {
                    throw pathError("index \(i) out of range")
                }
                node = items[i].node
                parentItems = items
                itemIndex = i
                entry = nil
            }
        }
        return Resolved(node: node, entry: entry, parentItems: parentItems, itemIndex: itemIndex)
    }

    // MARK: - Edit bookkeeping

    private mutating func appendEdit(start: Int, end: Int, text: String) throws {
        for e in edits where !(end <= e.start || start >= e.end) {
            throw JSON5Error(
                message: "edits overlap (new \(start)..<\(end) overlaps \(e.start)..<\(e.end))",
                offset: start, line: 1, column: 1
            )
        }
        edits.append(Edit(start: start, end: end, text: text))
    }

    /// The byte span to delete when removing the resolved value.
    private func removalSpan(_ r: Resolved) throws -> (Int, Int) {
        if let entry = r.entry {
            return entryRemovalSpan(entry)
        }
        if let items = r.parentItems, let index = r.itemIndex {
            return itemRemovalSpan(items: items, index: index)
        }
        throw pathError("cannot remove this value")
    }

    /// The span to delete for an object entry. When the entry occupies its
    /// own line, the whole line (including its trailing newline) is removed.
    /// Otherwise the entry plus one adjacent comma is removed.
    private func entryRemovalSpan(_ entry: Entry) -> (Int, Int) {
        let fullEnd = entry.comma.map { $0 + 1 } ?? entry.valueEnd
        if let line = lineSpan(start: entry.keyStart, end: fullEnd) {
            return line
        }
        return minimalEntrySpan(entry)
    }

    /// The span to delete for an array item. When the item occupies its own
    /// line, the whole line (including its trailing newline) is removed.
    /// Otherwise the item plus one adjacent comma is removed.
    private func itemRemovalSpan(items: [Item], index: Int) -> (Int, Int) {
        let item = items[index]
        let fullEnd = trailingCommaEnd(after: item.span.end) ?? item.span.end
        if let line = lineSpan(start: item.span.start, end: fullEnd) {
            return line
        }
        return minimalItemSpan(items: items, index: index)
    }

    // MARK: - Rendering

    /// Render a value compactly (double quotes, no unquoted keys, no trailing
    /// comma).
    private func render(_ value: Value) throws -> String {
        try Writer.compact(value)
    }

    /// Render a `key: value` entry compactly (no leading comma; the caller
    /// decides whether one is needed).
    private func render(key: String, value: Value) throws -> String {
        let keyText = try Writer.compact(.string(key))
        let valueText = try render(value)
        return "\(keyText): \(valueText)"
    }

    private func pathError(_ message: String) -> JSON5Error {
        JSON5Error(message: message, offset: 0, line: 1, column: 1)
    }
}
