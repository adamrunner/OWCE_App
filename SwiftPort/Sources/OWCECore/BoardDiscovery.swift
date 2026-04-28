import Foundation

public struct BoardDiscovery: Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var isAvailable: Bool

    public init(id: String, name: String, isAvailable: Bool = true) {
        self.id = id
        self.name = name
        self.isAvailable = isAvailable
    }
}
