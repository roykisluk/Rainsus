import Foundation

/// The 13 Open-Meteo models, in the page's order.
public let models = ["ecmwf_ifs", "ecmwf_ifs025", "ecmwf_aifs025_single", "icon_global", "icon_eu", "gfs_global",
  "ncep_aigfs025", "meteofrance_arpege_world", "meteofrance_arpege_europe", "ukmo_global_deterministic_10km", "gem_global",
  "jma_gsm", "cma_grapes_global"]

let jerusalem: Calendar = {
  var c = Calendar(identifier: .gregorian)
  c.timeZone = TimeZone(identifier: "Asia/Jerusalem")!
  return c
}()

/// The page's local(t), cut to minutes: "2026-12-14 18:00" in Asia/Jerusalem.
func localKey(_ t: Int) -> String {
  let c = jerusalem.dateComponents([.year, .month, .day, .hour, .minute], from: Date(timeIntervalSince1970: TimeInterval(t)))
  return String(format: "%04d-%02d-%02d %02d:%02d", c.year!, c.month!, c.day!, c.hour!, c.minute!)
}

/// "18:05", or "Mon 18:05" with the weekday: in Israel's time, as the forecast's own words are.
public func clock(_ date: Date, weekday: Bool = false) -> String {
  let f = DateFormatter()
  f.locale = Locale(identifier: "en_US_POSIX")
  f.timeZone = jerusalem.timeZone
  f.dateFormat = weekday ? "EEE HH:mm" : "HH:mm"
  return f.string(from: date)
}
/// The widget's time of a fetch at `now`: "18:05" the same day in Israel, else "Mon 18:05".
public func clock(_ date: Date, at now: Date) -> String { clock(date, weekday: !jerusalem.isDate(date, inSameDayAs: now)) }

