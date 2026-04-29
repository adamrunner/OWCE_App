import Foundation
import Testing
@testable import OWCECore

@Test func hardwareRevisionConfiguresXRBoard() {
    var state = BoardState()

    BoardTelemetryReducer.apply(
        characteristic: BoardUUIDs.hardwareRevision,
        data: littleEndianData(4210),
        to: &state
    )

    #expect(state.hardwareRevision == 4210)
    #expect(state.boardType == .xr)
    #expect(state.wheelCircumferenceMillimeters == 917.66)
    #expect(state.batteryCells.cellCount == 15)
    #expect(state.batteryCells.ignoredCells.contains(15))
    #expect(state.simpleStopEnabled == nil)
}

@Test func hardwareRevisionConfiguresPintSimpleStopDefault() {
    var state = BoardState()

    BoardTelemetryReducer.apply(
        characteristic: BoardUUIDs.hardwareRevision,
        data: littleEndianData(5300),
        to: &state
    )

    #expect(state.boardType == .pint)
    #expect(state.wheelCircumferenceMillimeters == 837.86)
    #expect(state.simpleStopEnabled == false)
}

@Test func decodesBatteryAndTemperatures() {
    var state = BoardState()

    BoardTelemetryReducer.apply(
        characteristic: BoardUUIDs.batteryPercent,
        data: Data([0, 73]),
        to: &state
    )
    BoardTelemetryReducer.apply(
        characteristic: BoardUUIDs.temperature,
        data: Data([88, 91]),
        to: &state
    )

    #expect(state.batteryPercent == 73)
    #expect(state.motorTemperature == 88)
    #expect(state.controllerTemperature == 91)
}

@Test func decodesSignedCurrentAmpsAndRegen() {
    var state = BoardState(boardType: .xr)

    BoardTelemetryReducer.apply(
        characteristic: BoardUUIDs.currentAmps,
        data: littleEndianData(65_000),
        to: &state
    )

    #expect(state.currentAmps < 0)
    #expect(state.isRegen)
}

@Test func decodesRideModeName() {
    var state = BoardState(boardType: .gt)

    BoardTelemetryReducer.apply(
        characteristic: BoardUUIDs.rideMode,
        data: littleEndianData(RideMode.GT.highline),
        to: &state
    )

    #expect(state.rideModeName == "Highline")
}

@Test func decodesModernBatteryCellPayload() {
    var state = BoardState(boardType: .xr)
    state.firmwareRevision = 4141

    let cellID: UInt16 = 2
    let millivoltValue: UInt16 = 3_700
    let payload = (cellID << 12) | millivoltValue

    BoardTelemetryReducer.apply(
        characteristic: BoardUUIDs.batteryCells,
        data: littleEndianData(payload),
        to: &state
    )

    #expect(state.batteryCells.voltagesByCell[2] == 4.07)
}

@Test func calculatesBatteryPercentageFromVoltage() {
    let profile = BatteryVoltageProfile(emptyVoltage: 45.0, fullVoltage: 63.0)

    #expect(BatteryPercentageCalculator.voltagePercentage(voltage: 45.0, profile: profile) == 0)
    #expect(BatteryPercentageCalculator.voltagePercentage(voltage: 54.0, profile: profile) == 50)
    #expect(BatteryPercentageCalculator.voltagePercentage(voltage: 63.0, profile: profile) == 100)
}

@Test func clampsBatteryPercentageFromVoltage() {
    let profile = BatteryVoltageProfile(emptyVoltage: 45.0, fullVoltage: 63.0)

    #expect(BatteryPercentageCalculator.voltagePercentage(voltage: 40.0, profile: profile) == 0)
    #expect(BatteryPercentageCalculator.voltagePercentage(voltage: 68.0, profile: profile) == 100)
    #expect(BatteryPercentageCalculator.voltagePercentage(voltage: 50.0, profile: BatteryVoltageProfile(emptyVoltage: 60.0, fullVoltage: 45.0)) == nil)
}

private func littleEndianData(_ value: UInt16) -> Data {
    Data([UInt8(value & 0x00FF), UInt8((value & 0xFF00) >> 8)])
}
