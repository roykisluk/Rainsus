import Foundation

// The page's model logic and its words: summarize(), daily(), and what load(), render(), selectDay() and select()
// build on them. Sums run in the page's order, so the doubles are the page's doubles.

public struct Spell: Sendable { public let a, b: Int; public let total, chance: Double; public let word: String }

/// The page's summarize(); index 0 is unused, as on the page.
public struct Hourly: Sendable {
  public let mm, chance: [Double?]
  public let agree: [Bool]
  /// count[j] = [the larger side, the sources with a value]
  public let count: [[Int]]
  public let spells: [Spell]
}

/// A day of the page's daily(): intervals a...b.
public struct Day: Sendable {
  public let date: String
  public let a, b, n: Int
  public let mm, chance: Double?
  public let agree: Bool
  public let count: [Int]
}

/// The page's sum: a nil counts as 0.
func sum(_ a: [Double?]) -> Double { a.reduce(0) { $0 + ($1 ?? 0) } }
func mean(_ a: [Double?]) -> Double? { let b = a.compactMap { $0 }; return b.isEmpty ? nil : sum(b) / Double(b.count) }
func agrees(_ k: Int, _ n: Int) -> Bool { n > 0 && Double(max(k, n - k)) / Double(n) >= 0.8 }

/// rows = rain per source by stamp; stamp j holds the hour ending there, so interval j runs from stamp j - 1 to j.
public func summarize(_ rows: [[Double?]]) -> Hourly {
  var mm: [Double?] = [nil], chance: [Double?] = [nil], agree = [false], count: [[Int]] = [[]], runs: [(a: Int, b: Int)] = []
  for j in stride(from: 1, to: rows[0].count, by: 1) {
    let v = rows.compactMap { $0[j] }, n = v.count, k = v.filter { $0 >= 0.2 }.count
    mm.append(n > 0 ? sum(v) / Double(n) : 0)
    chance.append(n > 0 ? 100 * Double(k) / Double(n) : 0)
    count.append([max(k, n - k), n])
    agree.append(agrees(k, n))
    if chance[j]! >= 30 {
      if let s = runs.last, j - s.b <= 3 { runs[runs.count - 1].b = j } else { runs.append((j, j)) }
    }
  }
  let spells = runs.map { s in
    let part = rows.map { $0[s.a...s.b] }.filter { $0.contains { $0 != nil } }
    let total = sum(Array(mm[s.a...s.b]))
    let wet = part.filter { $0.contains { ($0 ?? 0) >= 0.2 } }.count
    let word = total < 1 ? "Drizzle" : total < 5 ? "Light rain" : total < 20 ? "Rainy" : total < 50 ? "Heavy rain" : "Very heavy rain"
    return Spell(a: s.a, b: s.b, total: total, chance: part.isEmpty ? 0 : 100 * Double(wet) / Double(part.count), word: word)
  }
  return Hourly(mm: mm, chance: chance, agree: agree, count: count, spells: spells)
}

/// Per calendar day: interval j counts on day dayOf[j] (the day it starts); a source counts only if it covers every
/// interval of the day.
public func daily(_ rows: [[Double?]], dayOf: [String]) -> [Day] {
  var spans: [(d: String, a: Int, b: Int)] = []
  for j in dayOf.indices.dropFirst() {
    if spans.last?.d == dayOf[j] { spans[spans.count - 1].b = j } else { spans.append((dayOf[j], j, j)) }
  }
  return spans.map { x in
    let tot = rows.map { $0[x.a...x.b] }.filter { $0.allSatisfy { $0 != nil } }.map { sum(Array($0)) }
    let n = tot.count, k = tot.filter { $0 >= 1 }.count
    return Day(date: x.d, a: x.a, b: x.b, n: n, mm: n > 0 ? sum(tot) / Double(n) : nil,
               chance: n > 0 ? 100 * Double(k) / Double(n) : nil, agree: agrees(k, n), count: [max(k, n - k), n])
  }
}

/// JavaScript's toFixed: the exact value, exact halves away from zero (printf sends them to the even digit).
public func fixed(_ x: Double?, _ digits: Int = 0) -> String {
  guard let x else { return "–" }
  let t = abs(x) * Double(1 << (digits + 1))             // an exact half is an odd multiple of 1 / 2^(digits+1)
  guard t == t.rounded(), t.truncatingRemainder(dividingBy: 2) == 1 else { return String(format: "%.\(digits)f", x) }
  let p = pow(10, Double(digits))
  return String(format: "%.\(digits)f", (x < 0 ? -1 : 1) * (abs(x) * p + 0.5).rounded(.down) / p)
}

/// The page's: one decimal under 10, none from 10 on; "–" for nil.
public func mmText(_ x: Double?) -> String { fixed(x, (x ?? 0) < 10 ? 1 : 0) }

