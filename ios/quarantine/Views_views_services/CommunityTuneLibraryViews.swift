import SwiftUI
import Combine

// MARK: - Community Tune Library View

/// Main view for browsing the community tune library
struct CommunityTuneLibraryView: View {
    @StateObject private var viewModel: TuneLibraryViewModel
    @State private var showSettings = false
    
    init(
        tuneLibraryService: TuneLibraryServiceProtocol,
        authService: AuthenticationServiceProtocol,
        profileStorageService: ProfileStorageService = .shared
    ) {
        _viewModel = StateObject(wrappedValue: TuneLibraryViewModel(
            tuneLibraryService: tuneLibraryService,
            authService: authService,
            profileStorageService: profileStorageService
        ))
    }
    
    var body: some View {
        NavigationView {
            Group {
                if !viewModel.tunes.isEmpty || viewModel.isLoading {
                    tuneListView
                } else if let errorMessage = viewModel.errorMessage {
                    errorView(message: errorMessage)
                } else {
                    emptyView
                }
            }
            .navigationTitle("Tune Library")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: {
                        viewModel.showFilterSheet = true
                    }) {
                        Image(systemName: viewModel.filter.isActive ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                            .foregroundColor(viewModel.filter.isActive ? .accentColor : .primary)
                    }
                }
            }
            .sheet(isPresented: $viewModel.showFilterSheet) {
                TuneFilterSheet(viewModel: viewModel)
            }
            .overlay {
                if viewModel.isLoading {
                    ProgressView("Loading tunes...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color(.systemBackground).opacity(0.9))
                }
            }
            .alert(isPresented: $viewModel.showDownloadSuccess) {
                Alert(
                    title: Text("Success"),
                    message: Text(viewModel.successMessage ?? ""),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }
    
    // MARK: - Subviews
    
    private var tuneListView: some View {
        List {
            // Search bar
            Section {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Search tunes...", text: $viewModel.filter.searchText)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                }
            }
            
            // Filter summary
            if viewModel.filter.isActive {
                Section {
                    FilterSummaryView(filter: viewModel.filter) {
                        viewModel.clearFilters()
                    }
                }
            }
            
            // Tunes
            Section(header: Text("Community Tunes (\(viewModel.tunes.count))")) {
                ForEach(viewModel.tunes) { tune in
                    NavigationLink(destination: TuneDetailView(
                        tune: tune,
                        viewModel: viewModel
                    )) {
                        CommunityTuneRowView(tune: tune)
                    }
                }
            }
        }
        .listStyle(InsetGroupedListStyle())
        .refreshable {
            viewModel.loadTunes()
        }
    }
    
    private var emptyView: some View {
        VStack(spacing: 20) {
            Image(systemName: "music.note.list")
                .font(.system(size: 60))
                .foregroundColor(.purple)
            
            Text("No Tunes Found")
                .font(.title2)
                .fontWeight(.semibold)
            
            Text(viewModel.errorMessage ?? "Try adjusting your search or filters")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            if viewModel.filter.isActive {
                Button("Clear All Filters") {
                    viewModel.clearFilters()
                }
                .buttonStyle(.bordered)
            }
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
                viewModel.loadTunes()
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }
}

// MARK: - Community Tune Row View

/// Row view for displaying a tune in the list
struct CommunityTuneRowView: View {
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
                
                // Attribution
                Text("by \(tune.sharedByName)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Tune Detail View

/// Detailed view of a community tune
struct TuneDetailView: View {
    let tune: CommunityTune
    @ObservedObject var viewModel: TuneLibraryViewModel
    @State private var showApplySheet = false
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
                        Label(tune.sharedByName, systemImage: "person.circle.fill")
                            .font(.caption)
                            .foregroundColor(.accentColor)
                        
                        Spacer()
                        
                        Text(tune.createdAt, style: .date)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Divider()
                
                // Metadata
                VStack(alignment: .leading, spacing: 12) {
                    MetadataRow(label: "Vehicle Type", value: tune.vehicleType, icon: "car.fill")
                    MetadataRow(label: "Motor KV", value: "\(tune.motorKV)KV", icon: "bolt.fill")
                    MetadataRow(label: "Downloads", value: "\(tune.downloadCount)", icon: "arrow.down.circle.fill")
                    MetadataRow(label: "Pole Count", value: "\(tune.profile.motorSpec.poleCount)", icon: "gearshape.2.fill")
                }
                
                Divider()
                
                // Parameters preview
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
                    if viewModel.isTuneDownloaded(tune.id) {
                        Label("Already Downloaded", systemImage: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.headline)
                    } else {
                        Button(action: {
                            Task {
                                await viewModel.downloadAndApplyTune(tune)
                            }
                        }) {
                            HStack {
                                if let progress = viewModel.getDownloadProgress(for: tune.id) {
                                    ProgressView(value: progress)
                                        .progressViewStyle(LinearProgressViewStyle())
                                } else {
                                    Image(systemName: "arrow.down.circle.fill")
                                    Text("Download Tune")
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                        }
                        .disabled(viewModel.getDownloadProgress(for: tune.id) != nil)
                    }
                    
                    Button(action: {
                        showApplySheet = true
                    }) {
                        Label("Apply to Vehicle", systemImage: "car.fill")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.purple)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                    }
                    .disabled(!viewModel.isTuneDownloaded(tune.id))
                    
                    Button(role: .destructive, action: {
                        Task {
                            await viewModel.reportTune(tune, reason: "User reported")
                        }
                    }) {
                        Label("Report Problem", systemImage: "exclamationmark.triangle")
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
        .sheet(isPresented: $showApplySheet) {
            ApplyTuneSheet(tune: tune, viewModel: viewModel)
        }
    }
}

// MARK: - Parameter Row View

/// Row view for displaying a parameter in the detail view
struct ParameterRowView: View {
    let name: String
    let value: String
    
    var body: some View {
        HStack {
            Text(name)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Metadata Row View

/// Row view for displaying metadata in the detail view
struct MetadataRow: View {
    let label: String
    let value: String
    let icon: String
    
    var body: some View {
        HStack {
            Label(label, systemImage: icon)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
        }
    }
}

// MARK: - Filter Summary View

/// View showing active filters with clear option
struct FilterSummaryView: View {
    let filter: TuneLibraryFilter
    let onClear: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Active Filters")
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if !filter.searchText.isEmpty {
                    Text("Search: \"\(filter.searchText)\"")
                        .font(.caption)
                }
                
                if let vehicleType = filter.vehicleType {
                    Text("Type: \(vehicleType)")
                        .font(.caption)
                }
                
                if let kvRange = filter.motorKVRange {
                    Text("KV: \(kvRange.lowerBound)-\(kvRange.upperBound)")
                        .font(.caption)
                }
            }
            
            Spacer()
            
            Button("Clear", action: onClear)
                .font(.caption)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Filter Sheet

/// Sheet for filtering tunes
struct TuneFilterSheet: View {
    @ObservedObject var viewModel: TuneLibraryViewModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedVehicleType: String?
    @State private var selectedSortOption: TuneLibraryFilter.TuneSortOption = .popularity
    @State private var kvRangeMin: Double = 1000
    @State private var kvRangeMax: Double = 5000
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Vehicle Type")) {
                    Picker("Type", selection: $selectedVehicleType) {
                        Text("All Types").tag(nil as String?)
                        ForEach(["Crawler", "Basher", "Drift", "Street", "Race", "Other"], id: \.self) { type in
                            Text(type).tag(type as String?)
                        }
                    }
                    .pickerStyle(MenuPickerStyle())
                }
                
                Section(header: Text("Motor KV Range")) {
                    VStack {
                        Text("\(Int(kvRangeMin))KV - \(Int(kvRangeMax))KV")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        RangeSlider(
                            lowerBound: $kvRangeMin,
                            upperBound: $kvRangeMax,
                            range: 1000...5000
                        )
                    }
                }
                
                Section(header: Text("Sort By")) {
                    Picker("Sort", selection: $selectedSortOption) {
                        ForEach(TuneLibraryFilter.TuneSortOption.allCases, id: \.self) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }
                
                Section {
                    Button("Apply Filters") {
                        viewModel.filter.vehicleType = selectedVehicleType
                        viewModel.filter.motorKVRange = Int(kvRangeMin)...Int(kvRangeMax)
                        viewModel.filter.sortBy = selectedSortOption
                        dismiss()
                    }
                    .frame(maxWidth: .infinity)
                    
                    Button("Clear All Filters", role: .destructive) {
                        viewModel.clearFilters()
                        dismiss()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Filter Tunes")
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

// MARK: - Apply Tune Sheet

/// Sheet for applying a downloaded tune to a vehicle
struct ApplyTuneSheet: View {
    let tune: CommunityTune
    @ObservedObject var viewModel: TuneLibraryViewModel
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedVehicleID: UUID?
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Select Vehicle")) {
                    // In a real implementation, this would load vehicles from storage
                    // For demo, we'll show a placeholder
                    Text("Vehicle selection would appear here")
                        .foregroundColor(.secondary)
                }
                
                Section {
                    Button("Apply Tune") {
                        if let vehicleID = selectedVehicleID {
                            Task {
                                await viewModel.applyTuneToVehicle(tune, toVehicle: vehicleID)
                                dismiss()
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .disabled(selectedVehicleID == nil)
                }
            }
            .navigationTitle("Apply Tune")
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

// MARK: - Range Slider (Simple Implementation)

/// Simple range slider for KV filtering
struct RangeSlider: View {
    @Binding var lowerBound: Double
    @Binding var upperBound: Double
    let range: ClosedRange<Double>
    
    var body: some View {
        VStack {
            Slider(value: $lowerBound, in: range)
            Slider(value: $upperBound, in: range)
        }
    }
}

// MARK: - Preview

#Preview {
    CommunityTuneLibraryView(
        tuneLibraryService: MockTuneLibraryService(),
        authService: MockAuthenticationService()
    )
}