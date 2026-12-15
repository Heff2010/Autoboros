import XCTest
@testable import Engine

final class EngineInfoTests: XCTestCase {
    func testVersionIsSet() {
        XCTAssertFalse(EngineInfo.version.isEmpty)
    }
}
