import Core
import XCTest

final class CoreTests: XCTestCase {
    func testTheButtonCounts() {
        XCTAssertEqual(tapped(2), "Tapped 2 times")
    }
}
