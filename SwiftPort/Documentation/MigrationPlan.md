# OWCE Swift Port Migration Plan

## Goal

Build a native Swift OWCE app while preserving the known board protocol behavior from the Xamarin app.

The first implementation target is an iOS app with a reusable Swift core package. WatchOS support should reuse the same state model once iOS board sessions are stable.

## Architecture

- `OWCECore`: protocol constants, board state, parsing, units, logging, handshake, and API clients.
- `OWCEiOS`: SwiftUI app, CoreBluetooth adapter, board session view models, local persistence, and settings.
- `OWCEWatch`: WatchConnectivity bridge and compact live metrics.

## Port Order

1. Port UUIDs, board models, ride modes, battery cell logic, and telemetry parsing.
2. Add tests for characteristic decoding using representative byte payloads.
3. Add protobuf ride event compatibility with the existing `.bin` ride log format.
4. Build CoreBluetooth scan/connect/read/write/subscribe around the core model.
5. Add a minimal SwiftUI board list and connected-board dashboard.
6. Port ride recording and ride metadata persistence.
7. Port the handshake/keepalive flows and firmware-specific alerts.
8. Add WatchConnectivity once the iOS board session model is stable.

## Compatibility Notes

- The existing Xamarin app normalizes most characteristic byte arrays before parsing. The Swift reducer currently expects two-byte values in little-endian form.
- `serialRead` and `serialWrite` are special cases in the old app and should stay special-cased in the BLE adapter.
- Ride log compatibility should use the existing protobuf schema in `Protobuf/OWBoardEvent.proto`.
- Hardware revision determines board type, wheel circumference, battery cell count, and Simple Stop defaults.

## Current State

This repository now contains:

- `OWCECore`, a Swift package target with board protocol constants, board state, ride modes, battery cells, and the first telemetry reducer.
- `OWCEBluetooth`, a Swift package target with CoreBluetooth scanning and a board session for connect, service discovery, characteristic read/write, notification subscription, and RSSI updates.
- `BoardTelemetrySession`, a first bootstrap path that reads hardware/firmware revisions, detects lock/handshake requirements, subscribes to live telemetry, reads initial values, and publishes reducer-backed `BoardState` updates.
- `OWCEiOS`, a SwiftUI iOS app target in `OWCESwiftPort.xcodeproj` that can scan for boards, connect through the session layer, show a live dashboard, and manually start/stop ride recording.
- `RideRecorder`, a first pass at writing existing-compatible length-delimited `OWBoardEvent` protobuf `.bin` logs into the app documents `past_rides` directory.

Both the Swift package tests and the iOS simulator target build locally with Xcode 16.2.

## Next Engineering Work

1. Add a testable transport protocol for `BoardTelemetrySession` so bootstrap ordering and lock detection can be unit tested without CoreBluetooth.
2. Implement the legacy Gemini handshake and the jumpstart flow currently detected by `BoardUnlockRequirement`.
3. Validate generated ride `.bin` logs against the legacy parser/import path.
4. Add ride metadata persistence and a ride history screen.
5. Add unit/metric settings and recording preferences.
