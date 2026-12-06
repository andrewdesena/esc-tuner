import SwiftUI

/// Root integration seam; preserves the concurrently developed parameter/firmware screen.
@MainActor
struct MainTabView: View {
    var body: some View {
        TabView {
            ContentView().tabItem { Label("ESC", systemImage: "slider.horizontal.3") }
            NavigationStack { TelemetryDashboardView() }
                .tabItem { Label("Telemetry", systemImage: "chart.xyaxis.line") }
        }
    }
}
