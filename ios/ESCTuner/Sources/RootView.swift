import SwiftUI
import Combine

// MARK: - App State

@MainActor
final class AppState: ObservableObject {
    @Published var connectionState: ConnectionState = .disconnected
    @Published var parameters: [Parameter] = []
    @Published var firmwareInfo: FirmwareInfo?
    @Published var statusMessage: String = "Tap Connect to link to the ESC."
    @Published var isBusy = false

    private let client: WiFiLinkerClientProtocol
    private var cancellables = Set<AnyCancellable>()

    init(client: WiFiLinkerClientProtocol = MockWiFiLinkerClient()) {
        self.client = client
        client.connectionState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.connectionState = state
                switch state {
                case .connected:
                    self?.statusMessage = "Connected. Loading parameters…"
                case .disconnected:
                    self?.statusMessage = "Disconnected."
                    self?.parameters = []
                case .connecting:
                    self?.statusMessage = "Connecting…"
                case .error(let message):
                    self?.statusMessage = "Error: \(message)"
                }
            }
            .store(in: &cancellables)
    }

    func connect() {
        guard !isBusy else { return }
        isBusy = true
        Task {
            do {
                try await client.connect()
                let info = try await client.getFirmwareInfo()
                firmwareInfo = info
                parameters = try await client.getAllParameters()
                statusMessage = "Connected — \(info.version)"
            } catch {
                statusMessage = "Connection failed: \(error.localizedDescription)"
            }
            isBusy = false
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

    func update(_ parameter: Parameter, to value: String) {
        Task {
            do {
                try await client.setParameter(named: parameter.name, value: value)
                try await client.saveConfiguration()
                if let index = parameters.firstIndex(where: { $0.id == parameter.id }) {
                    parameters[index].value = value
                }
                statusMessage = "Saved \(parameter.name) = \(value)"
            } catch {
                statusMessage = "Failed to set \(parameter.name): \(error.localizedDescription)"
            }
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
                    ParameterListView(appState: appState)
                default:
                    ConnectionView(appState: appState)
                }
            }
            .navigationTitle("ESC Tuner")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if appState.connectionState == .connected {
                        Button("Disconnect") { appState.disconnect() }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Text(appState.statusMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(8)
            }
        }
    }
}

// MARK: - Connection Screen

struct ConnectionView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "bolt.car")
                .font(.system(size: 72))
                .foregroundStyle(.tint)
            Text("ESC Tuner")
                .font(.largeTitle.bold())
            Text("Tune your ESCape32 ESC over the WiFi Linker.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            if let info = appState.firmwareInfo {
                Label(info.version, systemImage: "cpu")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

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

            Spacer()
        }
    }
}

// MARK: - Parameter List

struct ParameterListView: View {
    @ObservedObject var appState: AppState
    @State private var searchText = ""
    @State private var selectedCategory: Parameter.ParameterCategory?

    var filtered: [Parameter] {
        parameters.filter { parameter in
            (selectedCategory == nil || parameter.category == selectedCategory) &&
            (searchText.isEmpty ||
             parameter.name.localizedCaseInsensitiveContains(searchText) ||
             (parameter.description ?? "").localizedCaseInsensitiveContains(searchText))
        }
    }

    var grouped: [(Parameter.ParameterCategory, [Parameter])] {
        let groups = Dictionary(grouping: filtered, by: { $0.category })
        return Parameter.ParameterCategory.allCases.compactMap { category in
            guard let items = groups[category], !items.isEmpty else { return nil }
            return (category, items)
        }
    }

    var parameters: [Parameter] { appState.parameters }

    var body: some View {
        List {
            ForEach(grouped, id: \.0) { category, items in
                Section(category.rawValue) {
                    ForEach(items) { parameter in
                        NavigationLink {
                            ParameterDetailView(parameter: parameter, appState: appState)
                        } label: {
                            ParameterRow(parameter: parameter)
                        }
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Search parameters")
    }
}

struct ParameterRow: View {
    let parameter: Parameter

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(parameter.name)
                    .font(.body.monospaced())
                Spacer()
                Text(parameter.value)
                    .font(.body.monospaced())
                    .foregroundStyle(.secondary)
            }
            if let description = parameter.description {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Parameter Detail

struct ParameterDetailView: View {
    let parameter: Parameter
    @ObservedObject var appState: AppState
    @State private var draftValue: String = ""
    @State private var saved = false

    var body: some View {
        Form {
            Section("What this does") {
                Text(parameter.description ?? "No description available for this parameter.")
                    .font(.callout)
            }

            Section("Value") {
                TextField("Value", text: $draftValue)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .font(.body.monospaced())

                if let bounds = parameter.bounds {
                    Text("Range: \(bounds.min) – \(bounds.max)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !parameter.enumValues.isEmpty {
                    Picker("Options", selection: $draftValue) {
                        ForEach(parameter.enumValues, id: \.self) { value in
                            Text(value).tag(value)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Button {
                    appState.update(parameter, to: draftValue)
                    saved = true
                } label: {
                    Label(saved ? "Saved" : "Save to ESC", systemImage: saved ? "checkmark.circle.fill" : "square.and.arrow.down")
                }
                .disabled(draftValue.isEmpty || draftValue == parameter.value)
            }

            Section("Current") {
                LabeledContent("Value", value: parameter.value)
                LabeledContent("Category", value: parameter.category.rawValue)
            }
        }
        .navigationTitle(parameter.name)
        .onAppear { draftValue = parameter.value }
    }
}

#Preview {
    RootView()
}