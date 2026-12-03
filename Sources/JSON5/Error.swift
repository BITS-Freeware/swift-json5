/// An error while parsing JSON5, with the position in the input.
public struct JSON5Error: Error, Equatable, Sendable, CustomStringConvertible {
    /// The message.
    public let message: String
    /// 0-based byte offset of the offending position.
    public let offset: Int
    /// 1-based line number.
    public let line: Int
    /// 1-based column number (in bytes, not graphemes).
    public let column: Int

    public init(message: String, offset: Int, line: Int, column: Int) {
        self.message = message
        self.offset = offset
        self.line = line
        self.column = column
    }

    public var description: String {
        "\(message) (line \(line), column \(column), byte \(offset))"
    }
}

extension JSON5Error {
    /// Thrown by the M0 stub parser; replaced by the real parser in M2.
    public static let notImplemented = JSON5Error(
        message: "parser not implemented yet", offset: 0, line: 1, column: 1
    )
}
