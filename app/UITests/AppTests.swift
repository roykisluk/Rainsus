import XCTest

/// The app's screen on the bundled sample (launch argument -demo, no network): the page's words for it, the taps, the
/// place picker. The expected words are the page's own, from the sample's expected.json.
final class AppTests: XCTestCase {
  struct Expected: Decodable {
    struct Text: Decodable { let headline: String; let spells, days, dayReadouts: [String] }
    let text: Text
  }
  static let expected: Expected.Text = {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("../RainsusCore/Tests/RainsusCoreTests/Fixtures/sample/expected.json")
    return try! JSONDecoder().decode(Expected.self, from: Data(contentsOf: url)).text
  }()
  let home = "תל-אביב, חוף"  // Places.home; the UI tests do not link RainsusCore

  func launch() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-demo"]
    app.launch()
    return app
  }
  func shot(_ name: String) {
    let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    a.name = name
    a.lifetime = .keepAlways
    add(a)
  }

  func testScreen() {
    let app = launch(), e = Self.expected
    for line in e.headline.split(separator: "\n").map(String.init) {
      XCTAssertTrue(app.staticTexts[line].waitForExistence(timeout: 10), "headline line \(line)")
    }
    XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'spell-'")).count, e.spells.count)
    if let first = e.spells.first { XCTAssertEqual(app.buttons["spell-0"].label, first) }
    for d in e.days {
      let label = String(d.split(separator: " ")[0])
      XCTAssertTrue(app.staticTexts[label].exists, "day label \(label)")
    }
    let readout = app.staticTexts["day-readout"]
    XCTAssertEqual(readout.label, e.dayReadouts[0])
    app.buttons["day-2"].tap()
    XCTAssertEqual(readout.label, e.dayReadouts[2])
    XCTAssertTrue(app.staticTexts["sources agree (4 in 5 or more)"].exists)
    XCTAssertTrue(app.staticTexts["sources split"].exists)
    XCTAssertTrue(app.links["Open-Meteo.com"].exists, "Open-Meteo credit link")
    XCTAssertTrue(app.links["Israel Meteorological Service"].exists, "IMS credit link")
    shot("screen-top")

    app.swipeUp()
    app.buttons["About the numbers"].tap()
    let first = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Sources: 13 weather models'")).firstMatch
    XCTAssertTrue(first.waitForExistence(timeout: 5), "About the numbers did not open")
    shot("screen-scrolled")
  }

  func testPlacePicker() {
    let app = launch(), target = "באר שבע"
    let place = app.buttons["place"]
    XCTAssertTrue(place.waitForExistence(timeout: 10))
    XCTAssertEqual(place.label, home)
    place.tap()
    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 5), "no search field")
    search.tap()
    search.typeText(String(target.prefix(3)))
    let row = app.buttons[target]
    XCTAssertTrue(row.waitForExistence(timeout: 5), "the search did not find \(target)")
    shot("screen-places")
    row.tap()
    XCTAssertTrue(place.waitForExistence(timeout: 5))
    XCTAssertEqual(place.label, target)
  }

  /// Needs, before the run: `xcrun simctl privacy <sim> grant location <bundle ID>` and
  /// `xcrun simctl location <sim> set 29.55,34.95` (Eilat).
  func testNearest() {
    let app = launch()
    let place = app.buttons["place"]
    XCTAssertTrue(place.waitForExistence(timeout: 10))
    place.tap()
    app.buttons["Nearest to me"].tap()
    let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["Allow While Using App"]
    if allow.waitForExistence(timeout: 3) { allow.tap() }  // in case the grant did not survive the install
    let moved = NSPredicate(format: "label != %@", home)
    expectation(for: moved, evaluatedWith: place)
    waitForExpectations(timeout: 15)
    print("NEAREST \(place.label)")
  }
}
