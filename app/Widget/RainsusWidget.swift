import WidgetKit
import SwiftUI
import AppIntents
import RainsusCore

// The kind ("Rainsus") and the intent's name (PlaceIntent) never change: a widget on the phone is tied to them.

struct PlaceEntity: AppEntity {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Place"
  static let defaultQuery = PlaceQuery()
  let id: String
  let name: String
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
  init(_ p: Place) { id = p.id; name = p.title }
}
struct PlaceQuery: EntityStringQuery {
  func entities(for ids: [String]) async throws -> [PlaceEntity] { ids.compactMap { Places.find($0) }.map(PlaceEntity.init) }
  func entities(matching s: String) async throws -> [PlaceEntity] { Places.all.filter { $0.matches(s) }.map(PlaceEntity.init) }
  func suggestedEntities() async throws -> [PlaceEntity] { Places.all.map(PlaceEntity.init) }
  func defaultResult() async -> PlaceEntity? { PlaceEntity(Places.home) }
}
struct PlaceIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Place"
  @Parameter(title: "Place") var place: PlaceEntity?
}

struct Entry: TimelineEntry { let date: Date; let place: Place; let summary: Summary?; let fetched: Date? }

struct Provider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> Entry {
    Entry(date: .now, place: Places.home, summary: Summary(.sample), fetched: Forecast.sample.fetched)
  }
  func snapshot(for intent: PlaceIntent, in context: Context) async -> Entry {
    context.isPreview ? placeholder(in: context) : await timeline(for: intent, in: context).entries[0]
  }
  func timeline(for intent: PlaceIntent, in context: Context) async -> Timeline<Entry> {
    let place = intent.place.flatMap { Places.find($0.id) } ?? Places.home
    let now = Date.now
    let f = await Source(directory: .cachesDirectory).load(place, now: now)
    let fresh = f.map { now.timeIntervalSince($0.fetched) < 16 * 60 } ?? false
    return Timeline(entries: entries(f, now: now).map { Entry(date: $0.date, place: place, summary: $0.summary, fetched: f?.fetched) },
                    policy: .after(now + (fresh ? 60 : 15) * 60))
  }
}

struct EntryView: View {
  @Environment(\.widgetFamily) var family
  let e: Entry
  var body: some View {
    switch family {
    case .systemMedium: MediumWidget(place: e.place, summary: e.summary, fetched: e.fetched, now: e.date)
    case .systemLarge: LargeWidget(place: e.place, summary: e.summary, fetched: e.fetched, now: e.date)
    case .accessoryRectangular: LockWidget(summary: e.summary, fetched: e.fetched)
    default: SmallWidget(place: e.place, summary: e.summary, fetched: e.fetched, now: e.date)
    }
  }
}

struct RainsusWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "Rainsus", intent: PlaceIntent.self, provider: Provider()) { e in
      EntryView(e: e)
        .widgetURL(URL(string: "rainsus://place/\(e.place.id)"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Rainsus")
    .description("Will it rain, and do the models agree?")
    .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
  }
}

struct RainEntryView: View {
  @Environment(\.widgetFamily) var family
  let e: Entry
  var body: some View {
    if family == .systemMedium { RainMediumWidget(place: e.place, summary: e.summary, fetched: e.fetched, now: e.date) }
    else { RainLargeWidget(place: e.place, summary: e.summary, fetched: e.fetched, now: e.date) }
  }
}

/// The next 24 hours of rain, hour by hour: mm and chance. Its own widget, so it can sit beside the week's.
struct RainsusRainWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "RainsusRain", intent: PlaceIntent.self, provider: Provider()) { e in
      RainEntryView(e: e)
        .widgetURL(URL(string: "rainsus://place/\(e.place.id)"))
        .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Rain, next 24 hours")
    .description("Rain per hour and the chance of rain.")
    .supportedFamilies([.systemMedium, .systemLarge])
  }
}

@main struct RainsusBundle: WidgetBundle {
  init() { Diagnostics.start() }
  var body: some Widget { RainsusWidget(); RainsusRainWidget() }
}
