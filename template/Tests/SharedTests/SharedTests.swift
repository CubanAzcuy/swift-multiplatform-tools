import Shared
import XCTest

final class SharedTests: XCTestCase {
    func testTheButtonCounts() {
        XCTAssertEqual(tapped(2), "Tapped 2 times")
    }
}
