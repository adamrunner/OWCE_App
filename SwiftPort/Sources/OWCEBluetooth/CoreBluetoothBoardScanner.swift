import Foundation
@preconcurrency import CoreBluetooth
import OWCECore

public enum BluetoothAvailability: Equatable, Sendable {
    case unknown
    case resetting
    case unsupported
    case unauthorized
    case poweredOff
    case poweredOn
}

public struct BluetoothBoard: Identifiable {
    public let discovery: BoardDiscovery
    public let peripheral: CBPeripheral
    public let rssi: Int

    public var id: String {
        discovery.id
    }

    public var name: String {
        discovery.name
    }
}

extension BluetoothBoard: @unchecked Sendable {}

public final class CoreBluetoothBoardScanner: NSObject {
    public var onAvailabilityChanged: ((BluetoothAvailability) -> Void)?
    public var onBoardDiscovered: ((BluetoothBoard) -> Void)?
    public var onBoardDisconnected: ((CoreBluetoothBoardSession, Error?) -> Void)?
    public var onError: ((String) -> Void)?

    public private(set) var isScanning = false

    private var centralManager: CBCentralManager?
    private let queue = DispatchQueue(label: "app.owce.bluetooth.scanner")
    private var sessions: [UUID: CoreBluetoothBoardSession] = [:]

    public override init() {
        super.init()
    }

    public func startScanning() {
        if centralManager == nil {
            centralManager = CBCentralManager(delegate: self, queue: queue)
            return
        }

        guard let centralManager else {
            return
        }

        switch centralManager.state {
        case .poweredOn:
            scanIfPossible(using: centralManager)
        case .poweredOff:
            emitError("Bluetooth is currently turned off.")
        case .unauthorized:
            emitError("Bluetooth permission is disabled for OWCE.")
        case .unsupported:
            emitError("Bluetooth scanning is not supported on this device.")
        case .resetting:
            emitError("Bluetooth is resetting. Try again shortly.")
        case .unknown:
            break
        @unknown default:
            emitError("Bluetooth is in an unknown state.")
        }
    }

    public func stopScanning() {
        centralManager?.stopScan()
        isScanning = false
    }

    public func connect(to board: BluetoothBoard) async throws -> CoreBluetoothBoardSession {
        guard let centralManager else {
            throw BoardSessionError.centralManagerUnavailable
        }

        let session = CoreBluetoothBoardSession(
            discovery: board.discovery,
            peripheral: board.peripheral,
            centralManager: centralManager
        )
        sessions[board.peripheral.identifier] = session

        do {
            return try await session.connect()
        } catch {
            sessions.removeValue(forKey: board.peripheral.identifier)
            throw error
        }
    }

    private func scanIfPossible(using centralManager: CBCentralManager) {
        guard !centralManager.isScanning else {
            isScanning = true
            return
        }

        centralManager.scanForPeripherals(
            withServices: [CBUUID(nsuuid: BoardUUIDs.service)],
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
        isScanning = true
    }
}

extension CoreBluetoothBoardScanner: @unchecked Sendable {}

extension CoreBluetoothBoardScanner: CBCentralManagerDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let availability = BluetoothAvailability(central.state)
        emitAvailabilityChanged(availability)

        switch central.state {
        case .poweredOn:
            scanIfPossible(using: central)
        case .poweredOff:
            stopScanning()
            emitError("Unable to scan for boards, Bluetooth is currently disabled.")
        case .unauthorized:
            stopScanning()
            emitError("Unable to scan for boards without Bluetooth permission.")
        case .unsupported:
            stopScanning()
            emitError("Bluetooth scanning is not supported on this device.")
        case .resetting, .unknown:
            stopScanning()
        @unknown default:
            stopScanning()
        }
    }

    public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let discovery = BoardDiscovery(
            id: peripheral.identifier.uuidString,
            name: peripheral.name ?? "Onewheel",
            isAvailable: true
        )

        emitBoardDiscovered(
            BluetoothBoard(
                discovery: discovery,
                peripheral: peripheral,
                rssi: RSSI.intValue
            )
        )
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        sessions[peripheral.identifier]?.handleConnected()
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        let session = sessions.removeValue(forKey: peripheral.identifier)
        session?.handleConnectionFailed(error)
    }

    public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        let session = sessions.removeValue(forKey: peripheral.identifier)
        session?.handleDisconnected(error)

        if let session {
            emitBoardDisconnected(session, error: error)
        }
    }

    private func emitAvailabilityChanged(_ availability: BluetoothAvailability) {
        Task { @MainActor in
            onAvailabilityChanged?(availability)
        }
    }

    private func emitBoardDiscovered(_ board: BluetoothBoard) {
        Task { @MainActor in
            onBoardDiscovered?(board)
        }
    }

    private func emitBoardDisconnected(_ session: CoreBluetoothBoardSession, error: Error?) {
        Task { @MainActor in
            onBoardDisconnected?(session, error)
        }
    }

    private func emitError(_ message: String) {
        Task { @MainActor in
            onError?(message)
        }
    }
}

private extension BluetoothAvailability {
    init(_ state: CBManagerState) {
        switch state {
        case .unknown:
            self = .unknown
        case .resetting:
            self = .resetting
        case .unsupported:
            self = .unsupported
        case .unauthorized:
            self = .unauthorized
        case .poweredOff:
            self = .poweredOff
        case .poweredOn:
            self = .poweredOn
        @unknown default:
            self = .unknown
        }
    }
}