/// The short English weekday of a "yyyy-MM-dd", whatever the phone's language.
func weekday(_ d: some StringProtocol) -> String {
  let p = d.prefix(10).split(separator: "-").map { Int($0)! }
  let date = jerusalem.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))!
  return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][jerusalem.component(.weekday, from: date) - 1]
}
/// mid-sentence
func lc(_ s: String) -> String { s == "Today" ? "today" : s == "Tomorrow" ? "tomorrow" : s }

/// What the page shows for a forecast.
public struct Summary: Sendable {
  /// the last hourly interval: 120, or fewer on a shorter forecast
  public let last: Int
  public let hourly: Hourly
  /// the first 7
  public let days: [Day]
  /// the mean of the sources, at stamps 0...last
  public let temp, wind, gusts: [Double?]
  /// per day of `days`: the highest and lowest mean of the sources at the stamps of its date (nil: none)
  public let high, low: [Double?]
  /// per day of `days`: the mean cloud cover (%) of the models at the stamps of its date (nil: no model has any)
  public let cloudDay: [Double?]
  /// the mean of the models now (stamp 0): relative humidity (%), nil when none has it
  public let humidityNow: Double?
  /// per day of `days`: the highest UV index (mean of the models that have it) at the stamps of its date (nil: none)
  public let uvDay: [Double?]
  /// "", or the page's line when IMS did not answer
  public let status: String
  /// the keys of stamps 0...last
  public let keys: [String]
  /// the distinct dates of all stamps, in order
  let dates: [String]

  public init(_ f: Forecast) {
    let last = min(120, f.time.count - 1)
    self.last = last
    keys = Array(f.keys.prefix(last + 1))
    var seen = Set<String>()
    dates = f.keys.map { String($0.prefix(10)) }.filter { seen.insert($0).inserted }
    hourly = summarize(f.rain.map { Array($0.prefix(last + 1)) })
    let avg = { (rows: [[Double?]]) in (0...last).map { i in mean(rows.map { $0[i] }) } }
    temp = avg(f.temp); wind = avg(f.wind); gusts = avg(f.gusts)
    var d = Array(daily(f.rain, dayOf: f.keys.indices.map { $0 == 0 ? "" : String(f.keys[$0 - 1].prefix(10)) }).prefix(7))
    // the app's own rule, for a forecast with hours dropped: a last day the forecast does not reach the end of is left
    // out (a final stamp at 00:00 belongs to no interval of its date, so that day is whole). Only when hours were
    // dropped: a whole forecast across the autumn clock change ends at 23:00 of its 7th day, and the page keeps that day.
    if TimeInterval(f.time[0]) > f.fetched.timeIntervalSince1970, let l = d.last, let k = f.keys.last, l.date == k.prefix(10) {
      d.removeLast()
    }
    days = d
    // temperature is a point: a stamp counts on its own date, over all stamps (the hourly side stops at 120)
    let t = f.temp[0].indices.map { i in mean(f.temp.map { $0[i] }) }
    let byDay = d.map { x in f.keys.indices.filter { f.keys[$0].hasPrefix(x.date) }.compactMap { t[$0] } }
    high = byDay.map { $0.max() }; low = byDay.map { $0.min() }
    let c = f.cloud.isEmpty ? [] : f.cloud[0].indices.map { i in mean(f.cloud.map { $0[i] }) }
    cloudDay = d.map { x in mean(f.keys.indices.filter { f.keys[$0].hasPrefix(x.date) && $0 < c.count }.map { c[$0] }) }
    let u = f.uv.isEmpty ? [] : f.uv[0].indices.map { i in mean(f.uv.map { $0[i] }) }
    uvDay = d.map { x in f.keys.indices.filter { f.keys[$0].hasPrefix(x.date) && $0 < u.count }.compactMap { u[$0] }.max() }
    humidityNow = f.humidity.isEmpty ? nil : mean(f.humidity.map { $0[0] })
    status = f.hasIMS ? "" : "IMS forecast not available right now; using the 13 models only."
  }

  public func dayName(_ d: some StringProtocol) -> String {
    let i = dates.firstIndex(of: String(d.prefix(10)))
    return i == 0 ? "Today" : i == 1 ? "Tomorrow" : weekday(d)
  }
  /// "tonight 20:00", "tomorrow 06:00", "Wed 15:00"
  public func when(_ i: Int) -> String {
    let k = keys[i]
    return "\(k.prefix(10) == dates[0] && Int(k.dropFirst(11).prefix(2))! >= 18 ? "tonight" : lc(dayName(k))) \(k.suffix(5))"
  }

  /// One or two lines, as render() builds them.
  public var headline: [String] {
    var lines: [String] = []
    let c = hourly.chance.map { $0 ?? 0 }
    if let s = hourly.spells.first {
      if s.a == 1 {
        let until = s.b == last ? "." : ", until \(when(s.b))."
        let j = (1...s.b).first { c[$0] >= 50 }      // the first hour most sources show rain
        lines.append(c[1] >= 50 ? "Raining now" + until
                     : j.map { "Rain possible now, likely from \(when($0 - 1))." } ?? "Rain possible now" + until)
      } else {
        lines.append("\(s.chance >= 50 ? "Rain" : "Possible rain") from \(when(s.a - 1)).")
      }
    } else {
      lines.append("No rain in the next 5 days.")
    }
    if let first = days.first {
      let wet = days.reduce(first) { ($1.mm ?? 0) > ($0.mm ?? 0) ? $1 : $0 }
      if let mm = wet.mm, mm >= 1 { lines.append("Heaviest \(lc(dayName(wet.date))), \(mmText(mm)) mm.") }
    }
    return lines
  }

