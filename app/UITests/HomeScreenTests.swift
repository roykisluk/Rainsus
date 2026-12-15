import XCTest

/// The real home screen: adds the widget (unless an earlier run left one) and waits for its place and its first line.
/// Reaches the network through the widget; not part of the hook.
final class HomeScreenTests: XCTestCase {
  let home = "Tel Aviv Coast"  // Places.home; the UI tests do not link RainsusCore

  func testWidgetOnHomeScreen() {
    let app = XCUIApplication()
    app.launch()
    // the app's screen shows the place as a button's label
    XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", home)).firstMatch
      .waitForExistence(timeout: 10))
    let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    XCUIDevice.shared.press(.home)
    sleep(2)
    func labels(_ q: XCUIElementQuery) -> [String] { q.allElementsBoundByIndex.prefix(40).map(\.label) }
    func texts(_ s: String) -> XCUIElement { sb.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch }

    if texts(home).waitForExistence(timeout: 3) {
      print("HOME a widget is there from an earlier run")
    } else {
      sb.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2)
      sleep(1)
      let edit = sb.buttons["Edit"]
      if edit.waitForExistence(timeout: 5) { edit.tap(); sleep(1) } else { print("HOME no Edit; buttons: \(labels(sb.buttons))") }
      let addWidget = sb.buttons["Add Widget"]
      XCTAssertTrue(addWidget.waitForExistence(timeout: 5), "no Add Widget; buttons: \(labels(sb.buttons))")
      addWidget.tap()
      sleep(2)
      let search = sb.searchFields.firstMatch
      XCTAssertTrue(search.waitForExistence(timeout: 5), "no search field")
      search.tap()
      search.typeText("Rainsus")
      sleep(2)
      let cell = sb.cells.containing(NSPredicate(format: "label CONTAINS 'Rainsus'")).firstMatch
      XCTAssertTrue(cell.waitForExistence(timeout: 5), "no Rainsus cell; cells: \(labels(sb.cells))")
      cell.tap()
      sleep(2)
      let addIt = sb.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch
      XCTAssertTrue(addIt.waitForExistence(timeout: 5), "no Add Widget on the widget's page; buttons: \(labels(sb.buttons))")
      addIt.tap()
      sleep(2)
      if sb.buttons["Done"].waitForExistence(timeout: 5) { sb.buttons["Done"].tap() } else { print("HOME no Done") }
    }

    // The widget's own words (Springboard may join its texts into one label, and the app's name begins with "Rain"),
    // and the place's name: the real widget, live.
    let words = ["Rain from", "Raining now", "Rain possible", "Possible rain", "No rain", "No fresh"]
      .map { NSPredicate(format: "label CONTAINS %@", $0) }
    let said = sb.staticTexts.matching(NSCompoundPredicate(orPredicateWithSubpredicates: words)).firstMatch
    let ok = said.waitForExistence(timeout: 60) && texts(home).exists
    print("HOME widget says: \(ok ? said.label : labels(sb.staticTexts).joined(separator: " | "))")
    let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    shot.lifetime = .keepAlways
    add(shot)
    XCTAssertTrue(ok, "the widget never showed its place and a forecast line")
  }
}
