import SwiftUI
import Combine

// MARK: - App State

@MainActor
final class AppState: ObservableObject {
    @Published var connectionState: ConnectionState = .disconnected
    @Published var parameters: [ESCParameter] = []
    @Published var values: [String: String] = [:]
    @Published var telemetry: TelemetrySample?
    @Published var firmwareInfo: String?
    @Published var statusMessage = "Connect the WiFi Linker, then tap Connect."
    @Published var isBusy = false
    @Published var unsavedChanges: Set<String> = []

    let client: ESCLinkerClientProtocol
    private var cancellables = Set<AnyCancellable>()
    private var telemetryTask: Task<Void, Never>?

    init(client: ESCLinkerClientProtocol? = nil) {
        // Use the mock unless a real endpoint is explicitly provided.
        #if targetEnvironment(simulator)
        self.client = client ?? MockESCLinkerClient()
        #else
        self.client = client ?? WiFiLinkerClient()
        #endif

        client?.connectionState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self else { return }
                self.connectionState = state
                switch state {
                case .connected: break
                case .disconnected:
                    self.values = [:]
                    self.telemetry = nil
                    self.unsavedChanges = []
                    self.statusMessage = "Disconnected."
                case .connecting:
                    self.statusMessage = "Connecting to the Linker…"
                case .error(let message):
                    self.statusMessage = "Error: \(message)"
                }
            }
            .store(in: &cancellables)

        client?.telemetry
            .receive(on: DispatchQueue.main)
            .sink { [weak self] sample in
                self?.telemetry = sample
            }
            .store(in: &cancellables)
    }

    // MARK: Actions

    func connect() {
        guard !isBusy else { return }
        isBusy = true
        statusMessage = "Connecting…"
        Task {
            do {
                try await client.connect()
                let raw = try await client.showParameters()
                self.values = raw
                self.parameters = ESCParameterCatalog.visibleParameters(
                    brushed: raw["brushed"] == "1"
                )
                self.firmwareInfo = "ESCape32 · \(raw.count) parameters"
                self.statusMessage = "Connected. Live values stream in as you tune."
            } catch {
                self.statusMessage = "Connection failed: \(error.localizedDescription)"
            }
            self.isBusy = false
        }
    }

    func disconnect() {
        guard !isBusy else { return }
        isBusy = true
        Task {
            await client.disconnect()
            isBusy = false
        }
    }

    /// Apply a value to the ESC's working memory (no flash write yet).
    func apply(_ name: String, value: String) {
        guard !isBusy else { return }
        guard let param = ESCParameterCatalog.parameter(named: name) else { return }
        if let problem = param.validate(value) {
            statusMessage = "✗ \(param.label): \(problem)"
            return
        }
        isBusy = true
        Task {
            do {
                let echoed = try await client.setParameter(named: name, value: value)
                self.values[name] = echoed
                self.unsavedChanges.insert(name)
                self.statusMessage = "✓ \(param.label) applied (not saved yet)"
            } catch {
                self.statusMessage = "✗ \(param.label): \(error.localizedDescription)"
            }
            self.isBusy = false
        }
    }

    /// Persist everything to flash.
    func saveAll() {
        guard !isBusy, !unsavedChanges.isEmpty else { return }
        isBusy = true
        statusMessage = "Saving to flash…"
        Task {
            do {
                try await client.saveConfiguration()
                self.unsavedChanges.removeAll()
                self.statusMessage = "✓ Saved to flash. Settings survive power cycles."
            } catch {
                self.statusMessage = "✗ Save failed: \(error.localizedDescription)"
            }
            self.isBusy = false
        }
    }

    func resetAll() {
        guard !isBusy else { return }
        isBusy = true
        statusMessage = "Resetting to factory defaults…"
        Task {
            do {
                try await client.resetConfiguration()
                let raw = try await client.showParameters()
                self.values = raw
                self.unsavedChanges.removeAll()
                self.statusMessage = "✓ Reset to defaults."
            } catch {
                self.statusMessage = "✗ Reset failed: \(error.localizedDescription)"
            }
            self.isBusy = false
        }
    }

    /// Live throttle test (bench use only — wheels off the ground!).
    func setThrottle(_ raw: Int) {
        Task {
            do { try await client.setThrottle(rawValue: raw) }
            catch { statusMessage = "✗ Throttle: \(error.localizedDescription)" }
        }
    }
}

// MARK: - Root View

struct RootView: View {
    @StateObject private var appState = AppState()

    var body: some View {
        NavigationStack {
            Group {
                switch appState.connectionState {
                case .connected:
                    TuningView(appState: appState)
                default:
                    ConnectionView(appState: appState)
                }
            }
            .navigationTitle("ESC Tuner")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if appState.connectionState == .connected {
                        Button("Disconnect", role: .destructive) { appState.disconnect() }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                StatusStrip(appState: appState)
            }
        }
        .tint(.orange)
    }
}

struct StatusStrip: View {
    @ObservedObject var appState: AppState

