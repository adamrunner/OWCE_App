import SwiftUI
import OWCECore

struct BoardDashboardView: View {
    let state: BoardState
    let unlockMessage: String?
    let unlockInstructions: [String]
    let isRecordingRide: Bool
    let recordingEventCount: Int
    let recordingLocationPointCount: Int
    let recordingFileName: String?
    let savedRideFiles: [RideRecordingFile]
    let batteryPercentageMode: BatteryPercentageMode
    let batteryVoltageProfile: BatteryVoltageProfile
    let startRecording: () -> Void
    let stopRecording: () -> Void
    let refreshRideFiles: () -> Void
    let disconnect: () -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                DashboardPanel(title: "Connected") {
                    BoardIdentityHeader(state: state, disconnect: disconnect)
                    if let unlockMessage {
                        UnlockNotice(message: unlockMessage, instructions: unlockInstructions)
                    }
                }

                DashboardPanel {
                    PrimaryTelemetry(
                        state: state,
                        batteryPercentageMode: batteryPercentageMode,
                        batteryVoltageProfile: batteryVoltageProfile
                    )
                }

                DashboardPanel(title: "Recording") {
                    RecordingTelemetry(
                        isRecording: isRecordingRide,
                        eventCount: recordingEventCount,
                        locationPointCount: recordingLocationPointCount,
                        fileName: recordingFileName,
                        savedRideFiles: savedRideFiles,
                        startRecording: startRecording,
                        stopRecording: stopRecording,
                        refreshRideFiles: refreshRideFiles
                    )
                }

                DashboardPanel(title: "Battery") {
                    BatteryTelemetry(
                        state: state,
                        batteryPercentageMode: batteryPercentageMode,
                        batteryVoltageProfile: batteryVoltageProfile
                    )
                }

                DashboardPanel(title: "Power") {
                    PowerTelemetry(state: state)
                }

                DashboardPanel(title: "Temperature") {
                    TemperatureTelemetry(state: state)
                }

                DashboardPanel(title: "Ride") {
                    RideTelemetry(state: state)
                }

                DashboardPanel(title: "Diagnostics") {
                    DiagnosticsTelemetry(state: state)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

private struct RecordingTelemetry: View {
    let isRecording: Bool
    let eventCount: Int
    let locationPointCount: Int
    let fileName: String?
    let savedRideFiles: [RideRecordingFile]
    let startRecording: () -> Void
    let stopRecording: () -> Void
    let refreshRideFiles: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(isRecording ? "Recording" : "Not Recording", systemImage: isRecording ? "record.circle.fill" : "record.circle")
                    .foregroundStyle(isRecording ? .red : .secondary)
                    .font(.headline)

                Spacer()

                Button(isRecording ? "Stop" : "Record") {
                    if isRecording {
                        stopRecording()
                    } else {
                        startRecording()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(isRecording ? .red : .blue)
            }

            DetailRow(title: "Events", value: "\(eventCount)", systemImage: "waveform.path.ecg")
            DetailRow(title: "Route Points", value: "\(locationPointCount)", systemImage: "location")
            DetailRow(title: "File", value: fileName ?? "-", systemImage: "doc")

            Divider()

            HStack {
                Text("Saved Ride Files")
                    .font(.subheadline.weight(.semibold))

                Spacer()

                Button {
                    refreshRideFiles()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Refresh saved ride files")
            }

            if savedRideFiles.isEmpty {
                Text("No saved ride files")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 0) {
                    ForEach(savedRideFiles) { file in
                        SavedRideFileRow(file: file)
                    }
                }
            }
        }
    }
}

private struct SavedRideFileRow: View {
    let file: RideRecordingFile

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: file.byteCount == 0 ? "exclamationmark.triangle" : "doc.fill")
                .foregroundStyle(file.byteCount == 0 ? .orange : .secondary)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 2) {
                Text(file.fileName)
                    .font(.caption.monospaced())
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text("\(formatBytes(file.byteCount))\(modifiedText)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if let routeByteCount = file.routeByteCount {
                    Text("Route \(formatBytes(routeByteCount))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            if let routeFileURL = file.routeFileURL {
                ShareLink(item: routeFileURL) {
                    Image(systemName: "map")
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Share route for \(file.fileName)")
            }

            ShareLink(item: file.fileURL) {
                Image(systemName: "square.and.arrow.up")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Share \(file.fileName)")
        }
        .padding(.vertical, 8)
    }

    private var modifiedText: String {
        guard let modifiedDate = file.modifiedDate else {
            return ""
        }

        return " - \(modifiedDate.formatted(date: .abbreviated, time: .shortened))"
    }

    private func formatBytes(_ byteCount: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file)
    }
}

