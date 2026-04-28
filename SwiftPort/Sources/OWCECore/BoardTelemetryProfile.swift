import Foundation

public enum BoardTelemetryProfile {
    public static let bootstrapReadUUIDs = [
        BoardUUIDs.hardwareRevision,
        BoardUUIDs.firmwareRevision
    ]

    public static let liveSubscriptionUUIDs = [
        BoardUUIDs.batteryPercent,
        BoardUUIDs.tripOdometer,
        BoardUUIDs.rpm,
        BoardUUIDs.statusError,
        BoardUUIDs.temperature,
        BoardUUIDs.currentAmps,
        BoardUUIDs.tripAmpHours,
        BoardUUIDs.tripRegenAmpHours,
        BoardUUIDs.batteryTemperature,
        BoardUUIDs.batteryVoltage,
        BoardUUIDs.rideMode,
        BoardUUIDs.batteryCells
    ]

    public static let initialReadUUIDs = [
        BoardUUIDs.serialNumber,
        BoardUUIDs.batteryPercent,
        BoardUUIDs.batterySerial,
        BoardUUIDs.tripOdometer,
        BoardUUIDs.rpm,
        BoardUUIDs.lightMode,
        BoardUUIDs.lightsFront,
        BoardUUIDs.lightsBack,
        BoardUUIDs.temperature,
        BoardUUIDs.currentAmps,
        BoardUUIDs.tripAmpHours,
        BoardUUIDs.tripRegenAmpHours,
        BoardUUIDs.batteryTemperature,
        BoardUUIDs.batteryVoltage,
        BoardUUIDs.lifetimeOdometer,
        BoardUUIDs.lifetimeAmpHours,
        BoardUUIDs.rideMode,
        BoardUUIDs.lastErrorCode
    ]
}
