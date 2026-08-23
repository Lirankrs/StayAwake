import XCTest

@MainActor
final class AppStateTests: XCTestCase {
    func testEnablingWhileAlreadyEnabledDoesNotCreateSecondAssertion() {
        let manager = MockSleepAssertionManager()
        let state = AppState(assertionManager: manager)

        state.enable()
        state.enable()

        XCTAssertTrue(state.isEnabled)
        XCTAssertEqual(manager.acquireCallCount, 1)
    }

    func testDisablingWhileDisabledIsSafe() {
        let manager = MockSleepAssertionManager()
        let state = AppState(assertionManager: manager)

        state.disable()

        XCTAssertFalse(state.isEnabled)
        XCTAssertEqual(manager.releaseCallCount, 0)
    }

    func testSuccessfulEnableAndDisableChangeState() {
        let manager = MockSleepAssertionManager()
        let state = AppState(assertionManager: manager)

        state.enable()
        XCTAssertTrue(state.isEnabled)
        XCTAssertTrue(manager.isActive)

        state.disable()
        XCTAssertFalse(state.isEnabled)
        XCTAssertFalse(manager.isActive)
        XCTAssertEqual(manager.releaseCallCount, 1)
    }

    func testAssertionFailureDoesNotReportEnabled() {
        let manager = MockSleepAssertionManager()
        manager.shouldFailAcquire = true
        let state = AppState(assertionManager: manager)

        state.enable()

        XCTAssertFalse(state.isEnabled)
        XCTAssertFalse(manager.isActive)
        XCTAssertNotNil(state.errorMessage)
    }

    func testReleaseFailureKeepsActiveStateVisible() {
        let manager = MockSleepAssertionManager()
        let state = AppState(assertionManager: manager)
        state.enable()
        manager.shouldFailRelease = true

        state.disable()

        XCTAssertTrue(state.isEnabled)
        XCTAssertTrue(manager.isActive)
        XCTAssertNotNil(state.errorMessage)
    }

    func testChangingModeWhileEnabledReplacesTheSingleAssertion() {
        let manager = MockSleepAssertionManager()
        let state = AppState(assertionManager: manager)
        state.enable()

        state.selectMode(.system)

        XCTAssertTrue(state.isEnabled)
        XCTAssertEqual(state.mode, .system)
        XCTAssertEqual(manager.activeMode, .system)
        XCTAssertEqual(manager.acquireCallCount, 2)
        XCTAssertEqual(manager.releaseCallCount, 1)
    }

    func testSelectingDurationWhileEnabledSchedulesExpiryWithoutNewAssertion() {
        let startDate = Date(timeIntervalSince1970: 1_700_000_000)
        let manager = MockSleepAssertionManager()
        let state = AppState(assertionManager: manager, now: { startDate })
        state.enable()

        state.selectDuration(.oneHour)

        XCTAssertEqual(state.duration, .oneHour)
        XCTAssertEqual(state.expirationDate, startDate.addingTimeInterval(3_600))
        XCTAssertEqual(manager.acquireCallCount, 1)
    }
}

private final class MockSleepAssertionManager: SleepAssertionManaging {
    enum MockError: Error {
        case failed
    }

    var activeMode: AwakeMode?
    var isActive: Bool { activeMode != nil }
    var shouldFailAcquire = false
    var shouldFailRelease = false
    private(set) var acquireCallCount = 0
    private(set) var releaseCallCount = 0

    func acquire(mode: AwakeMode) throws {
        acquireCallCount += 1
        if shouldFailAcquire {
            throw MockError.failed
        }
        activeMode = mode
    }

    func release() throws {
        releaseCallCount += 1
        if shouldFailRelease {
            throw MockError.failed
        }
        activeMode = nil
    }
}
