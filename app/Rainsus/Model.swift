import Foundation
import Observation
import WidgetKit
import RainsusCore

/// The app's state: the place, its forecast, and what is selected on the screen.
@MainActor @Observable final class Model {
  #if DEBUG
  /// -demo: the bundled sample, the clock at its first stamp, no network, no widget reload, the home place.
  let demo = CommandLine.arguments.contains("-demo")
  #else
  let demo = false
  #endif

  var place: Place {
    didSet {
      if !demo { UserDefaults.standard.set(place.id, forKey: "place") }
      forecast = nil
    }
  }
  var forecast: Forecast? { didSet { recut() } }
  /// Cuts the forecast to the running hour: on load, on the hour, and on coming to the front, without a fetch.
  func recut() {
    summary = current(forecast, at: now).flatMap { $0.last >= 1 ? $0 : nil }
    if let s = summary { day = max(0, min(day, s.days.count - 1)); hour = min(max(hour, 1), s.last) }
  }
  private(set) var summary: Summary?
  /// the selected day, an index of summary.days
  var day = 0
  /// the selected hourly interval, 1...summary.last
  var hour = 1
  /// an interval the plots should scroll to (a tap on a spell or a day); the plots clear it
  var jump: Int?
  /// why the last load got no fresh forecast (none at all, or one more than 16 minutes old): Source.failure's words
  private(set) var problem: String?
  private var loading: String?

  init() {
    place = (demo ? nil : UserDefaults.standard.string(forKey: "place").flatMap(Places.find)) ?? Places.home
  }

  var now: Date { demo ? Date(timeIntervalSince1970: TimeInterval(Forecast.sample.time[0])) : Date() }

  /// Runs when the screen appears, when the app comes to the front, on pull-to-refresh and after the place changes.
  /// Calls that meet one already running for the same place return at once.
  func load() async {
    if demo { forecast = .sample; return }
    let p = place, start = now
    guard loading != p.id else { return }
    loading = p.id
    defer { if loading == p.id { loading = nil } }
    let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    let source = Source(directory: caches)
    let f = await source.load(p, now: start)
    guard place == p else { return }
    forecast = f
    problem = f.map { now.timeIntervalSince($0.fetched) > 16 * 60 } == false ? nil
      : source.failure(p) ?? "Open-Meteo error: no data."
    if let f, f.fetched == start { WidgetCenter.shared.reloadAllTimelines() }
  }
}
