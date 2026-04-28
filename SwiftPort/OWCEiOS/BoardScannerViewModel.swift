import Foundation
import OWCEBluetooth
import OWCECore

@MainActor
final class BoardScannerViewModel: ObservableObject {
    @Published private(set) var boards: [BluetoothBoard] = []
    @Published private(set) var isScanning = false
    @Published private(set) var statusText = "Idle"
    @Published private(set) var connectedBoardState: BoardState?
    @Published private(set) var unlockMessage: String?
    @Published private(set) var unlockInstructions: [String] = []
    @Published var errorMessage: String?

    private let scanner = CoreBluetoothBoardScanner()
    private var session: CoreBluetoothBoardSession?
    private var telemetrySession: BoardTelemetrySession?
    private var simulatorDemoTask: Task<Void, Never>?

    var canRunSimulatorDemo: Bool {
#if targetEnvironment(simulator)
        true
#else
        false
#endif
    }

    init() {
        scanner.onAvailabilityChanged = { [weak self] availability in
            Task { @MainActor in
                self?.statusText = availability.displayName
            }
        }

        scanner.onBoardDiscovered = { [weak self] board in
            Task { @MainActor in
                self?.upsert(board)
            }
        }

        scanner.onBoardDisconnected = { [weak self] _, error in
            Task { @MainActor in
                self?.session = nil
                self?.telemetrySession = nil
                self?.connectedBoardState = nil
                self?.unlockMessage = nil
                self?.unlockInstructions = []
                self?.statusText = error == nil ? "Disconnected" : "Disconnected: \(error?.localizedDescription ?? "Unknown error")"
            }
        }

        scanner.onError = { [weak self] message in
            Task { @MainActor in
                self?.errorMessage = message
                self?.statusText = message
                self?.isScanning = false
            }
        }
    }

    func startScanning() {
        statusText = "Scanning"
        isScanning = true
        scanner.startScanning()
    }

    func stopScanning() {
        scanner.stopScanning()
        isScanning = false
        statusText = "Stopped"
    }

    func connect(to board: BluetoothBoard) {
        statusText = "Connecting to \(board.name)"
        simulatorDemoTask?.cancel()
        stopScanning()

        Task {
            do {
                let connectedSession = try await scanner.connect(to: board)
                let telemetrySession = BoardTelemetrySession(session: connectedSession)
                telemetrySession.onStateChanged = { [weak self] state in
                    self?.connectedBoardState = state
                }
                telemetrySession.onUnlockRequirementChanged = { [weak self] requirement in
                    self?.unlockMessage = requirement == .none ? nil : requirement.message
                    self?.unlockInstructions = requirement.instructions
                }

                self.telemetrySession = telemetrySession
                session = connectedSession
                statusText = "Bootstrapping \(board.name)"

                try await telemetrySession.start()
                connectedBoardState = telemetrySession.state
                unlockMessage = telemetrySession.unlockRequirement == .none ? nil : telemetrySession.unlockRequirement.message
                unlockInstructions = telemetrySession.unlockRequirement.instructions
                statusText = "Connected to \(board.name)"
            } catch {
                errorMessage = error.localizedDescription
                statusText = "Connection failed"
            }
        }
    }

    func disconnect() {
        Task {
            simulatorDemoTask?.cancel()
            simulatorDemoTask = nil

            do {
                try await telemetrySession?.disconnect()
            } catch {
                errorMessage = error.localizedDescription
            }

            telemetrySession = nil
            session = nil
            connectedBoardState = nil
            unlockMessage = nil
            unlockInstructions = []
            statusText = "Disconnected"
        }
    }

    func startSimulatorDemo() {
#if targetEnvironment(simulator)
        simulatorDemoTask?.cancel()
        stopScanning()

        var demoState = BoardState(
            id: "simulator-demo-xr",
            name: "ow123456",
            isAvailable: true,
            boardType: .xr
        )
        demoState.hardwareRevision = 4212
        demoState.firmwareRevision = 4144
        demoState.serialNumber = 12345
        demoState.batterySerial = 32109
        demoState.batteryPercent = 84
        demoState.batteryVoltage = 61.8
        demoState.rideMode = RideMode.PlusXR.mission
        demoState.rssi = -52

        connectedBoardState = demoState
        unlockMessage = nil
        unlockInstructions = []
        statusText = "Simulator demo"

        simulatorDemoTask = Task { [weak self] in
            var tick: UInt16 = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(700))
                await MainActor.run {
                    guard var state = self?.connectedBoardState else {
                        return
                    }

                    tick &+= 1
                    state.rpm = 180 + (tick % 80)
                    state.tripOdometer = tick * 3
                    state.currentAmps = tick.isMultiple(of: 9) ? -1.2 : 3.4
                    state.isRegen = state.currentAmps < 0
                    state.controllerTemperature = 89
                    state.motorTemperature = 92
                    state.batteryTemperature = 86
                    self?.connectedBoardState = state
                }
            }
        }
#endif
    }

    private func upsert(_ board: BluetoothBoard) {
        if let index = boards.firstIndex(where: { $0.id == board.id }) {
            boards[index] = board
        } else {
            boards.append(board)
        }
    }
}

private extension BluetoothAvailability {
    var displayName: String {
        switch self {
        case .unknown: "Bluetooth Unknown"
        case .resetting: "Bluetooth Resetting"
        case .unsupported: "Bluetooth Unsupported"
        case .unauthorized: "Bluetooth Unauthorized"
        case .poweredOff: "Bluetooth Off"
        case .poweredOn: "Bluetooth On"
        }
    }
}
