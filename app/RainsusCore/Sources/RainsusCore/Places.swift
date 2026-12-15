import Foundation

/// One of IMS's forecast points.
public struct Place: Codable, Hashable, Identifiable, Sendable {
  public let id, name: String
  /// IMS's English name, when it has one
  public let en: String?
  public let lat, lon: Double
  /// What the app and widget show: the English name if there is one, else the Hebrew.
  public var title: String { en ?? name }
  /// A search matches either name.
  public func matches(_ s: String) -> Bool { name.contains(s) || (en?.localizedCaseInsensitiveContains(s) ?? false) }
}

public enum Places {
  /// Data/places.json, in the Hebrew alphabet's order, as the page lists them.
  public static let all: [Place] = {
    let url = Bundle.module.url(forResource: "Data/places", withExtension: "json")!
    let he = Locale(identifier: "he")
    return try! JSONDecoder().decode([Place].self, from: Data(contentsOf: url))
      .sorted { $0.name.compare($1.name, locale: he) == .orderedAscending }
  }()
  /// id "2", the Tel Aviv coast: the page's default.
  public static let home = find("2")!
  public static func find(_ id: String) -> Place? { all.first { $0.id == id } }
  /// The page's rule in init(): the least squared distance, longitude scaled by cos(latitude).
  public static func nearest(lat: Double, lon: Double) -> Place {
    let k = cos(lat * .pi / 180)
    func d(_ p: Place) -> Double { pow(p.lat - lat, 2) + pow((p.lon - lon) * k, 2) }
    return all.min { d($0) < d($1) }!
  }
}
