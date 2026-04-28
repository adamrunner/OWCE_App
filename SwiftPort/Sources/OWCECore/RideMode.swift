import Foundation

public enum RideMode {
    public enum V1 {
        public static let classic: UInt16 = 1
        public static let extreme: UInt16 = 2
        public static let elevated: UInt16 = 3
    }

    public enum PlusXR {
        public static let sequoia: UInt16 = 4
        public static let cruz: UInt16 = 5
        public static let mission: UInt16 = 6
        public static let elevated: UInt16 = 7
        public static let delirium: UInt16 = 8
        public static let custom: UInt16 = 9
    }

    public enum Pint {
        public static let redwood: UInt16 = 5
        public static let pacific: UInt16 = 6
        public static let elevated: UInt16 = 7
        public static let skyline: UInt16 = 8
    }

    public enum GT {
        public static let bay: UInt16 = 3
        public static let roam: UInt16 = 4
        public static let flow: UInt16 = 5
        public static let highline: UInt16 = 6
        public static let elevated: UInt16 = 7
        public static let apex: UInt16 = 8
        public static let custom: UInt16 = 9
    }

    public static func name(for value: UInt16, boardType: BoardType) -> String {
        switch boardType {
        case .v1:
            switch value {
            case V1.classic: "Classic"
            case V1.extreme: "Extreme"
            case V1.elevated: "Elevated"
            default: "Unknown"
            }
        case .plus, .xr:
            switch value {
            case PlusXR.sequoia: "Sequoia"
            case PlusXR.cruz: "Cruz"
            case PlusXR.mission: "Mission"
            case PlusXR.elevated: "Elevated"
            case PlusXR.delirium: "Delirium"
            case PlusXR.custom: "Custom"
            default: "Unknown"
            }
        case .pint, .pintX:
            switch value {
            case Pint.redwood: "Redwood"
            case Pint.pacific: "Pacific"
            case Pint.elevated: "Elevated"
            case Pint.skyline: "Skyline"
            default: "Unknown"
            }
        case .gt:
            switch value {
            case GT.bay: "Bay"
            case GT.roam: "Roam"
            case GT.flow: "Flow"
            case GT.highline: "Highline"
            case GT.elevated: "Elevated"
            case GT.apex: "Apex"
            case GT.custom: "Custom"
            default: "Unknown"
            }
        case .unknown:
            "Unknown"
        }
    }
}
