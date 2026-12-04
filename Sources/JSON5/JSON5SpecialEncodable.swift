import Foundation

/// A type that the JSON5 encoder encodes with special treatment, mirroring
/// Foundation's `JSONEncoder` handling of `Date`, `Data` and `UUID`.
internal protocol _JSON5SpecialEncodable {
    func json5Encode(to encoder: JSON5ValueEncoder) throws
}

extension Date: _JSON5SpecialEncodable {
    func json5Encode(to encoder: JSON5ValueEncoder) throws {
        let strategy = encoder.encoder.dateEncodingStrategy
        switch strategy {
        case .deferredToDate:
            // Use Date's default Encodable conformance (seconds since the
            // reference date, 2001-01-01).
            let child = JSON5ValueEncoder(
                encoder: encoder.encoder,
                codingPath: encoder.codingPath,
                codingKey: encoder.codingKey
            )
            try self.encode(to: child)
            encoder.storeValue(try child.rootValue())
        case .secondsSince1970:
            encoder.storeValue(.number(String(timeIntervalSince1970)))
        case .millisecondsSince1970:
            encoder.storeValue(.number(String(Int(timeIntervalSince1970 * 1000))))
        case .iso8601:
            encoder.storeValue(.string(ISO8601DateFormatter().string(from: self)))
        case .formatted(let formatter):
            encoder.storeValue(.string(formatter.string(from: self)))
        case .custom(let closure):
            let child = JSON5ValueEncoder(
                encoder: encoder.encoder,
                codingPath: encoder.codingPath,
                codingKey: encoder.codingKey
            )
            let encoded = try closure(self)
            try encoded.encode(to: child)
            encoder.storeValue(try child.rootValue())
        }
    }
}

extension Data: _JSON5SpecialEncodable {
    func json5Encode(to encoder: JSON5ValueEncoder) throws {
        let strategy = encoder.encoder.dataEncodingStrategy
        switch strategy {
        case .base64:
            encoder.storeValue(.string(base64EncodedString()))
        case .custom(let closure):
            let child = JSON5ValueEncoder(
                encoder: encoder.encoder,
                codingPath: encoder.codingPath,
                codingKey: encoder.codingKey
            )
            let encoded = try closure(self)
            try encoded.encode(to: child)
            encoder.storeValue(try child.rootValue())
        }
    }
}

extension UUID: _JSON5SpecialEncodable {
    func json5Encode(to encoder: JSON5ValueEncoder) throws {
        encoder.storeValue(.string(uuidString))
    }
}
