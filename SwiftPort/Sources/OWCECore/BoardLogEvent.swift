import Foundation

public struct BoardLogEvent: Equatable, Sendable {
    public var uuid: String
    public var timestamp: Int64
    public var data: Data

    public init(uuid: String, timestamp: Int64 = Date.epochMilliseconds, data: Data) {
        self.uuid = uuid
        self.timestamp = timestamp
        self.data = data
    }
}

extension Date {
    public static var epochMilliseconds: Int64 {
        Int64(Date().timeIntervalSince1970 * 1000)
    }
}
