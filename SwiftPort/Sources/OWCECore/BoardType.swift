import Foundation

public enum BoardType: Equatable, Sendable {
    case unknown
    case v1
    case plus
    case xr
    case pint
    case pintX
    case gt

    public var shortName: String {
        switch self {
        case .unknown: ""
        case .v1: "V1"
        case .plus: "Plus"
        case .xr: "XR"
        case .pint: "Pint"
        case .pintX: "Pint X"
        case .gt: "GT"
        }
    }

    public var longName: String {
        switch self {
        case .unknown: ""
        case .v1: "Onewheel V1"
        case .plus: "Onewheel+"
        case .xr: "Onewheel+ XR"
        case .pint: "Onewheel Pint"
        case .pintX: "Onewheel Pint X"
        case .gt: "Onewheel GT"
        }
    }

    public var wheelCircumferenceMillimeters: Float {
        switch self {
        case .v1, .plus, .xr, .gt:
            917.66
        case .pint, .pintX:
            837.86
        case .unknown:
            0
        }
    }

    public var defaultBatteryCellCount: Int {
        switch self {
        case .v1, .plus:
            16
        case .xr, .pint, .pintX:
            15
        case .gt:
            18
        case .unknown:
            0
        }
    }

    public static func fromHardwareRevision(_ revision: UInt16) -> BoardType {
        switch revision {
        case 1...2999:
            .v1
        case 3000...3999:
            .plus
        case 4000...4999:
            .xr
        case 5000...5999:
            .pint
        case 6000...6999:
            .gt
        case 7000...7999:
            .pintX
        default:
            .unknown
        }
    }
}
