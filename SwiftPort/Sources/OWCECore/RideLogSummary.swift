import Foundation

public struct RideLogSummary: Equatable, Sendable {
    public var eventCount: Int
    public var startDate: Date?
    public var endDate: Date?
    public var finalState: BoardState
    public var firstTripOdometer: UInt16?
    public var finalTripOdometer: UInt16?
    public var firstTripAmpHours: Float?
    public var finalTripAmpHours: Float?
    public var firstTripRegenAmpHours: Float?
    public var finalTripRegenAmpHours: Float?

    public var duration: TimeInterval? {
        guard let startDate, let endDate else {
            return nil
        }

        return endDate.timeIntervalSince(startDate)
    }

    public var recordedTripRotations: UInt16? {
        guard let firstTripOdometer, let finalTripOdometer else {
            return nil
        }

        return finalTripOdometer &- firstTripOdometer
    }

    public var recordedDistanceMiles: Float? {
        guard let recordedTripRotations else {
            return nil
        }

        return Self.distanceMiles(rotations: recordedTripRotations, wheelCircumferenceMillimeters: finalState.wheelCircumferenceMillimeters)
    }

    public var finalTripDistanceMiles: Float? {
        guard let finalTripOdometer else {
            return nil
        }

        return Self.distanceMiles(rotations: finalTripOdometer, wheelCircumferenceMillimeters: finalState.wheelCircumferenceMillimeters)
    }

    public var recordedAmpHoursUsed: Float? {
        guard let firstTripAmpHours, let finalTripAmpHours else {
            return nil
        }

        return finalTripAmpHours - firstTripAmpHours
    }

    public var recordedAmpHoursRegenerated: Float? {
        guard let firstTripRegenAmpHours, let finalTripRegenAmpHours else {
            return nil
        }

        return finalTripRegenAmpHours - firstTripRegenAmpHours
    }

    public var recordedNetAmpHours: Float? {
        guard let used = recordedAmpHoursUsed, let regenerated = recordedAmpHoursRegenerated else {
            return nil
        }

        return used - regenerated
    }

    public static func distanceMiles(rotations: UInt16, wheelCircumferenceMillimeters: Float) -> Float {
        let kilometers = wheelCircumferenceMillimeters * Float(rotations) * 0.000001
        return kilometers * 0.621371
    }
}

public enum RideLogAnalyzer {
    public static func summarize(events: [BoardLogEvent], boardName: String = "") -> RideLogSummary {
        var state = BoardState(name: boardName)
        var firstTripOdometer: UInt16?
        var finalTripOdometer: UInt16?
        var firstTripAmpHours: Float?
        var finalTripAmpHours: Float?
        var firstTripRegenAmpHours: Float?
        var finalTripRegenAmpHours: Float?

        for event in events {
            BoardTelemetryReducer.apply(characteristic: event.uuid, data: event.data, to: &state)

            switch event.uuid.uppercased() {
            case BoardUUIDs.tripOdometer:
                firstTripOdometer = firstTripOdometer ?? state.tripOdometer
                finalTripOdometer = state.tripOdometer
            case BoardUUIDs.tripAmpHours:
                firstTripAmpHours = firstTripAmpHours ?? state.tripAmpHours
                finalTripAmpHours = state.tripAmpHours
            case BoardUUIDs.tripRegenAmpHours:
                firstTripRegenAmpHours = firstTripRegenAmpHours ?? state.tripRegenAmpHours
                finalTripRegenAmpHours = state.tripRegenAmpHours
            default:
                break
            }
        }

        return RideLogSummary(
            eventCount: events.count,
            startDate: events.first.map { Date(timeIntervalSince1970: TimeInterval($0.timestamp) / 1000) },
            endDate: events.last.map { Date(timeIntervalSince1970: TimeInterval($0.timestamp) / 1000) },
            finalState: state,
            firstTripOdometer: firstTripOdometer,
            finalTripOdometer: finalTripOdometer,
            firstTripAmpHours: firstTripAmpHours,
            finalTripAmpHours: finalTripAmpHours,
            firstTripRegenAmpHours: firstTripRegenAmpHours,
            finalTripRegenAmpHours: finalTripRegenAmpHours
        )
    }
}
