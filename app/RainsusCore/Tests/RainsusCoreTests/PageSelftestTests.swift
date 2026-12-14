import XCTest
@testable import RainsusCore

/// The page's own selftest(), assertion for assertion.
final class PageSelftestTests: XCTestCase {
  func testSummarize() {
    let S = summarize([[5, 1, 1, 0, 0, 1, 0, 0, 0, 0.5], [5, 1, 1, 0, 0, 1, 0, 0, 0, nil], [5, 1, 0, 0, 0, 1, 0, 0, 0, nil],
                       [5, 1, 0, 0, 0, 0, 0, 0, 0, nil], [5, 0, 0, 0, 0, 0, 0, 0, 0, nil]])
    XCTAssert(S.mm[0] == nil && abs(S.mm[1]! - 0.8) < 1e-9 && S.mm[9] == 0.5, "mm mean")
    XCTAssert(S.chance[1] == 80 && S.chance[2] == 40 && S.chance[9] == 100, "chance")
    XCTAssert(S.agree[1] && !S.agree[2] && !S.agree[5] && S.agree[3] && S.count[2] == [3, 5], "agree/split")
    XCTAssert(S.spells.count == 2 && S.spells[0].a == 1 && S.spells[0].b == 5 && S.spells[1].a == 9,
              "spell boundaries and gap merging")
    XCTAssert(abs(S.spells[0].total - 1.8) < 1e-9 && S.spells[0].chance == 80 && S.spells[1].chance == 100,
              "spell total and chance")
    XCTAssert(S.spells[0].word == "Light rain" && S.spells[1].word == "Drizzle", "spell word")
  }

  func testDaily() {
    let d = daily([[0, 1, 1, 0, 0], [0, 1, 0, 0, 0], [0, 0.5, 0, 0, 0], [0, 1, nil, 0, 0]], dayOf: ["", "x", "x", "y", "y"])
    let (d1, d2) = (d[0], d[1])
    XCTAssert(d1.n == 3 && d2.n == 4 && d1.a == 1 && d1.b == 2 && d2.a == 3, "daily: a source with a null in the day is left out")
    XCTAssert(abs(d1.mm! - 3.5 / 3) < 1e-9 && abs(d1.chance! - 200 / 3) < 1e-9 && d2.chance == 0, "daily mm and chance")
    XCTAssert(!d1.agree && d2.agree && d1.count == [2, 3], "daily agree/split")
  }
}
