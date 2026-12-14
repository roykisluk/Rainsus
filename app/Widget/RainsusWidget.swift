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
  init(_ p: Place) { id = p.id; name = p.name }
}
struct PlaceQuery: EntityStringQuery {
  func entities(for ids: [String]) async throws -> [PlaceEntity] { ids.compactMap { Places.find($0) }.map(PlaceEntity.init) }
  func entities(matching s: String) async throws -> [PlaceEntity] { Places.all.filter { $0.name.contains(s) }.map(PlaceEntity.init) }
  func suggestedEntities() async throws -> [PlaceEntity] { Places.all.map(PlaceEntity.init) }
  func defaultResult() async -> PlaceEntity? { PlaceEntity(Places.home) }
}
struct PlaceIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Place"
  @Parameter(title: "Place") var place: PlaceEntity?
}

struct Entry: TimelineEntry { let date: Date; let place: String; let line: String }

struct Provider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(date: .now, place: Places.home.name, line: "…") }
  func snapshot(for intent: PlaceIntent, in context: Context) async -> Entry { placeholder(in: context) }
  func timeline(for intent: PlaceIntent, in context: Context) async -> Timeline<Entry> {
    let place = intent.place.flatMap { Places.find($0.id) } ?? Places.home
    let line = await probe(place)  // PROBE
    return Timeline(entries: [Entry(date: .now, place: place.name, line: line)], policy: .after(.now + 15 * 60))
  }
}

@main struct RainsusWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: "Rainsus", intent: PlaceIntent.self, provider: Provider()) { e in
      VStack(alignment: .leading, spacing: 4) {
        Text(e.place).font(.caption).foregroundStyle(.secondary)
        Text(e.line).font(.caption)  // PROBE
        Text(e.date, style: .time).font(.caption).foregroundStyle(.secondary)
      }
      .containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Rainsus")
    .description("Will it rain, and do the models agree?")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
  }
}
