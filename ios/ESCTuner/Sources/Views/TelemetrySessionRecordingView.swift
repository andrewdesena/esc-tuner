import SwiftUI
import Charts

@MainActor
struct TelemetrySessionRecordingView: View {
    @StateObject private var model = TelemetryViewModel()
    @State private var profileId: UUID?
    @State private var savedSession: TelemetrySession?
    @State private var showSaveDialog = false
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Recording controls
                Group {
                    if model.isRecording {
                        HStack {
                            Image(systemName: "record.circle.fill")
                                .foregroundColor(.red)
                            Text("Recording…")
                                .font(.headline)
                            Spacer()
                            if let start = model.recordingStartTime {
                                Text(formattedElapsed(since: start))
                                    .monospacedDigit()
                                    .foregroundColor(.secondary)
                            }
                        }
                        Button("Stop Recording") {
                            stopAndPrepareSave()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.red)
                    } else {
                        Button {
                            model.startRecording()
                        } label: {
                            Label("Start Recording", systemImage: "record.circle")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.isStreaming && !model.isLive)
                    }
                }
                .padding()
                .background(.quaternary)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                
                // Recorded session summary
                if let session = model.recordedSession ?? savedSession {
                    SessionSummaryCard(session: session)
                    
                    // Save to profile button
                    Button {
                        showSaveDialog = true
                    } label: {
                        Label("Save to Profile", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.bordered)
                    
                    // Replay button
                    Button {
                        if model.isReplaying {
                            model.stopReplay()
                        } else {
                            model.startReplay(session: session)
                        }
                    } label: {
                        Label(model.isReplaying ? "Stop Replay" : "Replay Session", 
                              systemImage: model.isReplaying ? "stop.fill" : "play.fill")
                    }
                    .buttonStyle(.bordered)
                    
                    // Playback controls
                    if model.isReplaying {
                        PlaybackControls(model: model, session: session)
                    }
                }
                
                // Telemetry graphs
                Text(model.status)
                    .accessibilityIdentifier("recordingStatus")
                
                ForEach(TelemetryType.allCases) { type in
                    VStack(alignment: .leading) {
                        Text(type.rawValue).font(.headline)
                        Text(model.isLive || model.isReplaying ? 
                             formatted(type.value(model.samples.last)) : "— stale / waiting")
                            .monospacedDigit()
                        Chart {
                            ForEach(model.samples) { sample in
                                if let value = type.value(sample) {
                                    LineMark(x: .value("Time", sample.timestamp), 
                                            y: .value(type.rawValue, value))
                                }
                            }
                        }
                        .frame(height: 150)
                        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
                    }
                    .padding().background(.quaternary).clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }.padding()
        }
        .navigationTitle("Session Recording")
        .onDisappear { model.stop() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { model.stop() } }
        .sheet(isPresented: $showSaveDialog) {
            SaveSessionDialog(model: model, profileId: $profileId, 
                            savedSession: $savedSession, showSaveDialog: $showSaveDialog)
        }
    }
    
    private func stopAndPrepareSave() {
        if let session = model.stopRecording() {
            savedSession = session
        }
    }
    
    private func formattedElapsed(since date: Date) -> String {
        let elapsed = Int(Date().timeIntervalSince(date))
        let minutes = elapsed / 60
        let seconds = elapsed % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    private func formatted(_ value: Double?) -> String { 
        value.map { String(format: "%.1f", $0) } ?? "—" 
    }
}

// MARK: - Supporting Views

struct SessionSummaryCard: View {
    let session: TelemetrySession
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Session Summary")
                .font(.headline)
            
            let summary = session.summary()
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                SummaryMetric(label: "Max RPM", value: String(format: "%.0f", summary.maxRPM))
                SummaryMetric(label: "Avg Current", value: String(format: "%.1f A", summary.avgCurrent))
                SummaryMetric(label: "Min Voltage", value: String(format: "%.1f V", summary.minVoltage))
                SummaryMetric(label: "Max Temp", value: String(format: "%.0f°C", summary.maxTemperature))
            }
            
            HStack {
                Label(formattedDuration(session.duration), systemImage: "clock")
                    .font(.caption)
                Spacer()
                Label(session.timestamp.formatted(date: .abbreviated, time: .shortened), 
                      systemImage: "calendar")
                    .font(.caption)
            }
            .foregroundColor(.secondary)
        }
        .padding()
        .background(.blue.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func formattedDuration(_ duration: TimeInterval) -> String {
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

struct SummaryMetric: View {
    let label: String
    let value: String
    
    var body: some View {
        VStack(alignment: .leading) {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Text(value)
                .font(.title3)
                .fontWeight(.semibold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct PlaybackControls: View {
    @ObservedObject var model: TelemetryViewModel
    let session: TelemetrySession
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button {
                    model.pauseReplay()
                } label: {
                    Image(systemName: "pause.fill")
                }
                .disabled(!model.isReplaying)
                
                Button {
                    model.resumeReplay()
                } label: {
                    Image(systemName: "play.fill")
                }
                .disabled(model.isReplaying)
                
                Button {
                    model.stopReplay()
                } label: {
                    Image(systemName: "stop.fill")
                }
                
                Spacer()
                
                Text("\(model.replayPosition) / \(model.replaySamples.count)")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.bordered)
            
            ProgressView(value: Double(model.replayPosition), 
                        total: Double(max(model.replaySamples.count, 1)))
                .progressViewStyle(.linear)
        }
        .padding()
        .background(.quaternary)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct SaveSessionDialog: View {
    @ObservedObject var model: TelemetryViewModel
    @Binding var profileId: UUID?
    @Binding var savedSession: TelemetrySession?
    @Binding var showSaveDialog: Bool
    @State private var profiles: [Profile] = []
    @State private var selectedProfileId: UUID?
    @State private var errorMessage: String?
    
    var body: some View {
        NavigationView {
            Form {
                Section("Save Session to Profile") {
                    if profiles.isEmpty {
                        Text("No profiles available. Create a profile first.")
                            .foregroundColor(.secondary)
                    } else {
                        Picker("Profile", selection: $selectedProfileId) {
                            ForEach(profiles) { profile in
                                Text(profile.name).tag(profile.id as UUID?)
                            }
                        }
                    }
                }
                
                if let error = errorMessage {
                    Section {
                        Text(error)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
                
                Section {
                    Button("Save") {
                        saveSession()
                    }
                    .disabled(selectedProfileId == nil)
                }
            }
            .navigationTitle("Save Session")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showSaveDialog = false
                    }
                }
            }
            .onAppear {
                loadProfiles()
                selectedProfileId = profileId
            }
        }
    }
    
    private func loadProfiles() {
        let storage = UserDefaultsLocalStorage()
        profiles = (try? storage.loadAllProfiles()) ?? []
    }
    
    private func saveSession() {
        guard let session = savedSession, let profileId = selectedProfileId else { return }
        
        let storage = UserDefaultsLocalStorage()
        do {
            try model.saveSession(session, toProfile: profileId, storage: storage)
            profileId = profileId
            showSaveDialog = false
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private extension TelemetryType {
    func value(_ sample: TelemetrySample?) -> Double? { sample.flatMap { value($0) } }
}