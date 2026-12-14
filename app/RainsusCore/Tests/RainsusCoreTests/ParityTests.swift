import XCTest
@testable import RainsusCore

/// The port gives the page's own answers: each folder's expected.json is what the page's script computed and drew in
/// Node (tools/page-answers.mjs). Numbers to 1e-9, words exactly.
final class ParityTests: XCTestCase {
  static let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
  static let names = ["deluge", "dry", "halves", "holes", "likely-later", "no-ims", "now", "possible", "possible-now",
                      "sample", "spells"]

  func testEveryFolderHasATest() throws {
    let found = try FileManager.default.contentsOfDirectory(atPath: Self.fixtures.path).filter { !$0.hasPrefix(".") }
    XCTAssertEqual(found.sorted(), Self.names)
  }
  func testDeluge() throws { try check("deluge") }
  func testDry() throws { try check("dry") }
  func testHalves() throws { try check("halves") }
  func testHoles() throws { try check("holes") }
  func testLikelyLater() throws { try check("likely-later") }
  func testNoIMS() throws { try check("no-ims") }
  func testNow() throws { try check("now") }
  func testPossible() throws { try check("possible") }
  func testPossibleNow() throws { try check("possible-now") }
  func testSample() throws { try check("sample") }
  func testSpells() throws { try check("spells") }

  struct Expected: Decodable {
    struct SpellE: Decodable { let a, b: Int; let total, chance: Double; let word: String }
    struct DayE: Decodable { let d: String; let a, b, n: Int; let mm, chance: Double?; let cnt: [Int]; let agree: Bool }
    struct Bar: Decodable { let split: Bool; let height: Double }
    struct Text: Decodable {
      let headline, status: String; let spells, days, dayReadouts: [String]; let bars: [Bar?]; let hourReadouts: [[String]]
    }
    let dates: [String]; let last: Int; let mm, chance: [Double?]; let agree: [Bool?]; let cnt: [[Int]?]
    let spells: [SpellE]; let days: [DayE]; let temp, wind, gusts: [Double?]; let text: Text
  }

  func near(_ a: Double?, _ b: Double?, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
    switch (a, b) {
    case (nil, nil): break
    case let (x?, y?): XCTAssertEqual(x, y, accuracy: 1e-9, what, file: file, line: line)
    default: XCTFail("\(what): \(String(describing: a)) vs \(String(describing: b))", file: file, line: line)
    }
  }
  func near(_ a: [Double?], _ b: [Double?], _ what: String) {
    XCTAssertEqual(a.count, b.count, what)
    for (i, (x, y)) in zip(a, b).enumerated() { near(x, y, "\(what)[\(i)]") }
  }

  func check(_ name: String) throws {
    let dir = Self.fixtures.appendingPathComponent(name)
    let e = try JSONDecoder().decode(Expected.self, from: Data(contentsOf: dir.appendingPathComponent("expected.json")))
    let f = name == "sample" ? Forecast.sample
      : try Forecast(openMeteo: Data(contentsOf: dir.appendingPathComponent("open-meteo.json")),
                     ims: try? Data(contentsOf: dir.appendingPathComponent("ims.json")), fetched: Date())
    let s = Summary(f), h = s.hourly

    XCTAssertEqual(s.dates, e.dates)
    XCTAssertEqual(s.last, e.last)
    near(h.mm, e.mm, "mm")
    near(h.chance, e.chance, "chance")
    XCTAssertEqual(h.agree.count, e.agree.count)
    XCTAssertEqual(Array(h.agree.dropFirst()), e.agree.dropFirst().map { $0! }, "agree")
    XCTAssertEqual(Array(h.count.dropFirst()), e.cnt.dropFirst().map { $0! }, "cnt")
    XCTAssertEqual(h.spells.count, e.spells.count, "spells")
    for (x, y) in zip(h.spells, e.spells) {
      XCTAssertEqual([x.a, x.b], [y.a, y.b]); XCTAssertEqual(x.word, y.word)
      near(x.total, y.total, "spell total"); near(x.chance, y.chance, "spell chance")
    }
    XCTAssertEqual(s.days.count, e.days.count, "days")
    for (x, y) in zip(s.days, e.days) {
      XCTAssertEqual(x.date, y.d); XCTAssertEqual([x.a, x.b, x.n], [y.a, y.b, y.n], y.d)
      near(x.mm, y.mm, "day mm \(y.d)"); near(x.chance, y.chance, "day chance \(y.d)")
      XCTAssertEqual(x.agree, y.agree, y.d); XCTAssertEqual(x.count, y.cnt, y.d)
    }
    near(s.temp, e.temp, "temp"); near(s.wind, e.wind, "wind"); near(s.gusts, e.gusts, "gusts")

    let t = e.text
    XCTAssertEqual(s.headline.joined(separator: "\n"), t.headline)
    XCTAssertEqual(s.status, t.status)
    XCTAssertEqual(h.spells.map { s.spellTitle($0) + " " + s.spellDetail($0) }, t.spells)
    let cols = s.days.indices.map { s.dayColumn($0) }
    XCTAssertEqual(cols.map { "\($0.label) \($0.mm) \($0.chance)" }, t.days)
    XCTAssertEqual(cols.count, t.bars.count)
    for (i, (c, b)) in zip(cols, t.bars).enumerated() {
      near(c.bar, b.map { $0.height / 88 }, "bar \(i)")
      if let b { XCTAssertEqual(b.split, !s.days[i].agree, "bar \(i) split") }
    }
    XCTAssertEqual(s.days.indices.map { s.dayReadout($0) }, t.dayReadouts)
    XCTAssertEqual(t.hourReadouts.count, s.last)
    for j in 1...s.last { XCTAssertEqual(s.hourReadout(j), t.hourReadouts[j - 1], "hour \(j)") }
  }
}
