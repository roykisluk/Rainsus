import XCTest
@testable import RainsusCore

final class PlacesTests: XCTestCase {
  func testPlaces() {
    XCTAssertEqual(Places.all.count, 175)
    XCTAssertEqual(Places.home.id, "2")
    XCTAssertNil(Places.find("x"))
    XCTAssertEqual(Places.nearest(lat: Places.home.lat, lon: Places.home.lon), Places.home)
    XCTAssertLessThan(Places.nearest(lat: 29.55, lon: 34.95).lat, 30.5)
  }
}
