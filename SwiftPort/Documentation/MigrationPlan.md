# OWCE Swift Port Migration Plan

## Goal

Build a native Swift OWCE app while preserving the known board protocol behavior from the Xamarin app.

The first implementation target is an iOS app with a reusable Swift core package. WatchOS support should reuse the same state model once iOS board sessions are stable.

## Architecture

- `OWCECore`: protocol constants, board state, parsing, units, logging, handshake, and API clients.
- `OWCEiOS`: SwiftUI app, CoreBluetooth adapter, board session view models, local persistence, and settings.
- `OWCEWatch`: WatchConnectivity bridge and compact live metrics.

## Port Order

1. [Done] Port UUIDs, board models, ride modes, battery cell logic, and telemetry parsing.
2. [Done] Add tests for characteristic decoding using representative byte payloads.
3. [Done] Add protobuf ride event compatibility with the existing `.bin` ride log format.
4. [Done] Build CoreBluetooth scan/connect/read/write/subscribe around the core model.
5. [Done] Add a minimal SwiftUI board list and connected-board dashboard.
6. [In progress] Port ride recording and ride metadata persistence.
7. Port the handshake/keepalive flows and firmware-specific alerts.
8. Add WatchConnectivity once the iOS board session model is stable.

## Compatibility Notes

- The existing Xamarin app normalizes most characteristic byte arrays before parsing. The Swift reducer currently expects two-byte values in little-endian form.
- `serialRead` and `serialWrite` are special cases in the old app and should stay special-cased in the BLE adapter.
- Ride log compatibility should use the existing protobuf schema in `Protobuf/OWBoardEvent.proto`.
- Hardware revision determines board type, wheel circumference, battery cell count, and Simple Stop defaults.

## Current State

Last updated after background BLE restoration work.

The Swift port currently includes:

- `OWCECore`, a Swift package target with board protocol constants, board state, ride modes, board type detection, battery cell parsing, telemetry reduction, ride log encoding/decoding, ride log summaries, and ride recording with active-recording resume metadata plus optional route sidecar data.
- `OWCEBluetooth`, a Swift package target with CoreBluetooth scanning, connection, service discovery, characteristic read/write, notification subscription, byte-order normalization, RSSI updates, CoreBluetooth state restoration, and reducer-backed telemetry publishing.
- `BoardTelemetrySession`, a bootstrap path that reads hardware/firmware revisions, detects lock/handshake requirements, subscribes to live telemetry, reads initial values, emits raw board events for recording, and publishes `BoardState` updates.
- `OWCEiOS`, a SwiftUI iOS app target in `OWCESwiftPort.xcodeproj` that can scan for boards, connect through the session layer, show a full-screen live dashboard, expose jumpstart instructions, manually start/stop ride recording, optionally record GPS routes, list saved ride files, share `.bin` logs and route sidecars, persist basic dashboard settings, and declare the `bluetooth-central` and `location` background modes.
- `owce-ride-log`, a SwiftPM command-line tool that reads recorded `.bin` files and reports event count, duration, board info, distance, lifetime mileage, Ah used, Ah regenerated, and net Ah.

Validated on real hardware:

- Device: Onewheel Pint.
- Hardware revision: `5314`.
- Firmware revision: `5050`.
- Scan/connect works on a physical iPhone.
- Jumpstart detection works; telemetry becomes available after opening the official app first.
- Live dashboard displays voltage, current, battery percent, ride mode, serial fields, hardware/firmware revisions, RSSI, lifetime mileage, and battery cell availability state.
- Manual ride recording produced a valid `.bin` file with `11,224` decoded board events.
- The recorded test ride summarized as `0.78 mi`, `0.263 Ah` used, `0.015 Ah` regenerated, and `0.248 Ah` net.

Build/test status:

- `swift test` passes with 14 tests.
- The iOS simulator target builds.
- The physical iPhone target builds.

## Next Engineering Work

Tracked TODO list, ordered roughly by current priority:

