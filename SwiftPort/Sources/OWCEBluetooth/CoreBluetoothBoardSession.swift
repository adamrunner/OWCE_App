import Foundation
@preconcurrency import CoreBluetooth
import OWCECore

public enum BoardSessionError: Error, Equatable {
    case centralManagerUnavailable
    case peripheralUnavailable
    case serviceNotFound
    case characteristicNotFound(String)
    case operationAlreadyPending(String)
    case disconnected
    case bluetoothError(String)
}

public final class CoreBluetoothBoardSession: NSObject {
    public let discovery: BoardDiscovery
    public let peripheral: CBPeripheral

    public var onValueChanged: ((String, Data) -> Void)?
    public var onRSSIUpdated: ((Int) -> Void)?
    public var onDisconnected: ((Error?) -> Void)?

    private weak var centralManager: CBCentralManager?
    private var service: CBService?
    private var characteristics: [CBUUID: CBCharacteristic] = [:]
    private var notifyList = Set<CBUUID>()

    private var connectionContinuation: CheckedContinuation<CoreBluetoothBoardSession, Error>?
    private var disconnectContinuation: CheckedContinuation<Void, Error>?
    private var readContinuations: [CBUUID: CheckedContinuation<Data, Error>] = [:]
    private var writeContinuations: [CBUUID: CheckedContinuation<Data?, Error>] = [:]
    private var notificationContinuations: [CBUUID: CheckedContinuation<Void, Error>] = [:]

    init(discovery: BoardDiscovery, peripheral: CBPeripheral, centralManager: CBCentralManager) {
        self.discovery = discovery
        self.peripheral = peripheral
        self.centralManager = centralManager
        super.init()
        self.peripheral.delegate = self
    }

    public var isConnected: Bool {
        peripheral.state == .connected
    }

    public func resumeRestoredConnection() async throws -> CoreBluetoothBoardSession {
        switch peripheral.state {
        case .connected:
            if !characteristics.isEmpty {
                return self
            }

            return try await withCheckedThrowingContinuation { continuation in
                connectionContinuation = continuation
                handleConnected()
            }
        case .connecting:
            return try await withCheckedThrowingContinuation { continuation in
                connectionContinuation = continuation
            }
        case .disconnected:
            return try await connect()
        case .disconnecting:
            throw BoardSessionError.disconnected
        @unknown default:
            throw BoardSessionError.peripheralUnavailable
        }
    }

    public func connect() async throws -> CoreBluetoothBoardSession {
        guard let centralManager else {
            throw BoardSessionError.centralManagerUnavailable
        }

        if peripheral.state == .connected && !characteristics.isEmpty {
            return self
        }

        return try await withCheckedThrowingContinuation { continuation in
            connectionContinuation = continuation
            centralManager.connect(
                peripheral,
                options: [CBConnectPeripheralOptionNotifyOnDisconnectionKey: true]
            )
        }
    }

    public func disconnect() async throws {
        guard let centralManager else {
            throw BoardSessionError.centralManagerUnavailable
        }

        if peripheral.state == .disconnected {
            return
        }

        try await withCheckedThrowingContinuation { continuation in
            disconnectContinuation = continuation
            centralManager.cancelPeripheralConnection(peripheral)
        }
    }

    public func readValue(_ characteristicUUID: String) async throws -> Data {
        let cbuuid = CBUUID(string: characteristicUUID)
        guard let characteristic = characteristics[cbuuid] else {
            throw BoardSessionError.characteristicNotFound(characteristicUUID)
        }
        guard readContinuations[cbuuid] == nil else {
            throw BoardSessionError.operationAlreadyPending(characteristicUUID)
        }

        return try await withCheckedThrowingContinuation { continuation in
            readContinuations[cbuuid] = continuation
            peripheral.readValue(for: characteristic)
        }
    }

    @discardableResult
    public func writeValue(
        _ characteristicUUID: String,
        data: Data,
        overrideExistingQueue: Bool = false
    ) async throws -> Data? {
        let cbuuid = CBUUID(string: characteristicUUID)
        guard let characteristic = characteristics[cbuuid] else {
            throw BoardSessionError.characteristicNotFound(characteristicUUID)
        }

        if overrideExistingQueue {
            writeContinuations.removeValue(forKey: cbuuid)
        } else if writeContinuations[cbuuid] != nil {
            throw BoardSessionError.operationAlreadyPending(characteristicUUID)
        }

        let payload = transportData(for: cbuuid, appData: data)

        return try await withCheckedThrowingContinuation { continuation in
            writeContinuations[cbuuid] = continuation
            peripheral.writeValue(payload, for: characteristic, type: .withResponse)
        }
    }

