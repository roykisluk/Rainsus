import XCTest
@testable import RainsusCore

final class ForecastTests: XCTestCase {
  static let sampleDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../../Sources/RainsusCore/Data/sample").standardized
  static let om = try! Data(contentsOf: sampleDir.appendingPathComponent("open-meteo.json"))

  /// Expected strings made with Node's toFixed.
  func testFixedTable() {
    let table: [(Double, Int, String)] = [(0.5, 0, "1"), (1.5, 0, "2"), (2.5, 0, "3"), (-2.5, 0, "-3"), (12.5, 0, "13"),
      (10.5, 0, "11"), (0.25, 1, "0.3"), (0.75, 1, "0.8"), (1.25, 1, "1.3"), (0.35, 1, "0.3"), ((0.3 + 0.4) / 2, 1, "0.3"),
      (-0.04, 1, "-0.0")]
    for (x, d, s) in table { XCTAssertEqual(fixed(x, d), s, "\(x) to \(d)") }
    XCTAssertEqual(fixed(nil), "\u{2013}")
    XCTAssertEqual(mmText(nil), "\u{2013}")
    XCTAssertEqual([mmText(9.94), mmText(10.5), mmText(0)], ["9.9", "11", "0.0"])
  }

  func testBrokenIMS() throws {
    // the page: hasIMS is the truthiness of ims.data, so a data of the wrong shape counts, with no values
    for (ims, has) in [("oops", false), ("{}", false), (#"{"data":{"2026-12-14":5}}"#, true), (#"{"data":0}"#, false)] {
      let f = try Forecast(openMeteo: Self.om, ims: Data(ims.utf8), fetched: Date())
      XCTAssertEqual(f.hasIMS, has, ims)
      for r in [f.rain, f.temp, f.wind, f.gusts] {
        XCTAssertEqual(r.count, 14); XCTAssert(r[13].allSatisfy { $0 == nil }, ims); XCTAssert(r[0].contains { $0 != nil })
      }
    }
    XCTAssertFalse(try Forecast(openMeteo: Self.om, ims: nil, fetched: Date()).hasIMS)
    XCTAssertTrue(Forecast.sample.hasIMS)
  }

  func testIMSValues() throws {
    // the page's num(): nil for null, "" and anything at or below -999; a number is taken as it is
    let k = Forecast.sample.keys[1], d = k.prefix(10), h = k.suffix(5)
    let ims = #"{"data":{"\#(d)":{"hourly":{"\#(h)":{"rain":"-999","precise_temperature":12.5,"wind_speed":"","gust_speed":null}}}}}"#
    let f = try Forecast(openMeteo: Self.om, ims: Data(ims.utf8), fetched: Date())
    XCTAssertNil(f.rain[13][1]); XCTAssertEqual(f.temp[13][1], 12.5); XCTAssertNil(f.wind[13][1]); XCTAssertNil(f.gusts[13][1])
  }

  func testOpenMeteoError() {
    XCTAssertThrowsError(try Forecast(openMeteo: Data(#"{"error":true,"reason":"x"}"#.utf8), ims: nil, fetched: Date()))
    XCTAssertThrowsError(try Forecast(openMeteo: Data("oops".utf8), ims: nil, fetched: Date()))
  }

  func testFromDropsStamps() {
    let f = Forecast.sample, g = f.from(3)
    XCTAssertEqual(f.time.count, 169)
    XCTAssertEqual(g.time, Array(f.time.dropFirst(3)))
    XCTAssertEqual(g.keys, Array(f.keys.dropFirst(3)))
    for (a, b) in zip([f.rain, f.temp, f.wind, f.gusts], [g.rain, g.temp, g.wind, g.gusts]) {
      XCTAssertEqual(b.count, 14); XCTAssertEqual(b.map { $0.count }, Array(repeating: 166, count: 14))
      XCTAssertEqual(b[0], Array(a[0].dropFirst(3))); XCTAssertEqual(b[13], Array(a[13].dropFirst(3)))
    }
    XCTAssertEqual(g.fetched, f.fetched); XCTAssertEqual(g.hasIMS, f.hasIMS)
  }

  func testNow() {
    let f = Forecast.sample
    XCTAssertEqual(f.now(Date(timeIntervalSince1970: TimeInterval(f.time[2] + 1800))).time, f.from(2).time)
    XCTAssertEqual(f.now(Date(timeIntervalSince1970: TimeInterval(f.time[2]))).time, f.from(2).time)
    XCTAssertEqual(f.fetched, Date(timeIntervalSince1970: TimeInterval(f.time[0])))
  }

  func testPastMidnight() {
    let f = Forecast.sample, k = f.keys.firstIndex { $0.hasSuffix(" 00:00") }!
    XCTAssertEqual(Summary(f.from(k)).days.count, 6)
    XCTAssertEqual(Summary(f.from(k - 1)).days.count, 7)
    XCTAssertEqual(Summary(f).days.count, 7)
  }

  /// At the autumn clock change, a forecast fetched in the midnight hour ends at 23:00 of its 7th day: the page keeps
  /// that day, and so does the app until hours are cut.
  func testAutumnClockChange() {
    let t0 = Int(jerusalem.date(from: DateComponents(year: 2027, month: 10, day: 25))!.timeIntervalSince1970)
    let time = (0...168).map { t0 + 3600 * $0 }, rows = Array(repeating: [Double?](repeating: 0, count: 169), count: 14)
    let f = Forecast(time: time, keys: time.map(localKey), rain: rows, temp: rows, wind: rows, gusts: rows, hasIMS: true,
                     fetched: Date(timeIntervalSince1970: TimeInterval(t0 + 600)))
    XCTAssertEqual(f.keys.last, "2027-10-31 23:00")
    XCTAssertEqual(Summary(f).days.count, 7)
    XCTAssertEqual(Summary(f.from(1)).days.count, 6)
  }

  /// The app's screen: the forecast cut to the hour until it is 24 hours old, as on the widget, then nothing.
  func testCurrent() {
    let f = Forecast.sample
    XCTAssertEqual(current(f, at: f.fetched.addingTimeInterval(5000))?.headline, Summary(f.from(1)).headline)
    XCTAssertEqual(current(f, at: f.fetched.addingTimeInterval(86399))?.last, 120)
    XCTAssertNil(current(f, at: f.fetched.addingTimeInterval(86400)))
    XCTAssertNil(current(f, at: f.fetched.addingTimeInterval(100 * 3600)))  // the review's case: 68 hours, "No rain"
    XCTAssertNil(current(nil, at: f.fetched))
  }

  /// The widget's time of the fetch carries its weekday when it is not today, in Israel's calendar.
  func testClockAt() {
    let t = Forecast.sample.fetched, late = t.addingTimeInterval(5.5 * 3600)  // Mon 18:00 and Mon 23:30 in Israel
    XCTAssertEqual(Forecast.sample.keys[0], "2026-12-14 18:00")
    XCTAssertEqual(clock(t, at: late), "18:00")
    XCTAssertEqual(clock(t, at: t.addingTimeInterval(23.5 * 3600)), "Mon 18:00")
    XCTAssertEqual(clock(late, at: late.addingTimeInterval(40 * 60)), "Mon 23:30")  // 00:10 in Israel, the same day in UTC
  }

  func testEntries() {
    let f = Forecast.sample, now = f.fetched.addingTimeInterval(1234), end = f.fetched.addingTimeInterval(86400)
    let e = entries(f, now: now)
    XCTAssertEqual(e.count, 25)
    XCTAssertEqual(e[0].date, now); XCTAssertNotNil(e[0].summary)
    for (i, x) in e.dropFirst().dropLast().enumerated() {
      XCTAssertEqual(x.date.timeIntervalSince1970.truncatingRemainder(dividingBy: 3600), 0)
      XCTAssertEqual(x.date, f.fetched.addingTimeInterval(TimeInterval(3600 * (i + 1))))
      XCTAssertEqual(x.summary?.headline, Summary(f.from(i + 1)).headline)
    }
    XCTAssertEqual(e.last!.date, end); XCTAssertNil(e.last!.summary)
    let old = entries(f, now: f.fetched.addingTimeInterval(25 * 3600))
    XCTAssertEqual(old.count, 1); XCTAssertEqual(old[0].date, f.fetched.addingTimeInterval(25 * 3600)); XCTAssertNil(old[0].summary)
    XCTAssertEqual(entries(f, now: end).count, 1)
    let none = entries(nil, now: now)
    XCTAssertEqual(none.count, 1); XCTAssertEqual(none[0].date, now); XCTAssertNil(none[0].summary)
  }
}
