import Foundation

public enum BoardLogEncoder {
    public static func encodeDelimited(_ event: BoardLogEvent) -> Data {
        let message = encodeMessage(event)
        var output = encodeVarint(UInt64(message.count))
        output.append(message)
        return output
    }

    public static func encodeMessage(_ event: BoardLogEvent) -> Data {
        var output = Data()

        appendLengthDelimitedField(number: 1, value: Data(event.uuid.utf8), to: &output)
        appendVarintField(number: 2, value: UInt64(bitPattern: event.timestamp), to: &output)
        appendLengthDelimitedField(number: 3, value: event.data, to: &output)

        return output
    }

    static func encodeVarint(_ value: UInt64) -> Data {
        var value = value
        var output = Data()

        while value >= 0x80 {
            output.append(UInt8(value & 0x7F) | 0x80)
            value >>= 7
        }

        output.append(UInt8(value))
        return output
    }

    private static func appendVarintField(number: UInt64, value: UInt64, to output: inout Data) {
        output.append(encodeVarint((number << 3) | 0))
        output.append(encodeVarint(value))
    }

    private static func appendLengthDelimitedField(number: UInt64, value: Data, to output: inout Data) {
        output.append(encodeVarint((number << 3) | 2))
        output.append(encodeVarint(UInt64(value.count)))
        output.append(value)
    }
}
