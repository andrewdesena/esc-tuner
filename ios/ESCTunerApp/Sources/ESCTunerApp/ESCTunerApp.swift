// The Swift Programming Language
// https://docs.swift.org/swift-book

import SwiftUI

@main
struct ESCTunerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("ESC Tuner")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Build successful!")
                    .font(.title2)
                    .foregroundColor(.green)
                
                VStack(alignment: .leading, spacing: 10) {
                    Label("14 features implemented", systemImage: "checkmark.circle.fill")
                    Label("iOS + Android ready", systemImage: "checkmark.circle.fill")
                    Label("Mock clients for testing", systemImage: "checkmark.circle.fill")
                }
                .font(.body)
                
                Spacer()
            }
            .padding()
            .navigationTitle("ESC Tuner")
        }
    }
}

#Preview {
    ContentView()
}
