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
    @Published private(set) var isRecordingRide = false
    @Published private(set) var recordingEventCount = 0
    @Published private(set) var recordingLocationPointCount = 0
    @Published private(set) var recordingFileName: String?
    @Published private(set) var savedRideFiles: [RideRecordingFile] = []
    @Published var errorMessage: String?

    private let scanner = CoreBluetoothBoardScanner()
    private let rideRecorder: RideRecorder?
    private let locationRecorder = RideLocationRecorder()
    private var session: CoreBluetoothBoardSession?
    private var telemetrySession: BoardTelemetrySession?
    private var simulatorDemoTask: Task<Void, Never>?
    private var preRecordingEvents: [BoardLogEvent] = []

    var canRunSimulatorDemo: Bool {
#if targetEnvironment(simulator)
        true
#else
        false
#endif
    }

    init() {
        rideRecorder = try? RideRecorder()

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

        scanner.onBoardRestored = { [weak self] restoredSession in
            Task { @MainActor in
                self?.restore(restoredSession)
            }
        }

        scanner.onBoardDisconnected = { [weak self] _, error in
            Task { @MainActor in
                self?.session = nil
                self?.telemetrySession = nil
                self?.connectedBoardState = nil
                self?.unlockMessage = nil
                self?.unlockInstructions = []
                self?.resetRecordingState()
                self?.refreshSavedRideFiles()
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

        locationRecorder.onLocation = { [weak self] point in
            self?.handle(point)
        }
        locationRecorder.onError = { [weak self] message in
            self?.errorMessage = message
        }

        scanner.prepareForBackgroundRestoration()
        resumeActiveRecordingState()
        refreshSavedRideFiles()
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
                try await startTelemetry(using: connectedSession, statusName: board.name, restored: false)
            } catch {
                errorMessage = error.localizedDescription
                statusText = "Connection failed"
            }
        }
    }

    private func restore(_ restoredSession: CoreBluetoothBoardSession) {
        Task {
            do {
                statusText = "Restoring board connection"
                let connectedSession = try await restoredSession.resumeRestoredConnection()
                try await startTelemetry(using: connectedSession, statusName: connectedSession.discovery.name, restored: true)
            } catch {
                errorMessage = error.localizedDescription
                statusText = "Restore failed"
            }
        }
    }

    func disconnect() {
        Task {
            simulatorDemoTask?.cancel()
            simulatorDemoTask = nil

            do {
                if isRecordingRide {
                    locationRecorder.stop()
                    _ = try await rideRecorder?.stop()
                }
                try await telemetrySession?.disconnect()
            } catch {
                errorMessage = error.localizedDescription
            }

            telemetrySession = nil
            session = nil
            connectedBoardState = nil
            unlockMessage = nil
            unlockInstructions = []
            resetRecordingState()
            statusText = "Disconnected"
        }
    }

    func startRideRecording(recordsLocation: Bool) {
        guard let rideRecorder else {
            errorMessage = "Ride recorder could not access the documents directory."
            return
        }

        Task {
            do {
                let boardName = connectedBoardState?.name ?? "Onewheel"
                let recording = try await rideRecorder.start(boardName: boardName, recordsLocation: recordsLocation)
                isRecordingRide = true
                recordingEventCount = recording.eventCount
                recordingLocationPointCount = recording.locationPointCount ?? 0
                recordingFileName = recording.dataFileURL.lastPathComponent
                refreshSavedRideFiles()

                if recording.routeFileURL != nil {
                    locationRecorder.start()
                }

                for event in preRecordingEvents {
                    if let updatedRecording = try await rideRecorder.record(event) {
                        recordingEventCount = updatedRecording.eventCount
                        recordingLocationPointCount = updatedRecording.locationPointCount ?? recordingLocationPointCount
                    }
                }
                preRecordingEvents.removeAll()

                statusText = "Recording ride"
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func stopRideRecording() {
        guard let rideRecorder else {
            resetRecordingState()
            return
        }

        Task {
            do {
                locationRecorder.stop()
                let recording = try await rideRecorder.stop()
                recordingEventCount = recording?.eventCount ?? recordingEventCount
                recordingLocationPointCount = recording?.locationPointCount ?? recordingLocationPointCount
                isRecordingRide = false
                refreshSavedRideFiles()
                statusText = "Ride recording saved"
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func refreshSavedRideFiles() {
        guard let rideRecorder else {
            savedRideFiles = []
            return
        }

        Task {
            do {
                let files = try await rideRecorder.savedRecordings()
                await MainActor.run {
                    savedRideFiles = files
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                }
            }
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
        resetRecordingState()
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

    private func startTelemetry(
        using connectedSession: CoreBluetoothBoardSession,
        statusName: String,
        restored: Bool
    ) async throws {
        let telemetrySession = BoardTelemetrySession(session: connectedSession)
        telemetrySession.onStateChanged = { [weak self] state in
            self?.connectedBoardState = state
        }
        telemetrySession.onUnlockRequirementChanged = { [weak self] requirement in
            self?.unlockMessage = requirement == .none ? nil : requirement.message
            self?.unlockInstructions = requirement.instructions
        }
        telemetrySession.onBoardEvent = { [weak self] event in
            self?.handle(event)
        }

        self.telemetrySession = telemetrySession
        session = connectedSession
        statusText = restored ? "Restoring \(statusName)" : "Bootstrapping \(statusName)"

        try await telemetrySession.start()
        connectedBoardState = telemetrySession.state
        unlockMessage = telemetrySession.unlockRequirement == .none ? nil : telemetrySession.unlockRequirement.message
        unlockInstructions = telemetrySession.unlockRequirement.instructions
        statusText = isRecordingRide ? "Recording ride" : "Connected to \(statusName)"
    }

    private func resumeActiveRecordingState() {
        guard let rideRecorder else {
            return
        }

        Task {
            guard let recording = await rideRecorder.currentRecording() else {
                return
            }

            await MainActor.run {
                isRecordingRide = true
                recordingEventCount = recording.eventCount
                recordingLocationPointCount = recording.locationPointCount ?? 0
                recordingFileName = recording.dataFileURL.lastPathComponent
                if recording.routeFileURL != nil {
                    locationRecorder.start()
                }
                statusText = "Recording paused"
            }
        }
    }

    private func handle(_ event: BoardLogEvent) {
        guard isRecordingRide else {
            preRecordingEvents.append(event)
            if preRecordingEvents.count > 1000 {
                preRecordingEvents.removeFirst(preRecordingEvents.count - 1000)
            }
            return
        }

        guard let rideRecorder else {
            return
        }

        Task {
            do {
                if let recording = try await rideRecorder.record(event) {
                    await MainActor.run {
                        recordingEventCount = recording.eventCount
                        recordingFileName = recording.dataFileURL.lastPathComponent
                    }
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    isRecordingRide = false
                }
            }
        }
    }

    private func handle(_ point: RideLocationPoint) {
        guard isRecordingRide, let rideRecorder else {
            return
        }

        Task {
            do {
                if let recording = try await rideRecorder.recordLocation(point) {
                    await MainActor.run {
                        recordingLocationPointCount = recording.locationPointCount ?? recordingLocationPointCount
                    }
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    private func resetRecordingState() {
        locationRecorder.stop()
        isRecordingRide = false
        recordingEventCount = 0
        recordingLocationPointCount = 0
        recordingFileName = nil
        preRecordingEvents.removeAll()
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