private struct DashboardPanel<Content: View>: View {
    let title: String?
    @ViewBuilder let content: Content

    init(title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 2)
            }

            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct BoardIdentityHeader: View {
    let state: BoardState
    let disconnect: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(state.name)
                    .font(.headline)
                Text(state.boardType.longName.isEmpty ? "Unknown board" : state.boardType.longName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Disconnect", role: .destructive, action: disconnect)
                .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }
}

private struct UnlockNotice: View {
    let message: String
    let instructions: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)

            ForEach(Array(instructions.enumerated()), id: \.offset) { index, instruction in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(index + 1).")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, alignment: .trailing)
                    Text(instruction)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.top, 10)
    }
}

private struct PrimaryTelemetry: View {
    let state: BoardState
    let batteryPercentageMode: BatteryPercentageMode
    let batteryVoltageProfile: BatteryVoltageProfile

    var body: some View {
        let batteryDisplay = BatteryDisplay(
            state: state,
            mode: batteryPercentageMode,
            profile: batteryVoltageProfile
        )

        VStack(spacing: 18) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Speed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(speedValue)
                            .font(.system(size: 52, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text("mph")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(batteryDisplay.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(batteryDisplay.primaryText)
                        .font(.system(size: 34, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    if let secondaryText = batteryDisplay.secondaryText {
                        Text(secondaryText)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            ProgressView(value: Double(batteryDisplay.progressPercent), total: 100)
                .tint(batteryTint(percent: batteryDisplay.progressPercent))

            HStack {
                CompactStat(title: "Ride Mode", value: state.rideModeName)
                Divider()
                CompactStat(title: "Voltage", value: Format.voltage(state.batteryVoltage))
                Divider()
                CompactStat(title: "Current", value: Format.current(state.currentAmps))
            }
        }
        .padding(.vertical, 6)
    }

    private var speedValue: String {
        String(format: "%.1f", state.speedMetersPerSecond * 2.23693629)
    }

    private func batteryTint(percent: UInt16) -> Color {
        if percent <= 20 {
            return .red
        } else if percent <= 40 {
            return .orange
        } else {
            return .green
        }
    }
}

private struct BatteryTelemetry: View {
    let state: BoardState
    let batteryPercentageMode: BatteryPercentageMode
    let batteryVoltageProfile: BatteryVoltageProfile

    var body: some View {
        let batteryDisplay = BatteryDisplay(
            state: state,
            mode: batteryPercentageMode,
            profile: batteryVoltageProfile
        )

        VStack(spacing: 0) {
            DetailRow(title: "Displayed Charge", value: batteryDisplay.primaryText, systemImage: "battery.75percent")
            DetailRow(title: "BMS Reported", value: "\(state.batteryPercent)%", systemImage: "gauge")
            if let voltagePercent = batteryDisplay.voltagePercent {
                DetailRow(title: "Voltage Estimate", value: "\(voltagePercent)%", systemImage: "function")
            }
            DetailRow(title: "Pack Voltage", value: Format.voltage(state.batteryVoltage), systemImage: "bolt.fill")

            if state.batteryCells.voltagesByCell.isEmpty {
                DetailRow(title: "Cell Details", value: "Unavailable", systemImage: "lock")
            } else {
                DetailRow(title: "Reported Cells", value: "\(state.batteryCells.voltagesByCell.count)", systemImage: "rectangle.grid.3x2")
            }

            if let lowest = state.batteryCells.lowestVoltage {
                DetailRow(title: "Lowest Cell", value: Format.voltage(lowest), systemImage: "arrow.down.to.line")
            }
            if let highest = state.batteryCells.highestVoltage {
                DetailRow(title: "Highest Cell", value: Format.voltage(highest), systemImage: "arrow.up.to.line")
            }
            if let average = state.batteryCells.averageVoltage {
                DetailRow(title: "Average Cell", value: Format.voltage(average), systemImage: "equal")
            }
        }
    }
}

private struct BatteryDisplay {
    let reportedPercent: UInt16
    let voltagePercent: UInt16?
    let mode: BatteryPercentageMode

    init(state: BoardState, mode: BatteryPercentageMode, profile: BatteryVoltageProfile) {
        self.reportedPercent = state.batteryPercent
        self.voltagePercent = BatteryPercentageCalculator.voltagePercentage(
            voltage: state.batteryVoltage,
            profile: profile
        )
        self.mode = mode
    }

    var title: String {
        switch mode {
        case .boardReported:
            "Battery"
        case .voltageCalculated:
            "Battery Est."
        case .boardAndVoltage:
            "Battery"
        }
    }

    var primaryPercent: UInt16 {
        switch mode {
        case .boardReported, .boardAndVoltage:
            reportedPercent
        case .voltageCalculated:
            voltagePercent ?? reportedPercent
        }
    }

    var progressPercent: UInt16 {
        min(primaryPercent, 100)
    }

    var primaryText: String {
        "\(primaryPercent)%"
    }

    var secondaryText: String? {
        switch mode {
        case .boardReported:
            nil
        case .voltageCalculated:
            "BMS \(reportedPercent)%"
        case .boardAndVoltage:
            voltagePercent.map { "Voltage \($0)%" }
        }
    }
}

private struct PowerTelemetry: View {
    let state: BoardState

    var body: some View {
        VStack(spacing: 0) {
            DetailRow(
                title: "Current",
                value: Format.current(state.currentAmps),
                systemImage: state.isRegen ? "arrow.counterclockwise" : "bolt"
            )
            DetailRow(title: "Power", value: powerText, systemImage: "gauge.with.dots.needle.50percent")
            DetailRow(title: "Trip Used", value: Format.ampHours(state.tripAmpHours), systemImage: "minus.circle")
            DetailRow(title: "Trip Regen", value: Format.ampHours(state.tripRegenAmpHours), systemImage: "plus.circle")
        }
    }

    private var powerText: String {
        let watts = state.batteryVoltage * state.currentAmps
        return String(format: "%.0f W", watts)
    }
}

private struct TemperatureTelemetry: View {
    let state: BoardState

    var body: some View {
        VStack(spacing: 0) {
            DetailRow(title: "Controller", value: Format.temperature(state.controllerTemperature), systemImage: "cpu")
            DetailRow(title: "Motor", value: Format.temperature(state.motorTemperature), systemImage: "gearshape")
            DetailRow(title: "Battery", value: Format.temperature(state.batteryTemperature), systemImage: "battery.75percent")
        }
    }
}

private struct RideTelemetry: View {
    let state: BoardState

    var body: some View {
        VStack(spacing: 0) {
            DetailRow(title: "Ride Mode", value: state.rideModeName, systemImage: "figure.outdoor.cycle")
            DetailRow(title: "RPM", value: "\(state.rpm)", systemImage: "speedometer")
            DetailRow(title: "Trip Distance", value: Format.distanceMiles(rotations: state.tripOdometer, wheelCircumferenceMillimeters: state.wheelCircumferenceMillimeters), systemImage: "point.topleft.down.curvedto.point.bottomright.up")
            DetailRow(title: "Lifetime Distance", value: Format.odometerMiles(state.lifetimeOdometer), systemImage: "map")
            DetailRow(title: "Simple Stop", value: Format.optionalBool(state.simpleStopEnabled), systemImage: "hand.raised")
        }
    }
}

private struct DiagnosticsTelemetry: View {
    let state: BoardState

    var body: some View {
        VStack(spacing: 0) {
            DetailRow(title: "Device UUID", value: state.id, systemImage: "number")
            DetailRow(title: "Board Serial", value: "\(state.serialNumber)", systemImage: "barcode")
            DetailRow(title: "Battery Serial", value: "\(state.batterySerial)", systemImage: "batteryblock")
            DetailRow(title: "Hardware", value: "\(state.hardwareRevision)", systemImage: "wrench.and.screwdriver")
            DetailRow(title: "Firmware", value: "\(state.firmwareRevision)", systemImage: "memorychip")
            DetailRow(title: "RSSI", value: "\(state.rssi) dBm", systemImage: "antenna.radiowaves.left.and.right")
            DetailRow(title: "Status Error", value: "\(state.statusError)", systemImage: "exclamationmark.circle")
        }
    }
}

private struct DetailRow: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.body)
                .foregroundStyle(.secondary)
                .frame(width: 24)

            Text(title)
                .foregroundStyle(.primary)

            Spacer(minLength: 16)

            Text(value)
                .font(.body.monospacedDigit())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
        }
        .padding(.vertical, 8)
    }
}

private struct CompactStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }
}

