import SwiftUI
import OWCECore

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Battery Display", selection: $settings.batteryPercentageMode) {
                        ForEach(BatteryPercentageMode.allCases, id: \.rawValue) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                } header: {
                    Text("Dashboard")
                }

                Section {
                    TextField("Empty Voltage", value: $settings.batteryEmptyVoltage, format: .number.precision(.fractionLength(1)))
                        .keyboardType(.decimalPad)
                    TextField("Full Voltage", value: $settings.batteryFullVoltage, format: .number.precision(.fractionLength(1)))
                        .keyboardType(.decimalPad)

                    Button("Reset 15s Li-ion Defaults") {
                        settings.resetBatteryVoltageProfile()
                    }
                } header: {
                    Text("Voltage Battery Profile")
                } footer: {
                    Text("Voltage calculated charge uses this range and is shown as an estimate. Adjust these values for upgraded battery packs.")
                }

                Section {
                    Toggle("Record Route", isOn: $settings.recordsRideLocation)
                } header: {
                    Text("Ride Recording")
                } footer: {
                    Text("When enabled, ride recordings include a separate GPS route sidecar file. Location permission is requested when recording starts.")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppSettings())
}
