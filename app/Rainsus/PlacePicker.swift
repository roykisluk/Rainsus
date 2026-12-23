import SwiftUI
import CoreLocation
import RainsusCore

/// The place list: search, "Nearest to me" above it, the current place ticked.
struct PlacePicker: View {
  let model: Model
  @State private var search = ""
  @State private var locator: Locator?
  @State private var problem: String?
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      List {
        Section {
          Button("Nearest to me") {
            problem = nil
            locator = Locator { result in
              locator = nil
              switch result {
              case .success(let l):
                pick(Places.nearest(lat: l.coordinate.latitude, lon: l.coordinate.longitude))
              case .failure(let e):
                Diagnostics.note("location failed", error: e)
                problem = (e as? CLError)?.code == .denied ? "Location: not allowed." : "Location: not found."
              }
            }
          }
          if let problem { Text(problem).font(.footnote).foregroundStyle(.secondary) }
        }
        Section {
          ForEach(search.isEmpty ? Places.all : Places.all.filter { $0.matches(search) }) { p in
            Button { pick(p) } label: {
              HStack {
                Text(p.title).foregroundStyle(.primary)
                Spacer()
                if p == model.place { Image(systemName: "checkmark").foregroundStyle(.tint) }
              }
            }
          }
        }
      }
      .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always))
      .navigationTitle("IMS forecast point")
      .navigationBarTitleDisplayMode(.inline)
    }
  }

  func pick(_ p: Place) {
    if p != model.place { model.place = p }
    dismiss()
  }
}

/// One position, asked for only when "Nearest to me" is tapped: when-in-use permission, then one requestLocation().
final class Locator: NSObject, CLLocationManagerDelegate {
  let manager = CLLocationManager()
  var done: ((Result<CLLocation, Error>) -> Void)?

  init(_ done: @escaping (Result<CLLocation, Error>) -> Void) {
    self.done = done
    super.init()
    manager.delegate = self
    manager.requestWhenInUseAuthorization()
  }
  func finish(_ r: Result<CLLocation, Error>) { let d = done; done = nil; d?(r) }

  // Called once the delegate is set, and again after the person answers.
  func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
    switch m.authorizationStatus {
    case .notDetermined: break
    case .authorizedWhenInUse, .authorizedAlways: m.requestLocation()
    default: finish(.failure(CLError(.denied)))
    }
  }
  func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) { if let l = l.last { finish(.success(l)) } }
  func locationManager(_ m: CLLocationManager, didFailWithError e: Error) { finish(.failure(e)) }
}
