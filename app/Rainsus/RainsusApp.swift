import SwiftUI
import RainsusCore

@main struct RainsusApp: App {
  var body: some Scene {
    WindowGroup {
      #if DEBUG
      if CommandLine.arguments.contains("-widgets") { WidgetGallery() } else { ProbeScreen() }
      #else
      ProbeScreen()
      #endif
    }
  }
}

/// The app's one screen for now: what the widget shows, and a button to ask again.
struct ProbeScreen: View {  // PROBE
  @State private var line = "…"
  @State private var time = Date.now
  var body: some View {
    VStack(spacing: 12) {
      Text(Places.home.name).font(.headline)
      Text(line)
      Text(time, style: .time).foregroundStyle(.secondary)
      Button("Again") { Task { await ask() } }
    }
    .padding()
    .task { await ask() }
  }
  func ask() async { line = "…"; line = await probe(Places.home); time = .now }  // PROBE
}
