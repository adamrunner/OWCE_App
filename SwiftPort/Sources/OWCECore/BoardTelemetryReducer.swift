import Foundation

public enum BoardTelemetryReducer {
    public static func apply(characteristic uuid: String, data: Data, to state: inout BoardState) {
        let normalizedUUID = uuid.uppercased()

        guard data.count == 2 else {
            return
        }

        if normalizedUUID == BoardUUIDs.temperature {
            state.motorTemperature = Float(data[0])
            state.controllerTemperature = Float(data[1])
            return
        }

        if normalizedUUID == BoardUUIDs.batteryTemperature {
            if state.boardType == .v1 || state.boardType == .plus {
                state.batteryTemperature = Float(data[1])
            } else {
                state.batteryTemperature = Float(data[0])
            }
            return
        }

        if normalizedUUID == BoardUUIDs.batteryPercent {
            if data[0] > 0 {
                state.batteryPercent = UInt16(data[0])
            } else if data[1] > 0 {
                state.batteryPercent = UInt16(data[1])
            }
            return
        }

        let value = UInt16(littleEndianBytes: data)

        switch normalizedUUID {
        case BoardUUIDs.serialNumber:
            state.serialNumber = value
        case BoardUUIDs.batteryLow5:
            state.batteryLow5 = value
        case BoardUUIDs.batteryLow20:
            state.batteryLow20 = value
        case BoardUUIDs.batterySerial:
            state.batterySerial = value
        case BoardUUIDs.pitch:
            state.pitch = 0.1 * Float(1800 - Int(value))
        case BoardUUIDs.roll:
            state.roll = 0.1 * Float(1800 - Int(value))
        case BoardUUIDs.yaw:
            state.yaw = 0.1 * Float(1800 - Int(value))
        case BoardUUIDs.tripOdometer:
            state.tripOdometer = value
        case BoardUUIDs.rpm:
            state.rpm = value
        case BoardUUIDs.rideMode:
            state.rideMode = value
        case BoardUUIDs.lightMode:
            state.lightMode = value == 1
        case BoardUUIDs.lightsFront:
            state.frontLightMode = value
        case BoardUUIDs.lightsBack:
            state.rearLightMode = value
        case BoardUUIDs.statusError:
            state.statusError = value
        case BoardUUIDs.firmwareRevision:
            state.firmwareRevision = value
        case BoardUUIDs.currentAmps:
            applyCurrentAmps(value, to: &state)
        case BoardUUIDs.tripAmpHours:
            state.tripAmpHours = Float(value) * (state.boardType == .v1 ? 0.00009 : 0.00018)
        case BoardUUIDs.tripRegenAmpHours:
            state.tripRegenAmpHours = Float(value) * (state.boardType == .v1 ? 0.00009 : 0.00018)
        case BoardUUIDs.batteryVoltage:
            state.batteryVoltage = 0.1 * Float(value)
        case BoardUUIDs.safetyHeadroom:
            state.safetyHeadroom = value
        case BoardUUIDs.hardwareRevision:
            applyHardwareRevision(value, to: &state)
        case BoardUUIDs.lifetimeOdometer:
            state.lifetimeOdometer = value
        case BoardUUIDs.lifetimeAmpHours:
            state.lifetimeAmpHours = value
        case BoardUUIDs.batteryCells:
            applyBatteryCell(value, rawData: data, to: &state)
        default:
            break
        }
    }

    private static func applyCurrentAmps(_ value: UInt16, to state: inout BoardState) {
        guard state.boardType != .unknown else {
            return
        }

        let scaleFactor: Float = switch state.boardType {
        case .v1:
            0.0009
        case .plus:
            0.0018
        case .xr, .pint, .pintX, .gt:
            0.002
        case .unknown:
            0
        }

        let signedValue = value > 32767 ? Int(value) - 65536 : Int(value)
        state.currentAmps = Float(signedValue) * scaleFactor
        state.isRegen = state.currentAmps < 0
    }

    private static func applyHardwareRevision(_ value: UInt16, to state: inout BoardState) {
        state.hardwareRevision = value
        state.boardType = BoardType.fromHardwareRevision(value)
        state.wheelCircumferenceMillimeters = state.boardType.wheelCircumferenceMillimeters
        state.batteryCells.configure(for: state.boardType)

        switch state.boardType {
        case .v1, .plus, .xr:
            state.simpleStopEnabled = nil
        case .pint, .pintX, .gt:
            if state.simpleStopEnabled == nil {
                state.simpleStopEnabled = false
            }
        case .unknown:
            break
        }
    }

    private static func applyBatteryCell(_ value: UInt16, rawData: Data, to state: inout BoardState) {
        if state.firmwareRevision >= 4141 {
            let cellID = UInt((value & 0xF000) >> 12)
            let voltage = Float(value & 0x0FFF) * 0.0011
            state.batteryCells.setCell(cellID, voltage: voltage)
        } else {
            let cellID = UInt(rawData[1])
            let voltage = Float(rawData[0]) * 0.02
            state.batteryCells.setCell(cellID, voltage: voltage)
        }
    }
}

private extension UInt16 {
    init(littleEndianBytes data: Data) {
        precondition(data.count == 2)
        self = UInt16(data[0]) | (UInt16(data[1]) << 8)
    }
}