private enum Format {
    static func voltage(_ value: Float) -> String {
        if value == 0 {
            return "-"
        }

        return String(format: "%.1f V", value)
    }

    static func current(_ value: Float) -> String {
        String(format: "%.2f A", value)
    }

    static func ampHours(_ value: Float) -> String {
        String(format: "%.3f Ah", value)
    }

    static func temperature(_ celsius: Float) -> String {
        if celsius == 0 {
            return "-"
        }

        let fahrenheit = celsius * 1.8 + 32
        return String(format: "%.0f°F", fahrenheit)
    }

    static func distanceMiles(rotations: UInt16, wheelCircumferenceMillimeters: Float) -> String {
        let kilometers = wheelCircumferenceMillimeters * Float(rotations) * 0.000001
        let miles = kilometers * 0.621371
        return String(format: "%.1f mi", miles)
    }

    static func odometerMiles(_ miles: UInt16) -> String {
        String(format: "%d mi", miles)
    }

    static func optionalBool(_ value: Bool?) -> String {
        guard let value else {
            return "Unavailable"
        }

        return value ? "On" : "Off"
    }
}

#Preview {
    var state = BoardState(id: "A1B2-C3D4", name: "ow123456", isAvailable: true, boardType: .pint)
    state.serialNumber = 12345
    state.batterySerial = 32109
    state.hardwareRevision = 5314
    state.firmwareRevision = 5050
    state.batteryPercent = 74
    state.batteryVoltage = 59.8
    state.currentAmps = 4.24
    state.tripAmpHours = 0.124
    state.tripRegenAmpHours = 0.018
    state.controllerTemperature = 31
    state.motorTemperature = 33
    state.batteryTemperature = 29
    state.rideMode = RideMode.Pint.pacific
    state.rpm = 238
    state.tripOdometer = 540
    state.lifetimeOdometer = 4184
    state.rssi = -49

    return NavigationStack {
        BoardDashboardView(
            state: state,
            unlockMessage: nil,
            unlockInstructions: [],
            isRecordingRide: false,
            recordingEventCount: 0,
            recordingLocationPointCount: 0,
            recordingFileName: nil,
            savedRideFiles: [],
            batteryPercentageMode: .boardAndVoltage,
            batteryVoltageProfile: .fifteenSeriesLithiumIon,
            startRecording: {},
            stopRecording: {},
            refreshRideFiles: {},
            disconnect: {}
        )
        .navigationTitle("OWCE")
    }
}