    var body: some View {
        HStack(spacing: 8) {
            if !appState.unsavedChanges.isEmpty {
                Button {
                    appState.saveAll()
                } label: {
                    Label("Save \(appState.unsavedChanges.count) change\(appState.unsavedChanges.count == 1 ? "" : "s")", systemImage: "square.and.arrow.down")
                        .fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
            Text(appState.statusMessage)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
        .background(.bar)
    }
}

// MARK: - Connection Screen

struct ConnectionView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "bolt.car")
                .font(.system(size: 64))
                .foregroundStyle(.orange)
            Text("ESC Tuner")
                .font(.largeTitle.bold())
            Text("Tune your ESCape32 over the WiFi Linker.\nJoin the \"ESCape32-WiFi-Link\" Wi-Fi network first.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button {
                appState.connect()
            } label: {
                HStack {
                    if appState.isBusy { ProgressView() }
                    Text(appState.connectionState == .connecting ? "Connecting…" : "Connect to ESC")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(appState.isBusy)
            .padding(.horizontal, 40)

            VStack(spacing: 4) {
                Label("1. Power the Linker from the ESC", systemImage: "1.circle")
                Label("2. Join Wi-Fi: ESCape32-WiFi-Link", systemImage: "2.circle")
                Label("3. Tap Connect", systemImage: "3.circle")
            }
            .font(.callout)
            .foregroundStyle(.secondary)

            Spacer()
        }
    }
}

// MARK: - Tuning View (telemetry + parameters)

struct TuningView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        List {
            if let telemetry = appState.telemetry {
                Section {
                    TelemetryStrip(telemetry: telemetry)
                }
            }

            ForEach(ESCParameter.Category.allCases, id: \.self) { category in
                let items = appState.parameters.filter { $0.category == category }
                if !items.isEmpty {
                    Section(header: Text(category.rawValue)) {
                        ForEach(items) { param in
                            NavigationLink {
                                ParameterEditorView(param: param, appState: appState)
                            } label: {
                                ParameterRow(param: param, value: appState.values[param.id] ?? "?",
                                             unsaved: appState.unsavedChanges.contains(param.id))
                            }
                        }
                    }
                }
            }

            Section {
                Button("Reset to factory defaults", role: .destructive) {
                    appState.resetAll()
                }
            } footer: {
                Text("Wipes all tuning and restores stock defaults. Your saved tune will be lost unless exported first.")
            }
        }
        .searchable(text: .constant(""), prompt: "Search")
    }
}

// MARK: - Telemetry Strip

struct TelemetryStrip: View {
    let telemetry: TelemetrySample

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                TelemetryCell(label: "Temp", value: telemetry.tempC.map { "\(Int($0))°C" } ?? "—",
                              icon: "thermometer.medium",
                              alert: (telemetry.tempC ?? 0) > 90)
                TelemetryCell(label: "Volt", value: telemetry.volt.map { String(format: "%.2fV", $0) } ?? "—",
                              icon: "battery.100",
                              alert: (telemetry.volt ?? 99) < 6.0)
                TelemetryCell(label: "Curr", value: telemetry.curr.map { String(format: "%.1fA", $0) } ?? "—",
                              icon: "bolt.fill", alert: false)
            }
            HStack {
                TelemetryCell(label: "ERPM", value: telemetry.erpm.map { "\($0)" } ?? "—",
                              icon: "gauge.high", alert: false)
                TelemetryCell(label: "Used", value: telemetry.csum.map { "\($0) mAh" } ?? "—",
                              icon: "drop.fill", alert: false)
                TelemetryCell(label: "Rev", value: telemetry.revision ?? "—",
                              icon: "cpu", alert: false)
            }
        }
        .padding(.vertical, 4)
    }
}

struct TelemetryCell: View {
    let label: String
    let value: String
    let icon: String
    let alert: Bool

    var body: some View {
        VStack(spacing: 2) {
            Label(label, systemImage: icon)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline.monospacedDigit())
                .foregroundStyle(alert ? .red : .primary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Parameter Row

struct ParameterRow: View {
    let param: ESCParameter
    let value: String
    let unsaved: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(param.label)
                    .font(.body)
                if unsaved {
                    Circle().fill(.orange).frame(width: 7, height: 7)
                }
                Spacer()
                Text(param.displayValue(value))
                    .font(.callout.monospaced())
                    .foregroundStyle(.secondary)
            }
            Text(param.explanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Parameter Editor

struct ParameterEditorView: View {
    let param: ESCParameter
    @ObservedObject var appState: AppState
    @State private var draft = ""

    var body: some View {
        Form {
            Section("What this does") {
                Text(param.explanation)
                    .font(.callout)
                if let warning = param.warning {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                if param.requiresBrushed {
                    Text("Only applies when Brushed Mode is on.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Current value") {
                LabeledContent(param.label, value: appState.values[param.id] ?? "?")
            }

            Section("Change") {
                editor
                Button {
                    appState.apply(param.id, value: draft)
                } label: {
                    Label("Apply to ESC", systemImage: "paperplane.fill")
                }
                .disabled(draft.isEmpty || draft == appState.values[param.id] || appState.isBusy)
            }
        }
        .navigationTitle(param.label)
        .onAppear { draft = appState.values[param.id] ?? "" }
    }

    @ViewBuilder
    var editor: some View {
        switch param.kind {
        case .boolean:
            Picker(param.label, selection: $draft) {
                Text("Off").tag("0")
                Text("On").tag("1")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        case .enumeration(let options):
            Picker(param.label, selection: $draft) {
                ForEach(options.indices, id: \.self) { idx in
                    Text(options[idx]).tag(String(idx))
                }
            }
            .pickerStyle(.wheel)
        case .integer(let min, let max, let step, let unit):
            VStack(alignment: .leading) {
                TextField("Value \(unit)", text: $draft)
                    .keyboardType(.numberPad)
                Text("Range \(min)–\(max)\(unit.isEmpty ? "" : " \(unit)")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .decimal(let min, let max, _, let unit):
            VStack(alignment: .leading) {
                TextField("Value \(unit)", text: $draft)
                    .keyboardType(.decimalPad)
                Text("Range \(min)–\(max)\(unit.isEmpty ? "" : " \(unit)")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .text(let maxLength):
            TextField(param.label, text: $draft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Text("Max \(maxLength) characters")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    RootView()
}