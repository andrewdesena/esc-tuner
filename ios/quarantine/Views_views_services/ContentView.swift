import SwiftUI
import Combine

struct ContentView: View {
    @StateObject private var wifiClient = WiFiLinkerClient()
    @StateObject private var firmwareUpdateViewModel = FirmwareUpdateViewModel()
    @State private var showingConnectionSheet = false
    @State private var parameters: [String: String] = [:]
    @State private var firmwareInfo: String = ""
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Connection Status Section
                    ConnectionStatusView(wifiClient: wifiClient)
                    
                    // Firmware Update Section
                    FirmwareUpdateSection(viewModel: firmwareUpdateViewModel)
                    
                    // Parameters Section (if connected)
                    if wifiClient.isConnected {
                        ParametersSection(wifiClient: wifiClient, parameters: $parameters)
                        
                        // Firmware Info Section
                        FirmwareInfoSection(wifiClient: wifiClient, firmwareInfo: $firmwareInfo)
                    }
                    
                    // Action Buttons
                    VStack(spacing: 12) {
                        Button(action: {
                            showingConnectionSheet = true
                        }) {
                            Label("Connect to ESC", systemImage: "wifi")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }
                        
                        Button(action: {
                            firmwareUpdateViewModel.checkForUpdates()
                        }) {
                            Label("Check for Firmware Updates", systemImage: "arrow.down.circle")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.green)
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }
                        .disabled(firmwareUpdateViewModel.updateState == .checking)
                    }
                    .padding(.horizontal)
                }
                .padding()
            }
            .navigationTitle("ESC Tuner")
            .sheet(isPresented: $showingConnectionSheet) {
                ConnectionSheet(wifiClient: wifiClient)
            }
            .alert(item: $alertItem) { item in
                Alert(
                    title: Text(item.title),
                    message: Text(item.message),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }
    
    // Alert handling
    private var alertItem: AlertItem? {
        if firmwareUpdateViewModel.showUpdateAlert {
            switch firmwareUpdateViewModel.updateState {
            case .updateAvailable(let release):
                return AlertItem(
                    title: "Firmware Update Available",
                    message: """
                    New version: \(release.tagName)
                    
                    \(release.body.prefix(200))...
                    
                    To update, please use the WiFi Linker web interface manually.
                    """
                )
            case .error(let message):
                return AlertItem(
                    title: "Update Check Failed",
                    message: message
                )
            default:
                return nil
            }
        }
        return nil
    }
}

struct AlertItem: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

// MARK: - Subviews

struct ConnectionStatusView: View {
    @ObservedObject var wifiClient: WiFiLinkerClient
    
    var body: some View {
        VStack {
            Text("Connection Status")
                .font(.headline)
            
            HStack {
                Circle()
                    .fill(wifiClient.isConnected ? Color.green : Color.red)
                    .frame(width: 12, height: 12)
                
                Text(wifiClient.isConnected ? "Connected" : "Disconnected")
                    .font(.subheadline)
            }
            
            if let error = wifiClient.connectionError {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }
}

struct FirmwareUpdateSection: View {
    @ObservedObject var viewModel: FirmwareUpdateViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Firmware Updates")
                .font(.headline)
            
            switch viewModel.updateState {
            case .idle:
                Text("Tap \"Check for Firmware Updates\" to see if a new version is available.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    
            case .checking:
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Checking for updates...")
                        .font(.subheadline)
                }
                
            case .upToDate:
                Label("You have the latest firmware version", systemImage: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.subheadline)
                    
            case .updateAvailable(let release):
                VStack(alignment: .leading, spacing: 8) {
                    Label("Update available: \(release.tagName)", systemImage: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                        .font(.headline)
                    
                    Text("Published: \(release.publishedAt, style: .date)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text(release.body)
                        .font(.caption)
                        .lineLimit(3)
                    
                    Button(action: {
                        // Open GitHub release page in Safari
                        if let url = URL(string: release.htmlUrl) {
                            UIApplication.shared.open(url)
                        }
                    }) {
                        Text("View Release Notes")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                }
                
            case .error(let message):
                Label("Error: \(message)", systemImage: "xmark.circle.fill")
                    .foregroundColor(.red)
                    .font(.subheadline)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }
}

struct ParametersSection: View {
    @ObservedObject var wifiClient: WiFiLinkerClient
    @Binding var parameters: [String: String]
    
    var body: some View {
        VStack(alignment: .leading) {
            Text("ESC Parameters")
                .font(.headline)
            
            if parameters.isEmpty {
                Text("No parameters loaded")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                ForEach(Array(parameters.prefix(10)), id: \.key) { key, value in
                    HStack {
                        Text(key)
                            .font(.caption)
                            .fontWeight(.medium)
                        Spacer()
                        Text(value)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 2)
                }
                
                if parameters.count > 10 {
                    Text("... and \(parameters.count - 10) more parameters")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }
}

struct FirmwareInfoSection: View {
    @ObservedObject var wifiClient: WiFiLinkerClient
    @Binding var firmwareInfo: String
    
    var body: some View {
        VStack(alignment: .leading) {
            Text("Firmware Information")
                .font(.headline)
            
            if firmwareInfo.isEmpty {
                Button("Get Firmware Info") {
                    Task {
                        await wifiClient.getInfo()
                    }
                }
                .font(.caption)
            } else {
                Text(firmwareInfo)
                    .font(.caption)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }
}

struct ConnectionSheet: View {
    @ObservedObject var wifiClient: WiFiLinkerClient
    @Environment(\.dismiss) private var dismiss
    @State private var ipAddress = "192.168.4.1"
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("WiFi Linker Connection")) {
                    TextField("IP Address", text: $ipAddress)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                    
                    Button("Connect") {
                        Task {
                            await wifiClient.connect(to: ipAddress)
                            if wifiClient.isConnected {
                                dismiss()
                            }
                        }
                    }
                    .disabled(ipAddress.isEmpty)
                }
                
                Section {
                    Text("Make sure your device is connected to the ESCape32-WiFi-Link network before connecting.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Connect to ESC")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
