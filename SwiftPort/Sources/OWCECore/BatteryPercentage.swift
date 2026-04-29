import Foundation

public enum BatteryPercentageMode: String, Sendable {
    case boardReported
    case voltageCalculated
    case boardAndVoltage

    public static let allCases: [BatteryPercentageMode] = [
        .boardReported,
        .voltageCalculated,
        .boardAndVoltage
    ]

    public var displayName: String {
        switch self {
        case .boardReported:
            "Board Reported"
        case .voltageCalculated:
            "Voltage Calculated"
        case .boardAndVoltage:
            "Board and Voltage"
        }
    }
}

public struct BatteryVoltageProfile: Equatable, Sendable {
    public var emptyVoltage: Float
    public var fullVoltage: Float

    public init(emptyVoltage: Float, fullVoltage: Float) {
        self.emptyVoltage = emptyVoltage
        self.fullVoltage = fullVoltage
    }

    public static let fifteenSeriesLithiumIon = BatteryVoltageProfile(emptyVoltage: 45.0, fullVoltage: 63.0)
}

public enum BatteryPercentageCalculator {
    public static func voltagePercentage(voltage: Float, profile: BatteryVoltageProfile) -> UInt16? {
        guard voltage > 0, profile.fullVoltage > profile.emptyVoltage else {
            return nil
        }

        let rawPercentage = ((voltage - profile.emptyVoltage) / (profile.fullVoltage - profile.emptyVoltage)) * 100
        let clampedPercentage = min(max(rawPercentage, 0), 100)
        return UInt16(clampedPercentage.rounded())
    }
}
