import XCTest

/// The widget's views in the app's gallery (launch argument -widgets), on the sample: the words are the page's own,
/// read from the sample's expected.json.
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
}
