import SwiftUI
import OWCECore

struct BoardDashboardView: View {
    let state: BoardState
    let unlockMessage: String?
    let unlockInstructions: [String]
    let disconnect: () -> Void

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(state.name)
                            .font(.headline)
                        Text(state.boardType.longName.isEmpty ? "Unknown board" : state.boardType.longName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("Disconnect", role: .destructive, action: disconnect)
                        .buttonStyle(.borderless)
                }

                if let unlockMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(unlockMessage)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)

                        ForEach(Array(unlockInstructions.enumerated()), id: \.offset) { index, instruction in
                            HStack(alignment: .top, spacing: 8) {
                                Text("\(index + 1).")
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(instruction)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 12) {
                    MetricCell(title: "Speed", value: speedText)
                    MetricCell(title: "Battery", value: "\(state.batteryPercent)%")
                    MetricCell(title: "Voltage", value: String(format: "%.1f V", state.batteryVoltage))
                    MetricCell(title: "Ride Mode", value: state.rideModeName)
                    MetricCell(title: "Current", value: String(format: "%.2f A", state.currentAmps))
                    MetricCell(title: "RSSI", value: "\(state.rssi)")
                    MetricCell(title: "Serial", value: "\(state.serialNumber)")
                    MetricCell(title: "Hardware", value: "\(state.hardwareRevision)")
                    MetricCell(title: "Firmware", value: "\(state.firmwareRevision)")
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Connected")
        }
    }

    private var speedText: String {
        String(format: "%.1f mph", state.speedMetersPerSecond * 2.23693629)
    }
}

private struct MetricCell: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.body.monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    List {
        BoardDashboardView(
            state: BoardState(id: "demo", name: "ow123456", isAvailable: true, boardType: .xr),
            unlockMessage: nil,
            unlockInstructions: [],
            disconnect: {}
        )
    }
}
