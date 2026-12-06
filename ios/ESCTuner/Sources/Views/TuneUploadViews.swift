import SwiftUI
import Combine

// MARK: - Upload Tune View

/// Main view for uploading a tune to the community library
struct UploadTuneView: View {
    @StateObject private var viewModel: TuneUploadViewModel
    @Environment(\.dismiss) private var dismiss
    
    init(
        tuneUploadService: TuneUploadServiceProtocol,
        authService: AuthenticationServiceProtocol,
        profile: Profile? = nil
    ) {
        _viewModel = StateObject(wrappedValue: TuneUploadViewModel(
            tuneUploadService: tuneUploadService,
            authService: authService,
            profile: profile
        ))
    }
    
    var body: some View {
        NavigationView {
            Form {
                // Profile Selection Section
                Section(header: Text("Profile")) {
                    if let profile = viewModel.$profile.wrappedValue as Profile? {
                        ProfileSummaryView(profile: profile)
                    } else {
                        Text("No profile selected")
                            .foregroundColor(.secondary)
                    }
                }
                
                // Tune Information Section
                Section(header: Text("Tune Information")) {
                    TextField("Title", text: $viewModel.title)
                        .disabled(viewModel.isUploading)
                    
                    TextEditor(text: $viewModel.description)
                        .frame(minHeight: 100)
                        .disabled(viewModel.isUploading)
                    
                    Picker("Vehicle Type", selection: $viewModel.vehicleType) {
                        ForEach(viewModel.getAvailableVehicleTypes(), id: \.self) { type in
                            Text(type).tag(type)
                        }
                    }
                    .disabled(viewModel.isUploading)
                }
                
                // Validation Errors Section
                if !viewModel.validationErrors.isEmpty {
                    Section(header: Text("Validation Errors")) {
                        ForEach(viewModel.validationErrors, id: \.self) { error in
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .foregroundColor(.red)
                                .font(.caption)
                        }
                    }
                }
                
                // Upload Button Section
                Section {
                    Button(action: {
                        viewModel.uploadTune()
                    }) {
                        HStack {
                            if viewModel.isUploading {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle())
                            } else {
                                Image(systemName: "cloud.upload.fill")
                                Text("Upload to Community Library")
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .disabled(viewModel.isUploading || !viewModel.validationErrors.isEmpty)
                }
            }
            .navigationTitle("Upload Tune")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(viewModel.isUploading)
                }
            }
            .alert(isPresented: $viewModel.showUploadSuccess) {
                Alert(
                    title: Text("Success"),
                    message: Text(viewModel.successMessage ?? ""),
                    dismissButton: .default(Text("OK")) {
                        dismiss()
                    }
                )
            }
            .alert(item: $viewModel.errorMessage) { message in
                Alert(
                    title: Text("Error"),
                    message: Text(message),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }
}

// MARK: - Profile Summary View

/// View showing a summary of the profile being uploaded
struct ProfileSummaryView: View {
    let profile: Profile
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(profile.name)
                .font(.headline)
            
            Text(profile.description)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(2)
            
            HStack {
                Label("\(profile.motorSpec.kv)KV", systemImage: "bolt.fill")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.2))
                    .cornerRadius(8)
                
                Label("\(profile.motorSpec.poleCount)-pole", systemImage: "gearshape.2.fill")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.purple.opacity(0.2))
                    .cornerRadius(8)
                
                Spacer()
                
                Text("\(profile.parameters.count) parameters")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - My Uploaded Tunes View

/// View for managing tunes uploaded by the current user
struct MyUploadedTunesView: View {
    @StateObject private var viewModel: MyUploadedTunesViewModel
    @State private var showUploadView = false
    @State private var selectedProfile: Profile?
    
    init(
        tuneUploadService: TuneUploadServiceProtocol,
        authService: AuthenticationServiceProtocol
    ) {
        _viewModel = StateObject(wrappedValue: MyUploadedTunesViewModel(
            tuneUploadService: tuneUploadService,
            authService: authService
        ))
    }
    
    var body: some View {
        NavigationView {
            Group {
                if viewModel.isLoading {
                    ProgressView("Loading your tunes...")
                } else if let errorMessage = viewModel.errorMessage {
                    errorView(message: errorMessage)
                } else if viewModel.uploadedTunes.isEmpty {
                    emptyView
                } else {
                    tunesListView
                }
            }
            .navigationTitle("My Uploaded Tunes")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        showUploadView = true
                    }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showUploadView) {
                UploadTuneView(
                    tuneUploadService: viewModel.tuneUploadService,
                    authService: viewModel.authService,
                    profile: selectedProfile
                )
            }
            .alert(isPresented: $viewModel.showDeleteConfirmation) {
                Alert(
                    title: Text("Delete Tune"),
                    message: Text("Are you sure you want to delete '\(viewModel.tuneToDelete?.title ?? "this tune")'? This action cannot be undone."),
                    primaryButton: .destructive(Text("Delete")) {
                        viewModel.confirmDeleteTune()
                    },
                    secondaryButton: .cancel(Text("Cancel")) {
                        viewModel.cancelDeleteTune()
                    }
                )
            }
        }
    }
    
    // MARK: - Subviews
    
