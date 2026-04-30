import Foundation
import Testing
@testable import OWCECore

@Test func encodesBoardLogEventMessage() {
    let event = BoardLogEvent(uuid: "abc", timestamp: 150, data: Data([0x01, 0x02]))

    let encoded = BoardLogEncoder.encodeMessage(event)

    #expect(Array(encoded) == [
        0x0A, 0x03, 0x61, 0x62, 0x63,
        0x10, 0x96, 0x01,
        0x1A, 0x02, 0x01, 0x02
    ])
}

@Test func encodesDelimitedBoardLogEvent() {
    let event = BoardLogEvent(uuid: "abc", timestamp: 150, data: Data([0x01, 0x02]))

    let encoded = BoardLogEncoder.encodeDelimited(event)

    #expect(Array(encoded) == [
        0x0C,
        0x0A, 0x03, 0x61, 0x62, 0x63,
        0x10, 0x96, 0x01,
        0x1A, 0x02, 0x01, 0x02
    ])
}

@Test func decodesDelimitedBoardLogEvents() throws {
    let events = [
        BoardLogEvent(uuid: "abc", timestamp: 150, data: Data([0x01, 0x02])),
        BoardLogEvent(uuid: "def", timestamp: 151, data: Data([0x03, 0x04]))
    ]
    let encoded = events.reduce(into: Data()) { output, event in
        output.append(BoardLogEncoder.encodeDelimited(event))
    }

    let decoded = try BoardLogDecoder.decodeDelimitedStream(encoded)

    #expect(decoded == events)
}

@Test func rideRecorderWritesDelimitedEvents() async throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    let recorder = try RideRecorder(logsDirectoryURL: directory, flushThreshold: 2)

    let recording = try await recorder.start(boardName: "ow-test")
    _ = try await recorder.record(BoardLogEvent(uuid: "abc", timestamp: 150, data: Data([0x01, 0x02])))
    let finished = try await recorder.stop()

    let data = try Data(contentsOf: recording.dataFileURL)
    #expect(finished?.eventCount == 1)
    #expect(!data.isEmpty)
    #expect(data.first == 0x0C)

    try? FileManager.default.removeItem(at: directory)
}

@Test func rideRecorderRestoresActiveRecordingMetadata() async throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    let recorder = try RideRecorder(logsDirectoryURL: directory, flushThreshold: 1)

    let started = try await recorder.start(boardName: "ow-test")
    _ = try await recorder.record(BoardLogEvent(uuid: "abc", timestamp: 150, data: Data([0x01, 0x02])))

    let restoredRecorder = try RideRecorder(logsDirectoryURL: directory, flushThreshold: 1)
    let restored = await restoredRecorder.currentRecording()

    #expect(restored?.id == started.id)
    #expect(restored?.eventCount == 1)
    #expect(restored?.dataFileURL == started.dataFileURL)

    _ = try await restoredRecorder.stop()
    let stoppedRecorder = try RideRecorder(logsDirectoryURL: directory, flushThreshold: 1)
    let stopped = await stoppedRecorder.currentRecording()

    #expect(stopped == nil)

    try? FileManager.default.removeItem(at: directory)
}

@Test func rideRecorderWritesRouteSidecarWhenEnabled() async throws {
    let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)
    let recorder = try RideRecorder(logsDirectoryURL: directory, flushThreshold: 1)

    let recording = try await recorder.start(boardName: "ow-test", recordsLocation: true)
    let point = RideLocationPoint(
        timestamp: Date(timeIntervalSince1970: 100),
        latitude: 37.123,
        longitude: -122.456,
        horizontalAccuracy: 4.5,
        speedMetersPerSecond: 3.2
    )
    let updated = try await recorder.recordLocation(point)

    #expect(recording.routeFileURL != nil)
    #expect(updated?.locationPointCount == 1)

    let routeURL = try #require(recording.routeFileURL)
    let routeData = try Data(contentsOf: routeURL)
    let routeText = String(decoding: routeData, as: UTF8.self)

    #expect(routeText.contains("\"latitude\":37.123"))
    #expect(routeText.hasSuffix("\n"))

    try? FileManager.default.removeItem(at: directory)
}
