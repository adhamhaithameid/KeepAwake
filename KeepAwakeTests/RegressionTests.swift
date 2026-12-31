import XCTest
@testable import KeepAwake

@MainActor
final class RegressionTests: XCTestCase {
    func test_expiry_reaches_the_controller() async {
        let (controller, session, _) = make()
        var expired = 0
        controller.onSessionExpired = { expired += 1 }

        await controller.activate(duration: .hours(1))
        await session.stop(reason: .expired)

        XCTAssertEqual(expired, 1)
        XCTAssertEqual(controller.statusMessage, "Session ended")
    }

    func test_battery_threshold_is_ignored_on_the_charger() async {
        let (_, session, _) = make(PowerSnapshot(batteryLevel: 10, isLowPowerModeEnabled: false, isOnBattery: false))

        await session.start(duration: .hours(1), options: options(threshold: 20))

        XCTAssertNotNil(session.activeSession)
    }

    func test_battery_threshold_is_checked_at_start() async {
        let (_, session, _) = make(PowerSnapshot(batteryLevel: 10, isLowPowerModeEnabled: false))

        await session.start(duration: .hours(1), options: options(threshold: 20))

        XCTAssertNil(session.activeSession)
        XCTAssertEqual(session.lastStopReason, .batteryThreshold)
    }

    func test_failed_assertion_releases_what_was_taken() async {
        let (controller, _, assertions) = make()
        assertions.shouldFail = true

        await controller.activate(duration: .hours(1))

        XCTAssertEqual(assertions.deactivateCalls, 1)
        XCTAssertNotNil(controller.lastAssertionError)
    }

    func test_low_power_refusal_is_not_reported_as_assertion_error() async {
        let (controller, _, _) = make(PowerSnapshot(batteryLevel: 80, isLowPowerModeEnabled: true))
        controller.settings.deactivateOnLowPowerMode = true

        await controller.activate(duration: .hours(1))

        XCTAssertEqual(controller.lastAssertionError, "Not started: Low Power Mode is on.")
    }

    func test_bundle_version_matches_the_project() {
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String, "1.0.0")
    }

    // MARK: - Helpers

    private func options(threshold: Int) -> SessionOptions {
        var options = SessionOptions.default
        options.batteryThreshold = threshold
        return options
    }

    private func make(
        _ snapshot: PowerSnapshot = PowerSnapshot(batteryLevel: 80, isLowPowerModeEnabled: false)
    ) -> (KeepAwakeController, ActivationSessionController, Assertions) {
        let assertions = Assertions()
        let session = ActivationSessionController(assertions: assertions, powerStatusProvider: Power(snapshot: snapshot))
        let controller = KeepAwakeController(
            settings: AppSettings(store: UserDefaults(suiteName: UUID().uuidString)!),
            sessionController: session,
            windowManager: Window(),
            launchAtLoginManager: Login(),
            linkOpener: NoOpLinkOpener(),
            focusService: FocusDetectionService()
        )
        return (controller, session, assertions)
    }
}

private final class Assertions: WakeAssertionControlling {
    var shouldFail = false
    var deactivateCalls = 0

    func activate(allowDisplaySleep: Bool) throws {
        if shouldFail { throw WakeAssertionError.couldNotCreateAssertion("test") }
    }

    func deactivate() { deactivateCalls += 1 }
}

private struct Power: PowerStatusProviding {
    let snapshot: PowerSnapshot
    func currentSnapshot() -> PowerSnapshot { snapshot }
}

@MainActor private final class Window: SettingsWindowManaging { func show(selectedTab: AppTab) {} }
@MainActor private final class Login: LaunchAtLoginManaging { var isEnabled = false }
