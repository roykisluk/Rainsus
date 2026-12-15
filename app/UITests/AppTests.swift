import XCTest

/// The app's screen on the bundled sample (launch argument -demo, no network): the page's words for it, the taps, the
/// place picker. The expected words are the page's own, from the sample's expected.json.
/// Run on a simulator that has never had the widget: a widget there fetches when the app is installed (CLAUDE.md).
final class AppTests: XCTestCase {
  struct Expected: Decodable {
    struct Text: Decodable { let headline: String; let spells, days, dayReadouts: [String]; let hourReadouts: [[String]] }
    struct Spell: Decodable { let a: Int }
    let last: Int
    let spells: [Spell]
    let text: Text
  }
  static let expected: Expected = {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("../RainsusCore/Tests/RainsusCoreTests/Fixtures/sample/expected.json")
    return try! JSONDecoder().decode(Expected.self, from: Data(contentsOf: url))
  }()
  let home = "Tel Aviv Coast"  // Places.home; the UI tests do not link RainsusCore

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
    let app = launch(), e = Self.expected.text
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

  /// The times on the screen are Israel's, as the forecast's words are, whatever the phone's zone. The sample was
  /// fetched at its first stamp.
  func testIsraelTime() {
    let app = XCUIApplication()
    app.launchArguments = ["-demo"]
    app.launchEnvironment["TZ"] = "Europe/London"
    app.launch()
    let t0 = String(Self.expected.text.hourReadouts[0][0].prefix(9).suffix(5))  // "Mon 18:00: …"
    XCTAssertTrue(app.staticTexts["Updated \(t0)"].waitForExistence(timeout: 10), "Updated \(t0)")
  }

  func testPlacePicker() {
    let app = launch(), target = "Beer Sheva"
    let place = app.buttons["place"]
    XCTAssertTrue(place.waitForExistence(timeout: 10))
    XCTAssertEqual(place.label, home)
    place.tap()
    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 5), "no search field")
    search.tap()
    search.typeText(String(target.prefix(4)))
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

  /// The plots: the readout, a tap by position, the folded plots, a tap on a spell. In this order, so that the plots
  /// have not scrolled before the tap by position.
  func testPlots() {
    let app = launch(), e = Self.expected, t = e.text
    XCTAssertTrue(app.staticTexts["Rain per hour"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Chance of rain"].exists)
    let readout = app.staticTexts["hour-readout"]
    XCTAssertEqual(readout.label, t.hourReadouts[0][0])
    let rain = app.descendants(matching: .any)["plot-rain"]
    let screen = app.windows.firstMatch.frame
    app.swipeUp()  // both plots on the screen: a tap by position does not scroll it
    let w = rain.frame.width / CGFloat(e.last)
    print("PLOT \(rain.frame) W \(w)")
    rain.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 2.5 * w, dy: rain.frame.height / 2)).tap()
    XCTAssertEqual(readout.label, t.hourReadouts[2][0])
    shot("plots-rain")

    folded(app, "Temperature").tap()
    XCTAssertEqual(app.staticTexts["readout-t"].label, t.hourReadouts[2][1])

    guard let a = e.spells.first?.a else { return }
    app.buttons["spell-0"].tap()
    XCTAssertEqual(readout.label, t.hourReadouts[a - 1][0])
    sleep(1)  // the scroll's animation
    XCTAssertLessThan(rain.frame.minX, screen.minX, "the plots did not scroll to the spell")
    app.swipeUp()
    shot("plots-spell")
    // the titles stay put while the plots scroll, and still answer a tap
    folded(app, "Wind").tap()
    XCTAssertEqual(app.staticTexts["readout-w"].label, t.hourReadouts[a - 1][2])
    folded(app, "Gusts").tap()
    XCTAssertEqual(app.staticTexts["readout-g"].label, t.hourReadouts[a - 1][3])
    app.swipeUp()
    shot("plots-folded-open")
  }

  /// A folded plot's title, a button.
  func folded(_ app: XCUIApplication, _ name: String) -> XCUIElement {
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
  }

  /// At least two seconds (and four) of sideways drags across the plots, then a tap: the screen still answers.
  func testSwipe() {
    let app = launch(), t = Self.expected.text
    let rain = app.descendants(matching: .any)["plot-rain"]
    XCTAssertTrue(rain.waitForExistence(timeout: 10))
    let screen = app.windows.firstMatch.frame
    if rain.frame.maxY > screen.maxY - 40 { app.swipeUp() }
    let y = rain.frame.midY, origin = app.coordinate(withNormalizedOffset: .zero)
    let left = origin.withOffset(CGVector(dx: 60, dy: y)), right = origin.withOffset(CGVector(dx: screen.width - 60, dy: y))
    let end = Date().addingTimeInterval(2)
    var n = 0
    while n < 4 || Date() < end {
      let (a, b) = n % 2 == 0 ? (right, left) : (left, right)
      a.press(forDuration: 0.01, thenDragTo: b, withVelocity: .fast, thenHoldForDuration: 0)
      n += 1
    }
    print("SWIPES \(n)")
    let readout = app.staticTexts["hour-readout"]
    origin.withOffset(CGVector(dx: screen.midX, dy: y)).tap()
    XCTAssertNotEqual(readout.label, t.hourReadouts[0][0], "a tap after the drags did not select an hour")
  }
}