- [ ] Ride history/detail screen.
  - Read saved `.bin` and `.route.jsonl` files in-app.
  - Show ride summary, route stats, file metadata, and share actions.
- [ ] Ride metadata sidecar.
  - Persist a `.json` summary next to each ride.
  - Include board identifier, board type, firmware/hardware, app version, start/end timestamps, duration, distance, Ah used, Ah regenerated, net Ah, route point count, and route summary stats.
- [ ] Route summary metrics.
  - Calculate GPS distance, max speed, average speed, route bounds, start/end coordinates, point count, and location accuracy summary.
- [ ] Unit settings.
  - Add metric/imperial preferences for distance, speed, and temperature.
- [ ] Recording preferences.
  - Add auto-record options for connection or movement.
  - Add route-recording default.
  - Decide whether to expose flush interval or keep it internal.
- [ ] Testable BLE transport abstraction.
  - Add a transport protocol for `BoardTelemetrySession`.
  - Unit test bootstrap ordering, unlock detection, initial reads, and subscription behavior without CoreBluetooth.
- [ ] More board validation.
  - Test Pint X, XR, GT, Plus, and V1 behavior.
  - Validate battery cells, firmware differences, and locked/hidden characteristic behavior.
- [ ] Watch bridge.
  - Keep iPhone as BLE and recording owner.
  - Send live board state to Watch through WatchConnectivity.
  - Let Watch send commands such as start/stop recording.
- [ ] Legacy Gemini handshake decision.
  - Keep deferred unless pre-4142 XR hardware becomes available for testing.
  - Current Pint-focused hardware testing does not need this path.
- [ ] Legacy/parser compatibility validation.
  - Validate generated ride `.bin` logs against the legacy parser/import path.
  - Add a testable export/import path for recorded rides.

## Feature Backlog

### Settings

- Unit preferences: imperial/metric distance, speed, and temperature.
- Recording preferences: manual recording, possible auto-record on connection or movement, flush interval, and whether to include location data.
- Battery display mode:
  - [Done] BMS reported percentage.
  - [Done] Voltage-derived percentage.
  - [Done] Both values side by side for diagnostics.
- Voltage-derived battery calibration:
  - Per-board battery profile.
  - [Done] Configurable full/empty voltage range.
  - Presets for stock boards and common battery upgrades.
  - [Done] Clear labeling when displayed percentage is calculated instead of reported by the board.

The voltage-derived battery mode is important for modified boards. On the validated Pint, the upgraded battery can be around 50% actual charge while the BMS reports roughly 7%, so the dashboard should not assume the board-reported percentage is always the best user-facing value.

### Ride Recording

- [Done] Persist active recording metadata while a recording is in progress so the app can resume recording state after CoreBluetooth restoration.
- Persist ride metadata next to the raw `.bin` log: board identifier, board type, start/end timestamps, duration, start/end odometer, distance, Ah used, Ah regenerated, net Ah, firmware/hardware, and app version.
- Validate background BLE behavior:
  - Connected board remains subscribed while the app is backgrounded.
  - Ride recording continues while the phone is locked.
  - Restored app state reconnects the recorder to restored CoreBluetooth peripherals.
  - User force-quit remains an expected iOS limitation.
- Add GPS/location capture for recorded rides:
  - [Done] Request location permission only when the user enables ride location tracking or starts a recording that needs it.
  - [Done] Store timestamped route points separately from the raw board event stream.
  - Summarize GPS distance, max/average speed, route bounds, and start/end coordinates.
  - [Done] Keep raw board telemetry and location data separable so rides can be shared with or without location.
- Add a ride detail screen that can read a saved `.bin`, summarize it in-app, and share/export the raw log plus metadata.

### Board Support

- Continue validating against Pint first, then test XR, Pint X, GT, Plus, and V1 behavior.
- Handle firmware differences around battery cell visibility; newer firmwares may not expose cell-level details.
- Keep lock/jumpstart/handshake state visible but non-blocking when basic telemetry is available.