/// The page's num() for an IMS value. A string JavaScript cannot read is NaN there, which every sum turns into 0 and
/// every comparison rejects, so it is 0 here.
func imsNum(_ v: Any?) -> Double? {
  let x: Double
  switch v {
  case let n as NSNumber: x = n.doubleValue
  case let s as String: if s.isEmpty { return nil }; x = Double(s.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
  default: return nil
  }
  return x <= -999 ? nil : x
}

/// JavaScript's truthiness, for the page's `ims?.data`.
func truthy(_ v: Any?) -> Bool {
  switch v {
  case nil, is NSNull: false
  case let n as NSNumber: n.doubleValue != 0
  case let s as String: !s.isEmpty
  default: true
  }
}

/// One answer of Open-Meteo, with IMS's beside it as the 14th source.
public struct Forecast: Sendable {
  /// unix seconds, a stamp an hour; time[0] is the running hour
  public let time: [Int]
  /// the page's keys: "yyyy-MM-dd HH:mm" in Asia/Jerusalem, a stamp each
  let keys: [String]
  /// [source][stamp]: the 13 models, then IMS (all nil if IMS did not answer)
  public let rain, temp, wind, gusts: [[Double?]]
  /// cloud cover, relative humidity (%) and UV index of the 13 models (Open-Meteo has the UV index from GFS only), none for IMS; empty rows when the answer has no such
  /// variable (an older cache, or a recording from before the app asked)
  public var cloud: [[Double?]] = [], humidity: [[Double?]] = [], uv: [[Double?]] = []
  /// the IMS answer had `data`
  public let hasIMS: Bool
  public let fetched: Date

  func cut(_ k: Int, fetched: Date) -> Forecast {
    let d = { (rows: [[Double?]]) in rows.map { Array($0.dropFirst(k)) } }
    return Forecast(time: Array(time.dropFirst(k)), keys: Array(keys.dropFirst(k)), rain: d(rain), temp: d(temp),
                    wind: d(wind), gusts: d(gusts), cloud: d(cloud), humidity: d(humidity), uv: d(uv), hasIMS: hasIMS, fetched: fetched)
  }
  /// The same, without its first k stamps.
  public func from(_ k: Int) -> Forecast { cut(k, fetched: fetched) }
  /// from(k), k = the last stamp at or before `date`.
  public func now(_ date: Date) -> Forecast {
    from(time.lastIndex { TimeInterval($0) <= date.timeIntervalSince1970 } ?? 0)
  }

  /// Data/sample-sky: a later recording that has cloud cover and humidity, for the large widget's gallery and tests.
  public static let skySample: Forecast = {
    let url = { (name: String) in Bundle.module.url(forResource: "Data/sample-sky/\(name)", withExtension: "json")! }
    let f = try! Forecast(openMeteo: Data(contentsOf: url("open-meteo")), ims: try? Data(contentsOf: url("ims")),
                          fetched: Date())
    return f.cut(0, fetched: Date(timeIntervalSince1970: TimeInterval(f.time[0])))
  }()

  /// Data/sample, fetched = its first stamp.
  public static let sample: Forecast = {
    let url = { (name: String) in Bundle.module.url(forResource: "Data/sample/\(name)", withExtension: "json")! }
    let f = try! Forecast(openMeteo: Data(contentsOf: url("open-meteo")), ims: try? Data(contentsOf: url("ims")),
                          fetched: Date())
    return f.cut(0, fetched: Date(timeIntervalSince1970: TimeInterval(f.time[0])))
  }()
}

extension Forecast {
  /// Reads the two answers as load() on the page does. An Open-Meteo answer without `hourly` throws; a missing or
  /// broken IMS answer gives IMS rows of nil.
  public init(openMeteo: Data, ims: Data?, fetched: Date) throws {
    guard let om = try JSONSerialization.jsonObject(with: openMeteo) as? [String: Any],
          let hourly = om["hourly"] as? [String: Any], let t = hourly["time"] as? [NSNumber]
    else { throw CocoaError(.coderReadCorrupt) }
    let time = t.map(\.intValue), keys = time.map(localKey)
    let data = (ims.flatMap { try? JSONSerialization.jsonObject(with: $0, options: .fragmentsAllowed) } as? [String: Any])?["data"]
    let days = data as? [String: Any]
    let imsRows = keys.map { k in
      ((days?[String(k.prefix(10))] as? [String: Any])?["hourly"] as? [String: Any])?[String(k.suffix(5))] as? [String: Any]
    }
    func models13(_ v: String) -> [[Double?]] {
      models.map { m in
        let a = hourly["\(v)_\(m)"] as? [Any]
        return time.indices.map { i in a.flatMap { i < $0.count ? ($0[i] as? NSNumber)?.doubleValue : nil } }
      }
    }
    func rows(_ v: String, _ f: String) -> [[Double?]] { models13(v) + [imsRows.map { imsNum($0?[f]) }] }
    self.init(time: time, keys: keys, rain: rows("precipitation", "rain"), temp: rows("temperature_2m", "precise_temperature"),
              wind: rows("wind_speed_10m", "wind_speed"), gusts: rows("wind_gusts_10m", "gust_speed"),
              cloud: models13("cloud_cover"), humidity: models13("relative_humidity_2m"), uv: models13("uv_index"), hasIMS: truthy(data), fetched: fetched)
  }
}

/// A forecast this old or older is not shown, by the widget or the app: "No fresh forecast" and the time of it.
let freshFor: TimeInterval = 86400

/// What the app shows at `date`: the forecast cut to that hour, or nil once it is 24 hours old (the widget's rule).
public func current(_ f: Forecast?, at date: Date) -> Summary? {
  guard let f, date.timeIntervalSince(f.fetched) < freshFor else { return nil }
  return Summary(f.now(date))
}

/// The widget's timeline: the forecast as it stands now, then one entry at each full hour until it is 24 hours old,
/// then nil ("no fresh forecast"). A missing forecast, or one 24 hours old or more, gives one nil entry.
public func entries(_ f: Forecast?, now: Date) -> [(date: Date, summary: Summary?)] {
  guard let f, now.timeIntervalSince(f.fetched) < freshFor else { return [(now, nil)] }
  let end = f.fetched.addingTimeInterval(freshFor)
  var out: [(date: Date, summary: Summary?)] = [(now, Summary(f.now(now)))]
  var t = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 3600).rounded(.down) * 3600 + 3600)
  while t < end { out.append((t, Summary(f.now(t)))); t += 3600 }
  return out + [(end, nil)]
}
