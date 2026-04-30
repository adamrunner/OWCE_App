import SwiftUI
import OWCEBluetooth

struct BoardListView: View {
    @EnvironmentObject private var settings: AppSettings
    @StateObject private var viewModel = BoardScannerViewModel()
    @State private var isShowingSettings = false

    var body: some View {
        NavigationStack {
            Group {
                if let connectedBoardState = viewModel.connectedBoardState {
                    BoardDashboardView(
                        state: connectedBoardState,
                        unlockMessage: viewModel.unlockMessage,
                        unlockInstructions: viewModel.unlockInstructions,
                        isRecordingRide: viewModel.isRecordingRide,
                        recordingEventCount: viewModel.recordingEventCount,
                        recordingLocationPointCount: viewModel.recordingLocationPointCount,
                        recordingFileName: viewModel.recordingFileName,
                        savedRideFiles: viewModel.savedRideFiles,
                        batteryPercentageMode: settings.batteryPercentageMode,
                        batteryVoltageProfile: settings.batteryVoltageProfile,
                        startRecording: {
                            viewModel.startRideRecording(recordsLocation: settings.recordsRideLocation)
                        },
                        stopRecording: viewModel.stopRideRecording,
                        refreshRideFiles: viewModel.refreshSavedRideFiles,
                        disconnect: viewModel.disconnect
                    )
                } else {
                    List {
                        if viewModel.boards.isEmpty {
                            Section {
                                ContentUnavailableView("No Boards", systemImage: "dot.radiowaves.left.and.right")
                                    .frame(maxWidth: .infinity, minHeight: 240)
                            }
                        } else {
                            Section {
                                ForEach(viewModel.boards) { board in
                                    Button {
                                        viewModel.connect(to: board)
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(board.name)
                                                    .font(.headline)
                                                Text(board.discovery.id)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }

                                            Spacer()

                                            Text("\(board.rssi)")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            } header: {
                                Text(viewModel.statusText)
                            }
                        }
                    }
                }
            }
            .navigationTitle("OWCE")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        isShowingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")

                    if viewModel.canRunSimulatorDemo && viewModel.connectedBoardState == nil {
                        Button("Demo") {
                            viewModel.startSimulatorDemo()
                        }
                    }
                }

                if viewModel.connectedBoardState == nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(viewModel.isScanning ? "Stop" : "Scan") {
                            if viewModel.isScanning {
                                viewModel.stopScanning()
                            } else {
                                viewModel.startScanning()
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $isShowingSettings) {
                SettingsView()
                    .environmentObject(settings)
            }
            .alert("Bluetooth", isPresented: errorPresented) {
                Button("OK", role: .cancel) {
                    viewModel.errorMessage = nil
                }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.errorMessage = nil
                }
            }
        )
    }
}

#Preview {
    BoardListView()
        .environmentObject(AppSettings())
}
