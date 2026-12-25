import XCTest
@testable import GATIVX

final class GATIVXBrandTests: XCTestCase {
    func testUniversalAcronymUsesExcellenceAndSplitsAroundDarkBlueX() {
        XCTAssertEqual(
            GATIVXBrand.acronym,
            "Goal, Action, Train, Improve, Vitality & eXcellence"
        )
        XCTAssertEqual(
            GATIVXBrand.acronymPrefix + GATIVXBrand.acronymAccentLetter + GATIVXBrand.acronymSuffix,
            GATIVXBrand.acronym
        )
        XCTAssertEqual(GATIVXBrand.acronymAccentLetter, "X")
        XCTAssertFalse(GATIVXBrand.acronym.hasSuffix("| EXCEL"))
        XCTAssertTrue(GATIVXBrand.acronym.hasSuffix("eXcellence"))
    }
}
