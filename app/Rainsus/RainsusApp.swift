import SwiftUI
import RainsusCore

@main struct RainsusApp: App {
  @State private var model = Model()
  init() { Diagnostics.start() }
  var body: some Scene {
    WindowGroup {
      #if DEBUG
      if CommandLine.arguments.contains("-widgets") { WidgetGallery() }
      else if CommandLine.arguments.contains("-widgets-sky") { SkyGallery() }
      else if CommandLine.arguments.contains("-widgets-rain") { RainGallery() } else { screen }
      #else
      screen
      #endif
    }
  }
  var screen: some View {
    ForecastScreen(model: model)
      .onOpenURL { url in  // rainsus://place/<id>, from the widget
        guard url.host == "place", let p = Places.find(url.lastPathComponent) else { return Diagnostics.note("link to an unknown place") }
        if p != model.place { model.place = p }
      }
  }
}
