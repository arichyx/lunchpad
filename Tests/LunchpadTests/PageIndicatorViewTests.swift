import AppKit
import XCTest
@testable import Lunchpad

@MainActor
final class PageIndicatorViewTests: XCTestCase {
    func testPageChangesReuseTheExistingDots() {
        let indicator = PageIndicatorView()
        indicator.update(pageCount: 4, currentPage: 0)
        let dots = indicator.dotButtons.map(ObjectIdentifier.init)
        XCTAssertEqual(dots.count, 4)

        indicator.update(pageCount: 4, currentPage: 2)

        XCTAssertEqual(indicator.dotButtons.map(ObjectIdentifier.init), dots)
        XCTAssertEqual(indicator.dotButtons.map(\.isCurrentPage), [false, false, true, false])
    }

    func testPageCountChangesOnlyAddOrRemoveTheDifference() {
        let indicator = PageIndicatorView()
        indicator.update(pageCount: 3, currentPage: 0)
        let firstTwo = indicator.dotButtons.prefix(2).map(ObjectIdentifier.init)

        indicator.update(pageCount: 2, currentPage: 1)
        XCTAssertEqual(indicator.dotButtons.map(ObjectIdentifier.init), firstTwo)
        XCTAssertEqual(indicator.dotButtons.map(\.isCurrentPage), [false, true])

        indicator.update(pageCount: 5, currentPage: 4)
        XCTAssertEqual(indicator.dotButtons.count, 5)
        XCTAssertEqual(indicator.dotButtons.map(\.tag), [0, 1, 2, 3, 4])
        XCTAssertEqual(Array(indicator.dotButtons.prefix(2).map(ObjectIdentifier.init)), firstTwo)
    }

    func testASinglePageHidesTheIndicator() {
        let indicator = PageIndicatorView()
        indicator.update(pageCount: 3, currentPage: 0)
        indicator.update(pageCount: 1, currentPage: 0)

        XCTAssertTrue(indicator.isHidden)
        XCTAssertTrue(indicator.dotButtons.isEmpty)
    }
}
