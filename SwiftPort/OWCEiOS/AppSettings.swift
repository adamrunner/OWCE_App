import Foundation
import OWCECore

@MainActor
final class AppSettings: ObservableObject {
    @Published var batteryPercentageMode: BatteryPercentageMode {
        didSet {
            defaults.set(batteryPercentageMode.rawValue, forKey: Keys.batteryPercentageMode)
        }
    }

    @Published var batteryEmptyVoltage: Double {
        didSet {
            defaults.set(batteryEmptyVoltage, forKey: Keys.batteryEmptyVoltage)
        }
    }

    @Published var batteryFullVoltage: Double {
        didSet {
            defaults.set(batteryFullVoltage, forKey: Keys.batteryFullVoltage)
        }
    }

    @Published var recordsRideLocation: Bool {
        didSet {
            defaults.set(recordsRideLocation, forKey: Keys.recordsRideLocation)
        }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let modeRawValue = defaults.string(forKey: Keys.batteryPercentageMode)
        batteryPercentageMode = modeRawValue
            .flatMap(BatteryPercentageMode.init(rawValue:))
            ?? .boardReported

        if defaults.object(forKey: Keys.batteryEmptyVoltage) == nil {
            batteryEmptyVoltage = Double(BatteryVoltageProfile.fifteenSeriesLithiumIon.emptyVoltage)
        } else {
            batteryEmptyVoltage = defaults.double(forKey: Keys.batteryEmptyVoltage)
        }

        if defaults.object(forKey: Keys.batteryFullVoltage) == nil {
            batteryFullVoltage = Double(BatteryVoltageProfile.fifteenSeriesLithiumIon.fullVoltage)
        } else {
            batteryFullVoltage = defaults.double(forKey: Keys.batteryFullVoltage)
        }

        recordsRideLocation = defaults.bool(forKey: Keys.recordsRideLocation)
    }

    var batteryVoltageProfile: BatteryVoltageProfile {
        BatteryVoltageProfile(
            emptyVoltage: Float(batteryEmptyVoltage),
            fullVoltage: Float(batteryFullVoltage)
        )
    }

    func resetBatteryVoltageProfile() {
        batteryEmptyVoltage = Double(BatteryVoltageProfile.fifteenSeriesLithiumIon.emptyVoltage)
        batteryFullVoltage = Double(BatteryVoltageProfile.fifteenSeriesLithiumIon.fullVoltage)
    }
}

private enum Keys {
    static let batteryPercentageMode = "batteryPercentageMode"
    static let batteryEmptyVoltage = "batteryEmptyVoltage"
    static let batteryFullVoltage = "batteryFullVoltage"
    static let recordsRideLocation = "recordsRideLocation"
}
