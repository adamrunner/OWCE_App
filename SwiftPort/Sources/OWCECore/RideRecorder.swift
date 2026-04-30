import Foundation

public struct RideRecordingInfo: Codable, Equatable, Sendable {
    public var id: UUID
    public var boardName: String
    public var dataFileURL: URL
    public var routeFileURL: URL?
    public var startDate: Date
    public var endDate: Date?
    public var eventCount: Int
    public var locationPointCount: Int?
}

public struct RideRecordingFile: Identifiable, Equatable, Sendable {
    public var id: String { fileName }

    public var fileName: String
    public var fileURL: URL
    public var byteCount: Int64
    public var modifiedDate: Date?
    public var routeFileURL: URL?
    public var routeByteCount: Int64?
}

public actor RideRecorder {
    private let logsDirectoryURL: URL
    private let activeRecordingMetadataURL: URL
    private let flushThreshold: Int
    private var activeRecording: RideRecordingInfo?
    private var bufferedEvents: [BoardLogEvent] = []

    public init(logsDirectoryURL: URL? = nil, flushThreshold: Int = 25) throws {
        if let logsDirectoryURL {
            self.logsDirectoryURL = logsDirectoryURL
        } else {
            let documentsURL = try FileManager.default.url(
                for: .documentDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            self.logsDirectoryURL = documentsURL.appendingPathComponent("past_rides", isDirectory: true)
        }

        self.flushThreshold = flushThreshold
        self.activeRecordingMetadataURL = self.logsDirectoryURL.appendingPathComponent(".active_recording.json")
        try FileManager.default.createDirectory(at: self.logsDirectoryURL, withIntermediateDirectories: true)
        activeRecording = try? Self.loadActiveRecording(from: activeRecordingMetadataURL)
    }

    public var isRecording: Bool {
        activeRecording != nil
    }

    public func start(boardName: String, recordsLocation: Bool = false) throws -> RideRecordingInfo {
        if let activeRecording {
            return activeRecording
        }

        let id = UUID()
        let dataFileURL = logsDirectoryURL.appendingPathComponent("\(id.uuidString.uppercased()).bin")
        let routeFileURL = recordsLocation ? logsDirectoryURL.appendingPathComponent("\(id.uuidString.uppercased()).route.jsonl") : nil
        FileManager.default.createFile(atPath: dataFileURL.path, contents: nil)
        if let routeFileURL {
            FileManager.default.createFile(atPath: routeFileURL.path, contents: nil)
        }

        let recording = RideRecordingInfo(
            id: id,
            boardName: boardName,
            dataFileURL: dataFileURL,
            routeFileURL: routeFileURL,
            startDate: Date(),
            endDate: nil,
            eventCount: 0,
            locationPointCount: routeFileURL == nil ? nil : 0
        )
        activeRecording = recording
        bufferedEvents.removeAll()
        try persistActiveRecording(recording)
        return recording
    }

    public func record(_ event: BoardLogEvent) throws -> RideRecordingInfo? {
        guard var activeRecording else {
            return nil
        }

        bufferedEvents.append(event)
        activeRecording.eventCount += 1
        self.activeRecording = activeRecording

        if bufferedEvents.count >= flushThreshold {
            try flush()
            try persistActiveRecording(activeRecording)
        }

        return activeRecording
    }

    public func recordLocation(_ point: RideLocationPoint) throws -> RideRecordingInfo? {
        guard var activeRecording, let routeFileURL = activeRecording.routeFileURL else {
            return nil
        }

        let encoded = try JSONEncoder.rideRouteEncoder.encode(point)
        var line = Data()
        line.append(encoded)
        line.append(0x0A)

        let fileHandle = try FileHandle(forWritingTo: routeFileURL)
        defer {
            try? fileHandle.close()
        }
        try fileHandle.seekToEnd()
        try fileHandle.write(contentsOf: line)

        activeRecording.locationPointCount = (activeRecording.locationPointCount ?? 0) + 1
        self.activeRecording = activeRecording
        try persistActiveRecording(activeRecording)
        return activeRecording
    }

    public func stop() throws -> RideRecordingInfo? {
        guard var activeRecording else {
            return nil
        }

        try flush()
        activeRecording.endDate = Date()
        self.activeRecording = nil
        try clearActiveRecordingMetadata()
        return activeRecording
    }

    public func currentRecording() -> RideRecordingInfo? {
        activeRecording
    }

    public func savedRecordings() throws -> [RideRecordingFile] {
        let fileURLs = try FileManager.default.contentsOfDirectory(
            at: logsDirectoryURL,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        )

        return try fileURLs
            .filter { $0.pathExtension.lowercased() == "bin" }
            .compactMap { fileURL in
                let values = try fileURL.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey])
                guard values.isRegularFile == true else {
                    return nil
                }

                let routeFileURL = fileURL.deletingPathExtension().appendingPathExtension("route.jsonl")
                let routeByteCount = try? routeFileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize

                return RideRecordingFile(
                    fileName: fileURL.lastPathComponent,
                    fileURL: fileURL,
                    byteCount: Int64(values.fileSize ?? 0),
                    modifiedDate: values.contentModificationDate,
                    routeFileURL: FileManager.default.fileExists(atPath: routeFileURL.path) ? routeFileURL : nil,
                    routeByteCount: routeByteCount.map(Int64.init)
                )
            }
            .sorted { lhs, rhs in
                switch (lhs.modifiedDate, rhs.modifiedDate) {
                case let (.some(lhsDate), .some(rhsDate)):
                    return lhsDate > rhsDate
                case (.some, .none):
                    return true
                case (.none, .some):
                    return false
                case (.none, .none):
                    return lhs.fileName < rhs.fileName
                }
            }
    }

    private func flush() throws {
        guard let activeRecording, !bufferedEvents.isEmpty else {
            return
        }

        var output = Data()
        for event in bufferedEvents {
            output.append(BoardLogEncoder.encodeDelimited(event))
        }
        bufferedEvents.removeAll()

        let fileHandle = try FileHandle(forWritingTo: activeRecording.dataFileURL)
        defer {
            try? fileHandle.close()
        }
        try fileHandle.seekToEnd()
        try fileHandle.write(contentsOf: output)
    }

    private func persistActiveRecording(_ recording: RideRecordingInfo) throws {
        let data = try JSONEncoder().encode(recording)
        try data.write(to: activeRecordingMetadataURL, options: [.atomic])
    }

    private func clearActiveRecordingMetadata() throws {
        guard FileManager.default.fileExists(atPath: activeRecordingMetadataURL.path) else {
            return
        }

        try FileManager.default.removeItem(at: activeRecordingMetadataURL)
    }

    private static func loadActiveRecording(from url: URL) throws -> RideRecordingInfo? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }

        let data = try Data(contentsOf: url)
        let recording = try JSONDecoder().decode(RideRecordingInfo.self, from: data)
        guard FileManager.default.fileExists(atPath: recording.dataFileURL.path) else {
            return nil
        }

        return recording
    }
}

private extension JSONEncoder {
    static var rideRouteEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}
