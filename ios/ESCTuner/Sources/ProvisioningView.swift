import SwiftUI
import Network
import Combine

// MARK: - Network Provisioning State

enum ProvisioningState: Equatable {
    case checkingNetwork      // Scanning for the Linker
    case notOnLinkerNetwork   // User needs to join Wi-Fi
    case linkerDetected       // Found the Linker, ready to connect
    case connecting           // Establishing WebSocket connection
    case connected            // Fully operational
    case error(String)        // Something went wrong
}

// MARK: - Network Monitor

@MainActor
final class NetworkMonitor: ObservableObject {
    @Published var state: ProvisioningState = .checkingNetwork
    @Published var linkerHostname: String?
    
    private var monitor: NWPathMonitor?
    private var checker: NWConnection?
    private var checkTask: Task<Void, Never>?
    
    private let linkerIP = "192.168.4.1"
    private let linkerPort: UInt16 = 80
    private let linkerHostname = "escape32.local"
    
    init() {
        startMonitoring()
    }
    
    func startMonitoring() {
        state = .checkingNetwork
        checkForLinker()
        
        // Re-check every 3 seconds
        checkTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                await checkForLinker()
            }
        }
    }
    
    func stopMonitoring() {
        checkTask?.cancel()
        checkTask = nil
        monitor?.cancel()
        monitor = nil
    }
    
    private func checkForLinker() async {
        // Try connecting to the Linker's HTTP server
        let connection = NWConnection(host: NWEndpoint.Host(linkerIP),
                                     port: NWEndpoint.Port(integerLiteral: linkerPort),
                                     using: .tcp)
        
        let connected = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            var resumed = false
            
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if !resumed {
                        resumed = true
                        continuation.resume(returning: true)
                    }
                case .failed, .cancelled:
                    if !resumed {
                        resumed = true
                        continuation.resume(returning: false)
                    }
                default:
                    break
                }
            }
            
            connection.start(queue: .global())
            
            // Timeout after 2 seconds
            DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                if !resumed {
                    resumed = true
                    continuation.resume(returning: false)
                }
            }
        }
        
        connection.cancel()
        
        await MainActor.run {
            if connected {
                state = .linkerDetected
                self.linkerHostname = linkerHostname
            } else if state != .connected {
                state = .notOnLinkerNetwork
            }
        }
    }
    
    func markConnected() {
        state = .connected
        checkTask?.cancel()
    }
    
    func markDisconnected() {
        state = .notOnLinkerNetwork
        startMonitoring()
    }
}

// MARK: - Provisioning View

struct ProvisioningView: View {
    @ObservedObject var networkMonitor: NetworkMonitor
    @ObservedObject var appState: AppState
    @State private var showHelp = false
    
    var body: some View {
        VStack(spacing: 0) {
            switch networkMonitor.state {
            case .checkingNetwork:
                CheckingView()
            case .notOnLinkerNetwork:
                NotOnNetworkView(showHelp: $showHelp)
            case .linkerDetected:
                LinkerDetectedView(networkMonitor: networkMonitor, appState: appState)
            case .connecting:
                ConnectingView()
            case .connected:
                TuningView(appState: appState)
            case .error(let message):
                ErrorView(message: message, networkMonitor: networkMonitor)
            }
        }
        .sheet(isPresented: $showHelp) {
            HelpSheet()
        }
        .navigationTitle("ESC Tuner")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Checking State

struct CheckingView: View {
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Looking for your ESCape32 Linker…")
                .font(.headline)
            Text("Make sure the Linker is powered from the ESC")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
        }
    }
}

// MARK: - Not on Network State

