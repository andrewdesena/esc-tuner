import SwiftUI
import Combine

// MARK: - Throttle Curve Editor View

struct ThrottleCurveEditorView: View {
    @StateObject private var viewModel: ThrottleCurveViewModel
    @EnvironmentObject var appState: AppState
    @State private var showPresets = false
    @State private var showExportSheet = false
    @State private var exportedJSON = ""
    
    init(viewModel: ThrottleCurveViewModel = ThrottleCurveViewModel()) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Curve preview
            CurvePreviewView(curve: viewModel.curve)
                .frame(height: 300)
                .background(Color(.systemBackground))
                .overlay(
                    // Draggable points overlay
                    GeometryReader { geometry in
                        ForEach(viewModel.curve.points) { point in
                            DraggablePointView(
                                point: point,
                                isSelected: viewModel.selectedPointId == point.id,
                                geometry: geometry,
                                onDrag: { newInput, newOutput in
                                    viewModel.updateDrag(inputPercent: newInput, outputPercent: newOutput)
                                },
                                onTap: {
                                    viewModel.selectedPointId = point.id
                                }
                            )
                        }
                    }
                )
            
            Divider()
            
            // Controls
            ScrollView {
                VStack(spacing: 16) {
                    // Curve info
                    HStack {
                        Text(viewModel.curveName())
                            .font(.headline)
                        
                        Spacer()
                        
                        Menu {
                            Button("Linear") {
                                viewModel.applyPreset(ThrottleCurve.defaultPoints()
                                    .let { ThrottleCurve(points: $0, name: "Linear") })
                            }
                            Button("Aggressive") {
                                viewModel.applyPreset(ThrottleCurve.aggressiveCurve())
                            }
                            Button("Progressive") {
                                viewModel.applyPreset(ThrottleCurve.progressiveCurve())
                            }
                            Button("Digital") {
                                viewModel.applyPreset(ThrottleCurve.digitalCurve())
                            }
                        } label: {
                            Label("Presets", systemImage: "slider.horizontal.3")
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal)
                    
                    // Point management
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Control Points")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        ForEach(viewModel.curve.points) { point in
                            PointRowView(
                                point: point,
                                isSelected: viewModel.selectedPointId == point.id,
                                onSelect: {
                                    viewModel.selectedPointId = point.id
                                },
                                onDelete: {
                                    viewModel.removePoint(id: point.id)
                                }
                            )
                        }
                        
                        // Add point button
                        Button {
                            // Add point at midpoint between first and last
                            let midInput = 50.0
                            let midOutput = viewModel.curve.outputFor(input: midInput)
                            viewModel.addPoint(inputPercent: midInput, outputPercent: midOutput)
                        } label: {
                            Label("Add Point", systemImage: "plus.circle")
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal)
                    
                    Divider()
                    
                    // Action buttons
                    HStack(spacing: 12) {
                        Button {
                            showPresets = true
                        } label: {
                            Label("Load Preset", systemImage: "tray.and.arrow.down")
                        }
                        .buttonStyle(.bordered)
                        
                        Button {
                            Task {
                                do {
                                    try await viewModel.saveToProfile()
                                } catch {
                                    // Show error alert
                                }
                            }
                        } label: {
                            Label("Save to Profile", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.borderedProminent)
                        
                        Button {
                            exportedJSON = String(data: (try? JSONEncoder().encode(viewModel.curve)) ?? Data(), encoding: .utf8) ?? "{}"
                            showExportSheet = true
                        } label: {
                            Label("Export JSON", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
        }
        .navigationTitle("Throttle Curve")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Text("Presets")
                    Divider()
                    Button("Linear") {
                        viewModel.applyPreset(ThrottleCurve(points: ThrottleCurve.defaultPoints(), name: "Linear"))
                    }
                    Button("Aggressive") {
                        viewModel.applyPreset(ThrottleCurve.aggressiveCurve())
                    }
                    Button("Progressive") {
                        viewModel.applyPreset(ThrottleCurve.progressiveCurve())
                    }
                    Button("Digital") {
                        viewModel.applyPreset(ThrottleCurve.digitalCurve())
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
            }
        }
        .sheet(isPresented: $showExportSheet) {
            JSONExportSheet(jsonString: exportedJSON)
        }
    }
}

// Extension for let binding
extension Array {
    func `let`<T>(_ transform: (Array) -> T) -> T {
        return transform(self)
    }
}

// MARK: - Curve Preview View

struct CurvePreviewView: View {
    let curve: ThrottleCurve
    
    var body: some View {
        Canvas { context, size in
            // Draw grid lines
            drawGrid(context: context, size: size)
            
            // Draw the curve
            drawCurve(context: context, size: size)
            
            // Draw axes
            drawAxes(context: context, size: size)
        }
    }
    
    private func drawGrid(context: GraphicsContext, size: CGSize) {
        let path = Path()
        
        // Vertical lines
        for i in 0...10 {
            let x = size.width * CGFloat(i) / 10.0
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
        }
        
        // Horizontal lines
        for i in 0...10 {
            let y = size.height * CGFloat(i) / 10.0
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
        }
        
        context.stroke(path, with: .color(.gray.opacity(0.2)), lineWidth: 0.5)
    }
    
    private func drawCurve(context: GraphicsContext, size: CGSize) {
        let samples = curve.samplePoints(count: 100)
        guard samples.count > 1 else { return }
        
        let path = Path()
        
        for (index, sample) in samples.enumerated() {
            let x = size.width * CGFloat(sample.input / 100.0)
            let y = size.height * CGFloat(1.0 - sample.output / 100.0) // Invert Y axis
            
            if index == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }
        
        context.stroke(path, with: .color(.blue), lineWidth: 3)
        
        // Fill area under curve with gradient
        let fillPath = path
        fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
        fillPath.addLine(to: CGPoint(x: 0, y: size.height))
        fillPath.closeSubpath()
        
        context.fill(fillPath, with: .linearGradient(
            Gradient(colors: [.blue.opacity(0.3), .blue.opacity(0.05)]),
            startPoint: CGPoint(x: 0, y: 0),
            endPoint: CGPoint(x: 0, y: size.height)
        ))
    }
    
    private func drawAxes(context: GraphicsContext, size: CGSize) {
        let path = Path()
        
        // X axis
        path.move(to: CGPoint(x: 0, y: size.height))
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        
        // Y axis
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        
        context.stroke(path, with: .color(.gray), lineWidth: 1)
        
        // Labels
        context.draw(Text("Input %").font(.caption), at: CGPoint(x: size.width / 2, y: size.height + 20))
        context.draw(Text("Output %").font(.caption).rotationEffect(.degrees(-90)), at: CGPoint(x: -20, y: size.height / 2))
    }
}

// MARK: - Draggable Point View

struct DraggablePointView: View {
    let point: ThrottleCurvePoint
    let isSelected: Bool
    let geometry: GeometryProxy
    let onDrag: (Double, Double) -> Void
    let onTap: () -> Void
    
    @State private var dragOffset: CGSize = .zero
    
    var body: some View {
        Circle()
            .fill(isSelected ? Color.orange : Color.blue)
            .frame(width: isSelected ? 20 : 16, height: isSelected ? 20 : 16)
            .overlay(
                Circle()
                    .stroke(Color.white, lineWidth: 2)
            )
            .position(
                x: geometry.size.width * CGFloat(point.inputPercent / 100.0),
                y: geometry.size.height * CGFloat(1.0 - point.outputPercent / 100.0)
            )
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = value.translation
                        
                        let newX = geometry.size.width * CGFloat(point.inputPercent / 100.0) + value.translation.width
                        let newY = geometry.size.height * CGFloat(1.0 - point.outputPercent / 100.0) + value.translation.height
                        
                        let newInput = Double(newX / geometry.size.width) * 100.0
                        let newOutput = Double(1.0 - newY / geometry.size.height) * 100.0
                        
                        onDrag(max(0, min(100, newInput)), max(0, min(100, newOutput)))
                    }
                    .onEnded { _ in
                        dragOffset = .zero
                    }
            )
            .onTapGesture {
                onTap()
            }
    }
}

// MARK: - Point Row View

struct PointRowView: View {
    let point: ThrottleCurvePoint
    let isSelected: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(format: "Input: %.1f%%", point.inputPercent))
                    .font(.caption)
                Text(String(format: "Output: %.1f%%", point.outputPercent))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if isSelected {
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Image(systemName: "trash.circle")
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(isSelected ? Color.blue.opacity(0.1) : Color.clear)
        .cornerRadius(6)
        .onTapGesture {
            onSelect()
        }
    }
}

// MARK: - JSON Export Sheet

struct JSONExportSheet: View {
    let jsonString: String
    @Environment(\.dismiss) private var dismiss
    @State private var copiedToClipboard = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                Text(jsonString)
                    .font(.system(.caption, design: .monospaced))
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("Export JSON")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        UIPasteboard.general.string = jsonString
                        copiedToClipboard = true
                        
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            copiedToClipboard = false
                        }
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                    }
                }
            }
        }
    }
}

// MARK: - Preview

struct ThrottleCurveEditorView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            ThrottleCurveEditorView()
                .environmentObject(AppState())
        }
    }
}