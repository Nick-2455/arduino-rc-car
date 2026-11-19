import SwiftUI
import ControlCore

struct ContentView: View {
    @StateObject private var model = CarModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("RC CAR").font(.headline)
                    Label(model.simulation ? "Simulation · no hardware" : (model.ready ? "BLE connected" : "Not connected"),
                          systemImage: model.ready ? "dot.radiowaves.left.and.right" : "bolt.slash")
                        .font(.caption)
                        .foregroundStyle(model.ready ? .green : .orange)
                }
                Spacer()
                Button {
                    model.stop()
                    showingSettings = true
                } label: {
                    Label("Connection & tools", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(.bordered)
            }
            controlsCard
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.06, green: 0.07, blue: 0.10).ignoresSafeArea())
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 16) {
                        connectionCard
                        Button("Ping") { model.ping() }
                            .buttonStyle(.bordered)
                            .disabled(!model.ready)
                        debugCard
                    }
                    .padding()
                }
                .navigationTitle("Connection & tools")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingSettings = false }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
        .preferredColorScheme(.dark)
        .onChange(of: scenePhase) {
            if scenePhase != .active { model.stop() }
        }
        .onDisappear { model.stop() }
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(model.status, systemImage: model.ready ? "dot.radiowaves.left.and.right" : "bolt.slash")
                    .foregroundStyle(model.ready ? .green : .orange)
                Spacer()
                Toggle("Simulation", isOn: Binding(
                    get: { model.simulation },
                    set: { model.setSimulation($0) }
                ))
                .labelsHidden()
                .accessibilityLabel("Simulation mode")
            }

            if !model.simulation {
                HStack {
                    Button(model.scanning ? "Stop scan" : "Scan nearby BLE") {
                        model.scanning ? model.stopScan() : model.scan()
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                    Button("Disconnect", role: .destructive) { model.disconnect() }
                        .disabled(!model.ready && model.devices.isEmpty)
                }
                ForEach(model.devices) { device in
                    Button {
                        model.connect(device)
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(device.name)
                                Text("RSSI \(device.rssi)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("Connect")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(model.ready)
                }
                if model.endpointSelectionAvailable && !model.ready {
                    endpointPicker
                }
            }
        }
        .padding()
        .background(.gray.opacity(0.18), in: RoundedRectangle(cornerRadius: 16))
    }

    private var endpointPicker: some View {
        VStack(alignment: .leading) {
            Text("Manual GATT selection").font(.headline)
            Picker("TX", selection: $model.txID) {
                Text("Select writable TX").tag("")
                ForEach(model.endpoints.filter(\.writable)) { endpoint in
                    Text(endpoint.label).tag(endpoint.id)
                }
            }
            Picker("RX", selection: $model.rxID) {
                Text("Select notifying RX").tag("")
                ForEach(model.endpoints.filter(\.receivable)) { endpoint in
                    Text(endpoint.label).tag(endpoint.id)
                }
            }
            Button("Use selected characteristics") { model.useSelectedEndpoints() }
                .disabled(model.txID.isEmpty || model.rxID.isEmpty || model.subscriptionInFlight)
        }
    }

    private var controlsCard: some View {
        ViewThatFits(in: .vertical) {
            remoteDeck
            ScrollView { remoteDeck }
        }
    }

    private var remoteDeck: some View {
        HStack(alignment: .center, spacing: 24) {
            JoystickControl(model: model)
                .layoutPriority(1)

            VStack(spacing: 10) {
                Image(systemName: "car.top.door.front.left.and.front.right.closed")
                    .font(.system(size: 44))
                    .foregroundStyle(.cyan)
                    .accessibilityHidden(true)
                Text(motionLabel).font(.headline)
                Text("Release to stop.\nHold turbo for a boost.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Text(model.turbo ? "TURBO" : "NORMAL")
                    .font(.subheadline.bold())
                    .foregroundStyle(model.turbo ? .orange : .cyan)
                VStack(spacing: 2) {
                    Text("FRONT DISTANCE").font(.caption2).foregroundStyle(.secondary)
                    Text(model.distanceLabel)
                        .font(.subheadline.monospacedDigit())
                        .multilineTextAlignment(.center)
                        .accessibilityLabel("Front distance: \(model.distanceLabel)")
                }
            }
            .frame(maxWidth: .infinity)

            VStack(spacing: 12) {
                Button(action: {}) {
                    VStack(spacing: 8) {
                        Image(systemName: "bolt.fill").font(.largeTitle)
                        Text("TURBO").font(.headline)
                    }
                    .frame(maxWidth: .infinity, minHeight: 125)
                }
                .buttonStyle(TurboButtonStyle(model: model))
                .disabled(!model.ready)
                .accessibilityLabel("Turbo")
                .accessibilityHint("Hold while moving the joystick. Release to return to normal speed.")
                Text("HOLD TO BOOST")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)

        }
        .padding(14)
        .background(.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 20))
    }

    private var motionLabel: String {
        guard model.ready else { return "Not connected" }
        switch model.active {
        case .forward: return "Forward"
        case .backward: return "Backward"
        case .left: return "Turning left"
        case .right: return "Turning right"
        case nil: return "Stopped"
        }
    }

    private var debugCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Debug console").font(.headline)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(model.log) { entry in
                        Text(entry.text).font(.caption.monospaced()).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .frame(height: 140)
            .padding(8)
            .background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        }
        .padding()
        .background(.gray.opacity(0.18), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct JoystickControl: View {
    @ObservedObject var model: CarModel
    @GestureState private var touching = false
    @State private var offset: CGSize = .zero
    @State private var touchEpoch: Int?
    private let radius: CGFloat = 65

    var body: some View {
        VStack(spacing: 8) {
            Text("JOYSTICK").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ZStack {
                Circle().fill(.gray.opacity(0.15))
                Circle().stroke(.gray, lineWidth: 2)
                Image(systemName: "plus").font(.system(size: 110, weight: .ultraLight))
                    .foregroundStyle(.gray.opacity(0.6))
                Circle()
                    .fill(model.active == nil ? Color.gray : Color.cyan)
                    .frame(width: 64, height: 64)
                    .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 2))
                    .offset(offset)
            }
            .frame(width: 200, height: 200)
            .contentShape(Circle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($touching) { _, value, _ in value = true }
                .onChanged { value in
                    if touchEpoch == nil { touchEpoch = model.inputEpoch }
                    guard model.ready, touchEpoch == model.inputEpoch else { return }
                    // Relative translation avoids jumping when contact starts off-center.
                    let dx = value.translation.width
                    let dy = value.translation.height
                    let length = hypot(dx, dy)
                    let scale = length > radius ? radius / length : 1
                    offset = CGSize(width: dx * scale, height: dy * scale)
                    model.moveJoystick(x: Double(offset.width / radius), y: Double(offset.height / radius))
                }
                .onEnded { _ in release() })
            .onChange(of: touching) { _, held in
                // GestureState resets on cancellation as well as a normal release.
                if !held { release() }
            }
            .onChange(of: model.inputEpoch) { offset = .zero }
            .allowsHitTesting(model.ready)
            .opacity(model.ready ? 1 : 0.45)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Direction joystick")
            .accessibilityValue(model.active?.rawValue ?? "Stopped")
            .accessibilityHint("Drag up, down, left or right. Center or release to stop.")
        }
    }

    private func release() {
        guard touchEpoch != nil else { return }
        touchEpoch = nil
        offset = .zero
        model.stop()
    }
}

private struct TurboButtonStyle: ButtonStyle {
    @ObservedObject var model: CarModel

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.black)
            .background(model.turbo ? Color.orange : Color.yellow, in: RoundedRectangle(cornerRadius: 24))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .onChange(of: configuration.isPressed) { _, held in model.setTurbo(held) }
    }
}