    private var tunesListView: some View {
        List {
            Section(header: Text("Your Tunes (\(viewModel.uploadedTunes.count))")) {
                ForEach(viewModel.uploadedTunes) { tune in
                    NavigationLink(destination: UploadedTuneDetailView(
                        tune: tune,
                        viewModel: viewModel
                    )) {
                        UploadedTuneRowView(tune: tune)
                    }
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        viewModel.deleteTune(viewModel.uploadedTunes[index])
                    }
                }
            }
            
            // Statistics Section
            Section(header: Text("Statistics")) {
                MetadataRow(
                    label: "Total Uploads",
                    value: "\(viewModel.uploadedTunes.count)",
                    icon: "cloud.upload.fill"
                )
                
                MetadataRow(
                    label: "Total Downloads",
                    value: "\(viewModel.getTotalDownloads())",
                    icon: "arrow.down.circle.fill"
                )
                
                if let mostPopular = viewModel.getMostPopularTune() {
                    MetadataRow(
                        label: "Most Popular",
                        value: mostPopular.title,
                        icon: "star.fill"
                    )
                }
            }
        }
        .listStyle(InsetGroupedListStyle())
        .refreshable {
            viewModel.loadUserTunes()
        }
    }
    
    private var emptyView: some View {
        VStack(spacing: 20) {
            Image(systemName: "cloud.fill")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            Text("No Uploaded Tunes")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text("Upload your tunes to share them with the community")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Button("Upload Your First Tune") {
                showUploadView = true
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }
    
    private func errorView(message: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundColor(.orange)
            
            Text("Error")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Button("Try Again") {
                viewModel.loadUserTunes()
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }
}

// MARK: - Uploaded Tune Row View

/// Row view for displaying an uploaded tune in the list
struct UploadedTuneRowView: View {
    let tune: CommunityTune
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tune.title)
                        .font(.headline)
                    
                    Text(tune.description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                
                Spacer()
                
                // Download count badge
                VStack {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundColor(.blue)
                    Text("\(tune.downloadCount)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            HStack {
                // Vehicle type badge
                Label(tune.vehicleType, systemImage: "car.fill")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.purple.opacity(0.2))
                    .cornerRadius(8)
                
                // Motor KV badge
                Label("\(tune.motorKV)KV", systemImage: "bolt.fill")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange.opacity(0.2))
                    .cornerRadius(8)
                
                Spacer()
                
                // Upload date
                Text(tune.createdAt, style: .date)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Uploaded Tune Detail View

/// Detailed view of an uploaded tune with management options
struct UploadedTuneDetailView: View {
    let tune: CommunityTune
    @ObservedObject var viewModel: MyUploadedTunesViewModel
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(alignment: .leading, spacing: 12) {
                    Text(tune.title)
                        .font(.title)
                        .fontWeight(.bold)
                    
                    Text(tune.description)
                        .font(.body)
                        .foregroundColor(.secondary)
                    
                    HStack {
                        Label("Uploaded by you", systemImage: "person.circle.fill")
                            .font(.caption)
                            .foregroundColor(.accentColor)
                        
                        Spacer()
                        
                        Text(tune.createdAt, style: .date)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Divider()
                
                // Statistics
                VStack(alignment: .leading, spacing: 12) {
                    Text("Statistics")
                        .font(.headline)
                    
                    MetadataRow(label: "Downloads", value: "\(tune.downloadCount)", icon: "arrow.down.circle.fill")
                    MetadataRow(label: "Vehicle Type", value: tune.vehicleType, icon: "car.fill")
                    MetadataRow(label: "Motor KV", value: "\(tune.motorKV)KV", icon: "bolt.fill")
                    MetadataRow(label: "Pole Count", value: "\(tune.profile.motorSpec.poleCount)", icon: "gearshape.2.fill")
                    MetadataRow(label: "Upload Date", value: tune.createdAt.formatted(date: .abbreviated, time: .shortened), icon: "calendar")
                    
                    if tune.updatedAt != tune.createdAt {
                        MetadataRow(label: "Last Updated", value: tune.updatedAt.formatted(date: .abbreviated, time: .shortened), icon: "clock.arrow.circlepath")
                    }
                }
                
                Divider()
                
                // Parameters
                VStack(alignment: .leading, spacing: 12) {
                    Text("Tune Parameters")
                        .font(.headline)
                    
                    ForEach(Array(tune.profile.parameters.keys.sorted()), id: \.self) { key in
                        ParameterRowView(
                            name: key,
                            value: tune.profile.parameters[key] ?? ""
                        )
                    }
                }
                
                // Action buttons
                VStack(spacing: 12) {
                    Button(action: {
                        // In a real implementation, this would open an edit view
                        dismiss()
                    }) {
                        Label("Edit Tune", systemImage: "pencil")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                    
                    Button(role: .destructive, action: {
                        viewModel.deleteTune(tune)
                    }) {
                        Label("Delete Tune", systemImage: "trash")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.red.opacity(0.2))
                            .foregroundColor(.red)
                            .cornerRadius(10)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Tune Details")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Preview

#Preview {
    MyUploadedTunesView(
        tuneUploadService: MockTuneUploadService(tuneLibraryService: MockTuneLibraryService()),
        authService: MockAuthenticationService()
    )
}