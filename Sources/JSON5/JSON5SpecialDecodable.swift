import Foundation

/// A type that the JSON5 decoder decodes with special treatment, mirroring
/// Foundation's `JSONDecoder` handling of `Date`, `Data` and `UUID`.
internal protocol _JSON5SpecialDecodable {
    static func json5Decode(from decoder: JSON5ValueDecoder) throws -> Self
}

extension Date: _JSON5SpecialDecodable {
    static func json5Decode(from decoder: JSON5ValueDecoder) throws -> Date {
        return try decoder.decoder.decodeDate(decoder.value, codingPath: decoder.codingPath)
    }
}

extension Data: _JSON5SpecialDecodable {
    static func json5Decode(from decoder: JSON5ValueDecoder) throws -> Data {
        return try decoder.decoder.decodeData(decoder.value, codingPath: decoder.codingPath)
    }
}

extension UUID: _JSON5SpecialDecodable {
    static func json5Decode(from decoder: JSON5ValueDecoder) throws -> UUID {
        let string = try decoder.decoder.decodeString(decoder.value, codingPath: decoder.codingPath)
        guard let uuid = UUID(uuidString: string) else {
            throw JSON5Error(
                message: "cannot decode UUID from \(string)",
                offset: 0, line: 1, column: 1
            )
        }
        return uuid
    }
}