struct NotOnNetworkView: View {
    @Binding var showHelp: Bool
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer().frame(height: 40)
                
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 64))
                    .foregroundStyle(.orange)
                
                Text("Join the Linker's Network")
                    .font(.title2.bold())
                
                Text("Your ESCape32 WiFi Linker creates its own Wi-Fi network. Join it to tune your ESC.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                // Step-by-step instructions
                VStack(alignment: .leading, spacing: 16) {
                    ProvisioningStep(number: 1, 
                                    title: "Open Settings",
                                    description: "Go to your iPhone's Settings app")
                    
                    ProvisioningStep(number: 2,
                                    title: "Tap Wi-Fi",
                                    description: "Find the Wi-Fi settings")
                    
                    ProvisioningStep(number: 3,
                                    title: "Join ESCape32-WiFi-Link",
                                    description: "Look for a network named \"ESCape32-WiFi-Link\" (no password required)",
                                    highlight: true)
                    
                    ProvisioningStep(number: 4,
                                    title: "Come back here",
                                    description: "This app will detect the Linker automatically")
                }
                .padding(.horizontal)
                
                Button {
                    showHelp = true
                } label: {
                    Label("Need help?", systemImage: "questionmark.circle")
                }
                .buttonStyle(.bordered)
                
                Spacer().frame(height: 20)
            }
        }
    }
}

struct ProvisioningStep: View {
    let number: Int
    let title: String
    let description: String
    var highlight: Bool = false
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(highlight ? Color.orange : Color.gray.opacity(0.2))
                    .frame(width: 32, height: 32)
                Text("\(number)")
                    .font(.headline)
                    .foregroundStyle(highlight ? .white : .primary)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
        }
        .padding()
        .background(highlight ? Color.orange.opacity(0.1) : Color.clear)
        .cornerRadius(12)
    }
}

// MARK: - Linker Detected State

struct LinkerDetectedView: View {
    @ObservedObject var networkMonitor: NetworkMonitor
    @ObservedObject var appState: AppState
    @State private var isConnecting = false
    
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)
            
            Text("Linker Detected!")
                .font(.title2.bold())
            
            if let hostname = networkMonitor.linkerHostname {
                Text("Found \(hostname)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            Text("Your ESCape32 WiFi Linker is ready. Tap below to connect and start tuning.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button {
                isConnecting = true
                networkMonitor.state = .connecting
                Task {
                    do {
                        try await appState.client.connect()
                        networkMonitor.markConnected()
                    } catch {
                        networkMonitor.state = .error(error.localizedDescription)
                    }
                    isConnecting = false
                }
            } label: {
                HStack {
                    if isConnecting {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    }
                    Text(isConnecting ? "Connecting…" : "Connect to ESC")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isConnecting)
            .padding(.horizontal, 40)
            
            Spacer()
        }
    }
}

// MARK: - Connecting State

struct ConnectingView: View {
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Connecting to your ESC…")
                .font(.headline)
            Spacer()
        }
    }
}

// MARK: - Error State

struct ErrorView: View {
    let message: String
    @ObservedObject var networkMonitor: NetworkMonitor
    
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.red)
            Text("Connection Failed")
                .font(.title2.bold())
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button("Try Again") {
                networkMonitor.startMonitoring()
            }
            .buttonStyle(.borderedProminent)
            
            Spacer()
        }
    }
}

// MARK: - Help Sheet

struct HelpSheet: View {
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Can't find the network?")
                        .font(.title2.bold())
                    
                    GroupBox {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Make sure the Linker is powered", systemImage: "1.circle.fill")
                            Label("The Linker gets power from the ESC. Connect your battery or USB programmer.", systemImage: "info.circle")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    GroupBox {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Check your Wi-Fi settings", systemImage: "2.circle.fill")
                            Label("Some phones hide networks that don't have internet. Look under \"Other Networks\" or pull down to refresh.", systemImage: "info.circle")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    GroupBox {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Forget other Wi-Fi networks", systemImage: "3.circle.fill")
                            Label("If your phone is connected to home Wi-Fi, it may not auto-join the Linker. Turn off other networks temporarily.", systemImage: "info.circle")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    GroupBox {
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Power cycle the Linker", systemImage: "4.circle.fill")
                            Label("Disconnect power from the ESC for 5 seconds, then reconnect. The Linker's LED should blink.", systemImage: "info.circle")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    
                    Divider()
                    
                    Text("Still stuck?")
                        .font(.headline)
                    Text("The WiFi Linker creates an open network named \"ESCape32-WiFi-Link\". If you don't see it after 30 seconds, the Linker may not be powered or may need to be re-flashed.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .navigationTitle("Troubleshooting")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}