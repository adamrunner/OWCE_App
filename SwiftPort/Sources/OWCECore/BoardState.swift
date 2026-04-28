import Foundation

public struct BoardState: Equatable, Sendable {
    public var id: String
    public var name: String
    public var isAvailable: Bool
    public var boardType: BoardType
    public var wheelCircumferenceMillimeters: Float

    public var serialNumber: UInt16 = 0
    public var batteryPercent: UInt16 = 0
    public var batteryLow5: UInt16 = 0
    public var batteryLow20: UInt16 = 0
    public var batterySerial: UInt16 = 0
    public var pitch: Float = 0
    public var roll: Float = 0
    public var yaw: Float = 0
    public var tripOdometer: UInt16 = 0
    public var rpm: UInt16 = 0
    public var statusError: UInt16 = 0
    public var controllerTemperature: Float = 0
    public var motorTemperature: Float = 0
    public var firmwareRevision: UInt16 = 0
    public var currentAmps: Float = 0
    public var isRegen: Bool = false
    public var tripAmpHours: Float = 0
    public var tripRegenAmpHours: Float = 0
    public var batteryTemperature: Float = 0
    public var batteryVoltage: Float = 0
    public var safetyHeadroom: UInt16 = 0
    public var hardwareRevision: UInt16 = 0
    public var lifetimeOdometer: UInt16 = 0
    public var lifetimeAmpHours: UInt16 = 0
    public var rideMode: UInt16 = 0
    public var lightMode: Bool = false
    public var frontLightMode: UInt16 = 0
    public var rearLightMode: UInt16 = 0
    public var simpleStopEnabled: Bool?
    public var batteryCells = BatteryCells()
    public var rssi: Int = 0

    public init(
        id: String = "",
        name: String = "",
        isAvailable: Bool = false,
        boardType: BoardType = .unknown
    ) {
        self.id = id
        self.name = name
        self.isAvailable = isAvailable
        self.boardType = boardType
        self.wheelCircumferenceMillimeters = boardType.wheelCircumferenceMillimeters
    }

    public var rideModeName: String {
        RideMode.name(for: rideMode, boardType: boardType)
    }

    public var speedMetersPerSecond: Float {
        let rotationsPerSecond = Float(rpm) / 60
        return rotationsPerSecond * (wheelCircumferenceMillimeters / 1000)
    }
}
