import Foundation

public struct BatteryCells: Equatable, Sendable {
    public private(set) var cellCount: Int = 0
    public private(set) var ignoredCells: Set<UInt> = []
    public private(set) var voltagesByCell: [UInt: Float] = [:]

    public init() {}

    public var lowestVoltage: Float? {
        voltagesByCell.values.min()
    }

    public var highestVoltage: Float? {
        voltagesByCell.values.max()
    }

    public var averageVoltage: Float? {
        guard !voltagesByCell.isEmpty else { return nil }
        return voltagesByCell.values.reduce(0, +) / Float(voltagesByCell.count)
    }

    public mutating func configure(for boardType: BoardType) {
        cellCount = boardType.defaultBatteryCellCount
        ignoredCells.removeAll()

        if boardType == .xr || boardType == .pint || boardType == .pintX {
            ignoreCell(15)
        }
    }

    public mutating func ignoreCell(_ cellID: UInt) {
        ignoredCells.insert(cellID)
    }

    public mutating func setCell(_ cellID: UInt, voltage: Float) {
        if cellCount == 15 && cellID >= 15 {
            return
        }

        voltagesByCell[cellID] = voltage
    }
}
