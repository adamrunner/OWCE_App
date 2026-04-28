import SwiftUI
import OWCEBluetooth

struct BoardListView: View {
    @StateObject private var viewModel = BoardScannerViewModel()

    var body: some View {
        NavigationStack {
            List {
                if let connectedBoardState = viewModel.connectedBoardState {
                    BoardDashboardView(
                        state: connectedBoardState,
                        unlockMessage: viewModel.unlockMessage,
                        unlockInstructions: viewModel.unlockInstructions,
                        disconnect: viewModel.disconnect
                    )
                }

                if viewModel.boards.isEmpty && viewModel.connectedBoardState == nil {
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
            .navigationTitle("OWCE")
            .toolbar {
                if viewModel.canRunSimulatorDemo {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Demo") {
                            viewModel.startSimulatorDemo()
                        }
                    }
                }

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
}