  /// "Wed 15:00 to Thu 20:00"
  public func spellTitle(_ s: Spell) -> String {
    let start = when(s.a - 1)
    let end = keys[s.a - 1].prefix(10) == keys[s.b].prefix(10) ? String(keys[s.b].suffix(5)) : when(s.b)
    return start.prefix(1).uppercased() + String(start.dropFirst()) + " to " + end
  }
  /// "Heavy rain, 23 mm, 100% chance"
  public func spellDetail(_ s: Spell) -> String { "\(s.word), \(mmText(s.total)) mm, \(fixed(s.chance))% chance" }

  /// never "Tomorrow" in the 7 narrow columns
  func dayLabel(_ i: Int) -> String { i == 0 ? "Today" : weekday(days[i].date) }
  /// "Wed", "8.1 mm", "79%", 0.5: bar is the column's height, 1 = full (88 px on the page), nil = none drawn
  public func dayColumn(_ i: Int) -> (label: String, mm: String, chance: String, bar: Double?) {
    let x = days[i], top = max(5, days.map { $0.mm ?? 0 }.max() ?? 0)
    return (dayLabel(i), x.n > 0 ? mmText(x.mm) + " mm" : "–", x.n > 0 ? fixed(x.chance) + "%" : "–",
            x.mm.flatMap { $0 >= 0.05 ? $0 / top : nil })
  }
  /// The large widget's column head: "M" for Mon, Today's included.
  public func dayInitial(_ i: Int) -> String { String(weekday(days[i].date).prefix(1)) }
  /// The large widget's day symbol (SF Symbols), from the day's rain and cloud: nil when no source covers the day.
  /// Rain as before (heavy from 20 mm, rain from 50% chance, drizzle from 30%), shown with the sun behind it when the
  /// day's mean cloud cover is under 60%; a dry day is sun under 20%, sun and cloud under 60%, else cloud. Without
  /// cloud data a dry day is the neutral dry-drop symbol, which claims no weather.
  public func daySymbol(_ i: Int) -> String? {
    let x = days[i]
    guard x.n > 0, let mm = x.mm, let c = x.chance else { return nil }
    let cloud = cloudDay[i], broken = cloud.map { $0 < 60 } ?? false
    if c >= 50 { return mm >= 20 ? "cloud.heavyrain" : broken ? "cloud.sun.rain" : "cloud.rain" }
    if c >= 30 { return broken ? "cloud.sun.rain" : "cloud.drizzle" }
    guard let cloud else { return "drop.degreesign.slash" }
    return cloud < 20 ? "sun.max" : cloud < 60 ? "cloud.sun" : "cloud"
  }
  /// "Humidity 54% · Wind 12 km/h", the models' mean now; a part without data is left out, nil when both are.
  public var conditions: String? {
    let parts = [humidityNow.map { "Humidity \(fixed($0))%" }, wind[0].map { "Wind \(fixed($0)) km/h" }].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " \u{00B7} ")
  }
  /// The next `n` hours, one each (fewer if the forecast ends sooner): the hour's start ("18:00"), rain in mm, chance of
  /// rain in %, and whether the sources agree. Interval j runs from stamp j - 1.
  public func rainHours(_ n: Int = 24) -> [(hour: String, mm: Double, chance: Double, agree: Bool)] {
    (1...max(1, min(n, last))).compactMap { j in
      j <= last ? (String(keys[j - 1].suffix(5)), hourly.mm[j] ?? 0, hourly.chance[j] ?? 0, hourly.agree[j]) : nil
    }
  }
  /// "Wed: 8.1 mm, 79% chance, 11 of 14 sources agree"
  public func dayReadout(_ i: Int) -> String {
    let x = days[i]
    return "\(dayLabel(i)): " + (x.n > 0 ? "\(mmText(x.mm)) mm, \(fixed(x.chance))% chance, \(x.count[0]) of \(x.n) sources agree"
                                         : "no source covers this day")
  }
  /// The four lines of interval j: rain, temperature, wind, gusts.
  public func hourReadout(_ j: Int) -> [String] {
    let at = weekday(keys[j - 1]) + " " + keys[j - 1].suffix(5), h = hourly
    return ["\(at): \(mmText(h.mm[j])) mm, \(fixed(h.chance[j]))% chance, \(h.count[j][0]) of \(h.count[j][1]) sources agree",
            "\(at): \(fixed(temp[j - 1], 1)) °C", "\(at): \(fixed(wind[j - 1])) km/h", "\(at): \(fixed(gusts[j - 1])) km/h"]
  }
}
