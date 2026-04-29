import Foundation

public struct RideRecordingInfo: Equatable, Sendable {
    public var id: UUID
    public var boardName: String
    public var dataFileURL: URL
    public var startDate: Date
    public var endDate: Date?
    public var eventCount: Int
}

public struct RideRecordingFile: Identifiable, Equatable, Sendable {
    public var id: String { fileName }

    public var fileName: String
    public var fileURL: URL
    public var byteCount: Int64
    public var modifiedDate: Date?
}

public actor RideRecorder {
    private let logsDirectoryURL: URL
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
        try FileManager.default.createDirectory(at: self.logsDirectoryURL, withIntermediateDirectories: true)
    }

    public var isRecording: Bool {
        activeRecording != nil
    }

    public func start(boardName: String) throws -> RideRecordingInfo {
        if let activeRecording {
            return activeRecording
        }

        let id = UUID()
        let dataFileURL = logsDirectoryURL.appendingPathComponent("\(id.uuidString.uppercased()).bin")
        FileManager.default.createFile(atPath: dataFileURL.path, contents: nil)

        let recording = RideRecordingInfo(
            id: id,
            boardName: boardName,
            dataFileURL: dataFileURL,
            startDate: Date(),
            endDate: nil,
            eventCount: 0
        )
        activeRecording = recording
        bufferedEvents.removeAll()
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
        }

        return activeRecording
    }

    public func stop() throws -> RideRecordingInfo? {
        guard var activeRecording else {
            return nil
        }

        try flush()
        activeRecording.endDate = Date()
        self.activeRecording = nil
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

                return RideRecordingFile(
                    fileName: fileURL.lastPathComponent,
                    fileURL: fileURL,
                    byteCount: Int64(values.fileSize ?? 0),
                    modifiedDate: values.contentModificationDate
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
}
