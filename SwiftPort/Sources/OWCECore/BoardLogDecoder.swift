import Foundation

public enum BoardLogDecoderError: Error, Equatable {
    case truncatedVarint(offset: Int)
    case truncatedMessage(offset: Int, length: Int)
    case invalidWireType(UInt64, offset: Int)
}

public enum BoardLogDecoder {
    public static func decodeDelimitedStream(_ data: Data) throws -> [BoardLogEvent] {
        let bytes = Array(data)
        var offset = 0
        var events: [BoardLogEvent] = []

        while offset < bytes.count {
            let messageLength = Int(try readVarint(from: bytes, offset: &offset))
            guard offset + messageLength <= bytes.count else {
                throw BoardLogDecoderError.truncatedMessage(offset: offset, length: messageLength)
            }

            let endOffset = offset + messageLength
            events.append(try decodeMessage(Array(bytes[offset..<endOffset])))
            offset = endOffset
        }

        return events
    }

    public static func decodeMessage(_ data: Data) throws -> BoardLogEvent {
        try decodeMessage(Array(data))
    }

    private static func decodeMessage(_ bytes: [UInt8]) throws -> BoardLogEvent {
        var offset = 0
        var uuid = ""
        var timestamp: Int64 = 0
        var eventData = Data()

        while offset < bytes.count {
            let keyOffset = offset
            let key = try readVarint(from: bytes, offset: &offset)
            let fieldNumber = key >> 3
            let wireType = key & 0x7

            switch (fieldNumber, wireType) {
            case (1, 2):
                let uuidData = try readLengthDelimited(from: bytes, offset: &offset)
                uuid = String(data: uuidData, encoding: .utf8) ?? ""
            case (2, 0):
                timestamp = Int64(bitPattern: try readVarint(from: bytes, offset: &offset))
            case (3, 2):
                eventData = try readLengthDelimited(from: bytes, offset: &offset)
            case (_, 0):
                _ = try readVarint(from: bytes, offset: &offset)
            case (_, 2):
                _ = try readLengthDelimited(from: bytes, offset: &offset)
            default:
                throw BoardLogDecoderError.invalidWireType(wireType, offset: keyOffset)
            }
        }

        return BoardLogEvent(uuid: uuid, timestamp: timestamp, data: eventData)
    }

    private static func readLengthDelimited(from bytes: [UInt8], offset: inout Int) throws -> Data {
        let length = Int(try readVarint(from: bytes, offset: &offset))
        guard offset + length <= bytes.count else {
            throw BoardLogDecoderError.truncatedMessage(offset: offset, length: length)
        }

        let value = Data(bytes[offset..<(offset + length)])
        offset += length
        return value
    }

    private static func readVarint(from bytes: [UInt8], offset: inout Int) throws -> UInt64 {
        var value: UInt64 = 0
        var shift: UInt64 = 0

        while shift < 64 {
            guard offset < bytes.count else {
                throw BoardLogDecoderError.truncatedVarint(offset: offset)
            }

            let byte = bytes[offset]
            offset += 1
            value |= UInt64(byte & 0x7F) << shift

            if byte & 0x80 == 0 {
                return value
            }

            shift += 7
        }

        throw BoardLogDecoderError.truncatedVarint(offset: offset)
    }
}