    public func subscribeValue(_ characteristicUUID: String) async throws {
        let cbuuid = CBUUID(string: characteristicUUID)
        guard let characteristic = characteristics[cbuuid] else {
            throw BoardSessionError.characteristicNotFound(characteristicUUID)
        }

        guard notificationContinuations[cbuuid] == nil else {
            throw BoardSessionError.operationAlreadyPending(characteristicUUID)
        }

        try await withCheckedThrowingContinuation { continuation in
            notificationContinuations[cbuuid] = continuation
            notifyList.insert(cbuuid)
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    public func unsubscribeValue(_ characteristicUUID: String) async throws {
        let cbuuid = CBUUID(string: characteristicUUID)
        guard let characteristic = characteristics[cbuuid] else {
            throw BoardSessionError.characteristicNotFound(characteristicUUID)
        }

        guard notificationContinuations[cbuuid] == nil else {
            throw BoardSessionError.operationAlreadyPending(characteristicUUID)
        }

        try await withCheckedThrowingContinuation { continuation in
            notificationContinuations[cbuuid] = continuation
            notifyList.remove(cbuuid)
            peripheral.setNotifyValue(false, for: characteristic)
        }
    }

    public func requestRSSIUpdate() {
        peripheral.readRSSI()
    }

    func handleConnected() {
        peripheral.delegate = self
        peripheral.discoverServices([CBUUID(nsuuid: BoardUUIDs.service)])
    }

    func handleConnectionFailed(_ error: Error?) {
        let sessionError = error.map { BoardSessionError.bluetoothError($0.localizedDescription) } ?? .peripheralUnavailable
        connectionContinuation?.resume(throwing: sessionError)
        connectionContinuation = nil
    }

    func handleDisconnected(_ error: Error?) {
        let sessionError = error.map { BoardSessionError.bluetoothError($0.localizedDescription) } ?? BoardSessionError.disconnected

        connectionContinuation?.resume(throwing: sessionError)
        connectionContinuation = nil

        disconnectContinuation?.resume(returning: ())
        disconnectContinuation = nil

        for continuation in readContinuations.values {
            continuation.resume(throwing: sessionError)
        }
        readContinuations.removeAll()

        for continuation in writeContinuations.values {
            continuation.resume(throwing: sessionError)
        }
        writeContinuations.removeAll()

        for continuation in notificationContinuations.values {
            continuation.resume(throwing: sessionError)
        }
        notificationContinuations.removeAll()

        emitDisconnected(error)
    }

    private func appData(for cbuuid: CBUUID, transportData: Data?) -> Data {
        guard let transportData else {
            return Data()
        }

        if cbuuid == CBUUID(string: BoardUUIDs.serialRead) || cbuuid == CBUUID(string: BoardUUIDs.serialWrite) {
            return transportData
        }

        return Data(transportData.reversed())
    }

    private func transportData(for cbuuid: CBUUID, appData: Data) -> Data {
        if cbuuid == CBUUID(string: BoardUUIDs.serialRead) || cbuuid == CBUUID(string: BoardUUIDs.serialWrite) {
            return appData
        }

        return Data(appData.reversed())
    }
}

extension CoreBluetoothBoardSession: @unchecked Sendable {}

extension CoreBluetoothBoardSession: CBPeripheralDelegate {
    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            connectionContinuation?.resume(throwing: BoardSessionError.bluetoothError(error.localizedDescription))
            connectionContinuation = nil
            return
        }

        guard let service = peripheral.services?.first(where: { $0.uuid == CBUUID(nsuuid: BoardUUIDs.service) }) else {
            connectionContinuation?.resume(throwing: BoardSessionError.serviceNotFound)
            connectionContinuation = nil
            return
        }

        self.service = service
        peripheral.discoverCharacteristics(nil, for: service)
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let error {
            connectionContinuation?.resume(throwing: BoardSessionError.bluetoothError(error.localizedDescription))
            connectionContinuation = nil
            return
        }

        for characteristic in service.characteristics ?? [] {
            characteristics[characteristic.uuid] = characteristic
        }

        connectionContinuation?.resume(returning: self)
        connectionContinuation = nil
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            let sessionError = BoardSessionError.bluetoothError(error.localizedDescription)
            readContinuations.removeValue(forKey: characteristic.uuid)?.resume(throwing: sessionError)
            return
        }

        let data = appData(for: characteristic.uuid, transportData: characteristic.value)
        let uuidString = characteristic.uuid.uuidString.uppercased()

        if notifyList.contains(characteristic.uuid) {
            emitValueChanged(uuidString, data: data)
        }

        readContinuations.removeValue(forKey: characteristic.uuid)?.resume(returning: data)
    }

    public func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            writeContinuations.removeValue(forKey: characteristic.uuid)?
                .resume(throwing: BoardSessionError.bluetoothError(error.localizedDescription))
            return
        }

        let data = appData(for: characteristic.uuid, transportData: characteristic.value)
        writeContinuations.removeValue(forKey: characteristic.uuid)?.resume(returning: data)
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error {
            notificationContinuations.removeValue(forKey: characteristic.uuid)?
                .resume(throwing: BoardSessionError.bluetoothError(error.localizedDescription))
            return
        }

        notificationContinuations.removeValue(forKey: characteristic.uuid)?.resume(returning: ())
    }

    public func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard error == nil else {
            return
        }

        emitRSSIUpdated(RSSI.intValue)
    }

    private func emitValueChanged(_ uuid: String, data: Data) {
        Task { @MainActor in
            onValueChanged?(uuid, data)
        }
    }

    private func emitRSSIUpdated(_ rssi: Int) {
        Task { @MainActor in
            onRSSIUpdated?(rssi)
        }
    }

    private func emitDisconnected(_ error: Error?) {
        Task { @MainActor in
            onDisconnected?(error)
        }
    }
}
