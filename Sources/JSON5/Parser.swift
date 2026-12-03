/// A JSON5 parser with configurable limits.
///
/// M0 stub: `parse` throws `JSON5Error.notImplemented`. The real parser
/// lands in M2.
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
        throw JSON5Error.notImplemented
    }
}
