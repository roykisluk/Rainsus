import XCTest

/// The widget's views in the app's gallery (launch argument -widgets), on the sample: the words are the page's own,
/// read from the sample's expected.json.
/// Run on a simulator that has never had the widget: a widget there fetches when the app is installed (CLAUDE.md).
final class WidgetTests: XCTestCase {
  func testGallery() throws {
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("../RainsusCore/Tests/RainsusCoreTests/Fixtures/sample/expected.json")
    let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    let text = try XCTUnwrap(json["text"] as? [String: Any])
    let headline = try XCTUnwrap((text["headline"] as? String)?.components(separatedBy: "\n").first)
    // "Wed 15:00 to Thu 20:00 Heavy rain, 23 mm, 100% chance" from its word on
    let spell = (text["spells"] as? [String])?.first.map {
      String($0[$0.range(of: #"^.*\d\d:\d\d "#, options: .regularExpression)!.upperBound...])
    }

    let app = XCUIApplication()
    app.launchArguments = ["-widgets"]
    app.launch()
    XCTAssertTrue(app.staticTexts[headline].waitForExistence(timeout: 10), headline)
    if let spell { XCTAssertTrue(app.staticTexts[spell].exists, spell) }
    XCTAssertTrue(app.staticTexts["No fresh forecast"].exists)
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.lifetime = .keepAlways
    add(shot)
  }

  /// The large widget on the recording with cloud cover and humidity: its conditions line is there.
  func testSkyLarge() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-widgets-sky"]
    app.launch()
    XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Humidity '")).firstMatch.waitForExistence(timeout: 10))
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.lifetime = .keepAlways
    add(shot)
  }

  /// The rain widget: both charts' titles are there, in the large and the medium size.
  func testRainWidgets() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-widgets-rain"]
    app.launch()
    XCTAssertTrue(app.staticTexts["Rain per hour mm"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Chance of rain %"].exists)
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.lifetime = .keepAlways
    add(shot)
  }

  /// The lock-screen widget's first line (LockWidget: `.headline`, 2 lines, scaled down to 0.6 at most) holds every
  /// headline the page can give, the hour included, in about 150 points: each fixture's, and the long forms.
  func testLockHeadlineFits() throws {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .appendingPathComponent("../RainsusCore/Tests/RainsusCoreTests/Fixtures")
    var lines = ["Rain possible now, likely from tomorrow 23:00.", "Rain possible now, until tomorrow 23:00.",
                 "Possible rain from tomorrow 23:00.", "Raining now, until tomorrow 23:00.", "No rain in the next 5 days."]
    for name in try FileManager.default.contentsOfDirectory(atPath: fixtures.path) {
      let json = try JSONSerialization.jsonObject(with: Data(contentsOf: fixtures.appendingPathComponent("\(name)/expected.json")))
      lines.append(try XCTUnwrap(((json as? [String: Any])?["text"] as? [String: Any])?["headline"] as? String)
        .components(separatedBy: "\n")[0])
    }
    let headline = UIFont.preferredFont(forTextStyle: .headline)
    let font = UIFont(descriptor: headline.fontDescriptor, size: headline.pointSize * 0.6)
    for line in lines {
      let h = (line as NSString).boundingRect(with: CGSize(width: 150, height: 1000), options: .usesLineFragmentOrigin,
                                              attributes: [.font: font], context: nil).height
      XCTAssertLessThanOrEqual((h / font.lineHeight).rounded(), 2, line)
    }
  }
}
