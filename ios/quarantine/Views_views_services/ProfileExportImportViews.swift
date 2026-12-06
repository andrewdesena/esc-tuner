import SwiftUI
import UniformTypeIdentifiers

// MARK: - Profile Export/Import Views

struct ExportProfileView: View {
    let profile: Profile
    @Environment(\.dismiss) private var dismiss
    @State private var exportURL: URL?
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var showShareSheet = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                if let url = exportURL {
                    VStack(spacing: 15) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.green)
                        
                        Text("Profile Exported")
                            .font(.title2)
                        
                        Text(profile.name)
                            .font(.headline)
                        
                        Text(url.lastPathComponent)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Button("Share Profile") {
                            showShareSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .sheet(isPresented: $showShareSheet) {
                        ShareSheet(activityItems: [url])
                    }
                } else {
                    ProgressView("Exporting...")
                }
            }
            .padding()
            .navigationTitle("Export Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                exportProfile()
            }
            .alert("Export Failed", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    private func exportProfile() {
        do {
            exportURL = try ProfileExportImportService.shared.exportProfileToTempFile(profile)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

struct ImportProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showFilePicker = false
    @State private var importedProfile: Profile?
    @State private var showError = false
    @State private var errorMessage = ""
    
    var onImport: ((Profile) -> Void)?
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                if let profile = importedProfile {
                    VStack(spacing: 15) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.green)
                        
                        Text("Profile Imported")
                            .font(.title2)
                        
                        Text(profile.name)
                            .font(.headline)
                        
                        Text("Parameters: \(profile.parameters.count)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Button("Apply to ESC") {
                            if let onImport = onImport {
                                onImport(profile)
                                dismiss()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(onImport == nil)
                    }
                } else {
                    VStack(spacing: 15) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 60))
                            .foregroundColor(.blue)
                        
                        Text("Import Profile")
                            .font(.title2)
                        
                        Text("Select a JSON file to import a profile")
                            .multilineTextAlignment(.center)
                            .foregroundColor(.secondary)
                        
                        Button("Choose File") {
                            showFilePicker = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .padding()
            .navigationTitle("Import Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .fileImporter(
                isPresented: $showFilePicker,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
            .alert("Import Failed", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            
            do {
                let profile = try ProfileExportImportService.shared.importProfileFromFile(from: url)
                importedProfile = profile
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            
        case .failure(let error):
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - Profile List with Export/Import Actions

struct ProfileManagementView: View {
    @EnvironmentObject var appState: AppState
    @State private var showExportView = false
    @State private var showImportView = false
    @State private var profileToExport: Profile?
    
    var body: some View {
        List {
            Section(header: Text("Saved Profiles")) {
                ForEach(appState.profiles) { profile in
                    ProfileRow(profile: profile) {
                        profileToExport = profile
                        showExportView = true
                    }
                }
            }
            
            Section {
                Button("Import Profile") {
                    showImportView = true
                }
            }
        }
        .navigationTitle("Profiles")
        .sheet(isPresented: $showExportView) {
            if let profile = profileToExport {
                ExportProfileView(profile: profile)
            }
        }
        .sheet(isPresented: $showImportView) {
            ImportProfileView { importedProfile in
                appState.addImportedProfile(importedProfile)
            }
        }
    }
}

struct ProfileRow: View {
    let profile: Profile
    let onExport: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(profile.name)
                    .font(.headline)
                
                Text(profile.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text("KV: \(profile.motorSpec.kv) | Poles: \(profile.motorSpec.poleCount)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button(action: onExport) {
                Image(systemName: "square.and.arrow.up")
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }
}