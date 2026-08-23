import XCTest
import IOKit.pwr_mgt

final class SleepAssertionManagerTests: XCTestCase {
    func testAcquireIsIdempotentAndReleaseClearsAssertion() throws {
        let manager = SleepAssertionManager()
        defer { try? manager.release() }

        try manager.acquire(mode: .display)
        let firstAssertionID = manager.assertionID

        XCTAssertTrue(manager.isActive)
        XCTAssertNotEqual(firstAssertionID, IOPMAssertionID(kIOPMNullAssertionID))

        try manager.acquire(mode: .display)
        XCTAssertEqual(manager.assertionID, firstAssertionID)

        try manager.release()
        XCTAssertFalse(manager.isActive)
        XCTAssertEqual(manager.assertionID, IOPMAssertionID(kIOPMNullAssertionID))
    }

    func testReleaseWhileInactiveIsSafe() throws {
        let manager = SleepAssertionManager()

        try manager.release()

        XCTAssertFalse(manager.isActive)
    }

    func testSystemModeCanAcquireAndReleaseAssertion() throws {
        let manager = SleepAssertionManager()
        defer { try? manager.release() }

        try manager.acquire(mode: .system)

        XCTAssertTrue(manager.isActive)
        XCTAssertEqual(manager.activeMode, .system)

        try manager.release()
        XCTAssertFalse(manager.isActive)
    }
}
