import Foundation
import OWCECore

public enum BoardUnlockRequirement: Equatable, Sendable {
    case none
    case jumpstart
    case legacyHandshake
    case firmwareLocked

    public var message: String {
        switch self {
        case .none:
            "Ready"
        case .jumpstart:
            "Board requires jumpstart before full telemetry is available."
        case .legacyHandshake:
            "Board requires the legacy Gemini handshake before full telemetry is available."
        case .firmwareLocked:
            "Some telemetry is locked on this board firmware."
        }
    }

    public var instructions: [String] {
        switch self {
        case .jumpstart:
            [
                "Quit OWCE and open the official Onewheel app.",
                "Connect to your board and wait for the ride mode to show.",
                "Force quit the official app, then come back to OWCE."
            ]
        case .legacyHandshake:
            [
                "This board needs the older Gemini handshake before full telemetry is available.",
                "The Swift port can detect this state, but the handshake implementation still needs to be ported."
            ]
        case .firmwareLocked:
            [
                "This firmware locks some telemetry from third-party apps.",
                "Basic board details may still work, but voltage and other fields may be unavailable."
            ]
        case .none:
            []
        }
    }
}

@MainActor
public final class BoardTelemetrySession {
    public private(set) var state: BoardState
    public private(set) var unlockRequirement: BoardUnlockRequirement = .none

    public var onStateChanged: ((BoardState) -> Void)?
    public var onUnlockRequirementChanged: ((BoardUnlockRequirement) -> Void)?
    public var onBoardEvent: ((BoardLogEvent) -> Void)?

    private let session: CoreBluetoothBoardSession

    public init(session: CoreBluetoothBoardSession) {
        self.session = session
        self.state = BoardState(
            id: session.discovery.id,
            name: session.discovery.name,
            isAvailable: session.discovery.isAvailable
        )
    }

    public func start() async throws {
        session.onValueChanged = { [weak self] uuid, data in
            Task { @MainActor in
                self?.ingest(uuid: uuid, data: data)
            }
        }

        session.onRSSIUpdated = { [weak self] rssi in
            Task { @MainActor in
                self?.state.rssi = rssi
                self?.publishState()
            }
        }

        try await readBootstrapValues()
        try await detectUnlockRequirement()
        await subscribeToLiveTelemetry()
        await readInitialTelemetry()
        session.requestRSSIUpdate()
    }

    public func disconnect() async throws {
        try await session.disconnect()
    }

    private func readBootstrapValues() async throws {
        for uuid in BoardTelemetryProfile.bootstrapReadUUIDs {
            let data = try await session.readValue(uuid)
            ingest(uuid: uuid, data: data)
        }
    }

    private func detectUnlockRequirement() async throws {
        guard state.hardwareRevision > 3000 && state.firmwareRevision > 4000 else {
            setUnlockRequirement(.none)
            return
        }

        let rideModeData = try await session.readValue(BoardUUIDs.rideMode)
        ingest(uuid: BoardUUIDs.rideMode, data: rideModeData)

        guard state.rideMode == 0 else {
            setUnlockRequirement(.none)
            return
        }

        if state.firmwareRevision >= 4155 && state.hardwareRevision < 5000 {
            setUnlockRequirement(.firmwareLocked)
        } else if state.firmwareRevision >= 4142 {
            setUnlockRequirement(.jumpstart)
        } else {
            setUnlockRequirement(.legacyHandshake)
        }
    }

    private func subscribeToLiveTelemetry() async {
        for uuid in BoardTelemetryProfile.liveSubscriptionUUIDs {
            do {
                try await session.subscribeValue(uuid)
            } catch {
                // Board firmware varies by model; missing optional characteristics should not stop bring-up.
                continue
            }
        }
    }

    private func readInitialTelemetry() async {
        for uuid in BoardTelemetryProfile.initialReadUUIDs {
            do {
                let data = try await session.readValue(uuid)
                ingest(uuid: uuid, data: data)
            } catch {
                continue
            }
        }
    }

    private func ingest(uuid: String, data: Data) {
        onBoardEvent?(BoardLogEvent(uuid: uuid, data: data))
        BoardTelemetryReducer.apply(characteristic: uuid, data: data, to: &state)
        publishState()
    }

    private func setUnlockRequirement(_ requirement: BoardUnlockRequirement) {
        guard unlockRequirement != requirement else {
            return
        }

        unlockRequirement = requirement
        onUnlockRequirementChanged?(requirement)
    }

    private func publishState() {
        onStateChanged?(state)
    }
}
