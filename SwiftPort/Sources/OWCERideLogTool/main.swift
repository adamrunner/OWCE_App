import Foundation
import Darwin
import OWCECore

let arguments = CommandLine.arguments.dropFirst()

guard let path = arguments.first else {
    fputs("Usage: owce-ride-log <ride-log.bin>\n", stderr)
    exit(2)
}

do {
    let url = URL(fileURLWithPath: path)
    let data = try Data(contentsOf: url)
    let events = try BoardLogDecoder.decodeDelimitedStream(data)
    let summary = RideLogAnalyzer.summarize(events: events)
    let state = summary.finalState

    print("File: \(url.lastPathComponent)")
    print("Events: \(summary.eventCount)")

    if let startDate = summary.startDate, let endDate = summary.endDate {
        print("Start: \(startDate.formatted(date: .abbreviated, time: .standard))")
        print("End: \(endDate.formatted(date: .abbreviated, time: .standard))")
    }

    if let duration = summary.duration {
        print("Duration: \(formatDuration(duration))")
    }

    print("Board: \(state.boardType.longName.isEmpty ? "Unknown" : state.boardType.longName)")
    print("Hardware: \(state.hardwareRevision)")
    print("Firmware: \(state.firmwareRevision)")
    print("Battery: \(state.batteryPercent)%")
    print("Voltage: \(formatFloat(state.batteryVoltage, digits: 1)) V")

    if let distance = summary.recordedDistanceMiles {
        print("Recorded distance: \(formatFloat(distance, digits: 2)) mi")
    }

    if let distance = summary.finalTripDistanceMiles {
        print("Board trip distance at end: \(formatFloat(distance, digits: 2)) mi")
    }

    print("Lifetime distance: \(state.lifetimeOdometer) mi")

    if let used = summary.recordedAmpHoursUsed {
        print("Recorded Ah used: \(formatFloat(used, digits: 3)) Ah")
    }

    if let regenerated = summary.recordedAmpHoursRegenerated {
        print("Recorded Ah regenerated: \(formatFloat(regenerated, digits: 3)) Ah")
    }

    if let net = summary.recordedNetAmpHours {
        print("Recorded net Ah: \(formatFloat(net, digits: 3)) Ah")
    }

    print("Board trip Ah used at end: \(formatFloat(state.tripAmpHours, digits: 3)) Ah")
    print("Board trip Ah regenerated at end: \(formatFloat(state.tripRegenAmpHours, digits: 3)) Ah")
} catch {
    fputs("Failed to read ride log: \(error)\n", stderr)
    exit(1)
}

private func formatFloat(_ value: Float, digits: Int) -> String {
    String(format: "%.\(digits)f", value)
}

private func formatDuration(_ duration: TimeInterval) -> String {
    let seconds = Int(duration.rounded())
    let hours = seconds / 3600
    let minutes = (seconds % 3600) / 60
    let remainingSeconds = seconds % 60

    if hours > 0 {
        return "\(hours)h \(minutes)m \(remainingSeconds)s"
    }

    return "\(minutes)m \(remainingSeconds)s"
}
