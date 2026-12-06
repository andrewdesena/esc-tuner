import SwiftUI

struct ParameterListView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedCategory: Parameter.ParameterCategory? = nil
    @State private var searchText = ""
    
    var filteredParameters: [Parameter] {
        var params = appState.parameters
        
        if let category = selectedCategory {
            params = params.filter { $0.category == category }
        }
        
        if !searchText.isEmpty {
            params = params.filter { 
                $0.name.localizedCaseInsensitiveContains(searchText) ||
                ($0.description?.localizedCaseInsensitiveContains(searchText) ?? false)
            }
        }
        
        return params
    }
    
    var groupedParameters: [(Parameter.ParameterCategory, [Parameter])] {
        let grouped = Dictionary(grouping: filteredParameters) { $0.category }
        return Parameter.ParameterCategory.allCases.compactMap { category in
            guard let params = grouped[category], !params.isEmpty else { return nil }
            return (category, params)
        }
    }
    
    var body: some View {
        List {
            ForEach(groupedParameters, id: \.0) { category, params in
                Section(header: Text(category.rawValue)) {
                    ForEach(params) { parameter in
                        NavigationLink(destination: ParameterDetailView(parameter: parameter)) {
                            ParameterRow(parameter: parameter)
                        }
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Search parameters")
        .navigationTitle("Parameters")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button(action: { selectedCategory = nil }) {
                        HStack {
                            Text("All Categories")
                            if selectedCategory == nil {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                    
                    Divider()
                    
                    ForEach(Parameter.ParameterCategory.allCases, id: \.self) { category in
                        Button(action: { selectedCategory = category }) {
                            HStack {
                                Text(category.rawValue)
                                if selectedCategory == category {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                }
            }
        }
        .refreshable {
            await appState.loadParameters()
        }
    }
}

struct ParameterRow: View {
    let parameter: Parameter
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(parameter.name)
                    .font(.headline)
                
                Spacer()
                
                Text(parameter.value)
                    .font(.body.monospaced())
                    .foregroundColor(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(6)
            }
            
            if let description = parameter.description {
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            
            if let bounds = parameter.bounds {
                Text("Range: \(bounds.min) - \(bounds.max)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct ParameterDetailView: View {
    let parameter: Parameter
    @EnvironmentObject var appState: AppState
    @State private var editingValue = ""
    @State private var isEditing = false
    @State private var showSaveConfirmation = false
    
    var body: some View {
        Form {
            Section(header: Text("Parameter")) {
                LabeledContent("Name") {
                    Text(parameter.name)
                }
                
                LabeledContent("Category") {
                    Text(parameter.category.rawValue)
                }
            }
            
            Section(header: Text("Current Value")) {
                if isEditing {
                    VStack(spacing: 12) {
                        TextField("Value", text: $editingValue)
                            .textFieldStyle(.roundedBorder)
                            .font(.title3.monospaced())
                        
                        if let bounds = parameter.bounds {
                            Text("Valid range: \(bounds.min) to \(bounds.max)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        HStack {
                            Button("Cancel") {
                                isEditing = false
                                editingValue = parameter.value
                            }
                            .buttonStyle(.bordered)
                            
                            Spacer()
                            
                            Button("Save") {
                                Task {
                                    await appState.setParameter(parameter, value: editingValue)
                                    isEditing = false
                                    showSaveConfirmation = true
                                }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                } else {
                    HStack {
                        Text(parameter.value)
                            .font(.title2.monospaced())
                            .foregroundColor(.blue)
                        
                        Spacer()
                        
                        Button {
                            editingValue = parameter.value
                            isEditing = true
                        } label: {
                            Image(systemName: "pencil.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            
            if let description = parameter.description {
                Section(header: Text("What This Does")) {
                    Text(description)
                        .font(.body)
                }
            }
            
            if let bounds = parameter.bounds {
                Section(header: Text("Bounds")) {
                    LabeledContent("Minimum") {
                        Text("\(bounds.min)")
                            .monospaced()
                    }
                    LabeledContent("Maximum") {
                        Text("\(bounds.max)")
                            .monospaced()
                    }
                }
            }
            
            if !parameter.enumValues.isEmpty {
                Section(header: Text("Valid Values")) {
                    ForEach(parameter.enumValues, id: \.self) { value in
                        HStack {
                            Text(value)
                                .monospaced()
                            Spacer()
                            if value == parameter.value {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(parameter.name)
        .navigationBarTitleDisplayMode(.inline)
        .alert("Parameter Updated", isPresented: $showSaveConfirmation) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Parameter '\(parameter.name)' has been updated to '\(editingValue)'")
        }
    }
}

struct ParameterBounds {
    let min: String
    let max: String
}

#Preview {
    NavigationView {
        ParameterListView()
            .environmentObject(AppState())
    }
}