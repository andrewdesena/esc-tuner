import SwiftUI
import Charts

@MainActor
struct TelemetryDashboardView: View {
    @StateObject private var model = TelemetryViewModel()
    @State private var endpoint = "ws://192.168.4.1/ws"
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Stock WiFi Linker has no documented telemetry stream. Bridge mode requires a compatible JSON producer; demo is simulated.")
                    .font(.caption)
                TextField("JSON bridge WebSocket URL", text: $endpoint)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                HStack {
                    Button("Demo") { model.startDemo() }
                    Button("Connect bridge") {
                        if let url = URL(string: endpoint) { model.startBridge(url: url) }
                    }
                    Button("Stop") { model.stop() }.disabled(!model.isStreaming)
                }.buttonStyle(.bordered)
                Text(model.status).accessibilityIdentifier("telemetryStatus")
                ForEach(TelemetryType.allCases) { type in
                    VStack(alignment: .leading) {
                        Text(type.rawValue).font(.headline)
                        Text(model.isLive ? formatted(type.value(model.samples.last)) : "— stale / waiting")
                            .monospacedDigit()
                        Chart {
                            ForEach(model.samples) { sample in
                                if let value = type.value(sample) {
                                    LineMark(x: .value("Time", sample.timestamp), y: .value(type.rawValue, value))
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
        .navigationTitle("Telemetry")
        .onDisappear { model.stop() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { model.stop() } }
    }
    private func formatted(_ value: Double?) -> String { value.map { String(format: "%.1f", $0) } ?? "—" }
}

private extension TelemetryType {
    func value(_ sample: TelemetrySample?) -> Double? { sample.flatMap { value($0) } }
}
