import Foundation
import IOKit.pwr_mgt

// MARK: - Protocol

/// Abstraction over IOKit power assertions so tests can mock this layer.
protocol WakeAssertionControlling {
    /// Begin keeping the Mac (and optionally the display) awake.
    /// - Parameter allowDisplaySleep: If `true`, only system sleep is blocked;
    ///   the display may still dim and sleep normally.
    func activate(allowDisplaySleep: Bool) throws
    func deactivate()
}

enum WakeAssertionError: Error {
    case couldNotCreateAssertion(String)
}

// MARK: - Live implementation

/// Holds `PreventUserIdleSystemSleep`, plus `PreventUserIdleDisplaySleep` when
/// the display must stay on. Both work on battery and on AC power.
final class LiveWakeAssertionController: WakeAssertionControlling {
    private var systemAssertionID: IOPMAssertionID = 0
    private var displayAssertionID: IOPMAssertionID = 0

    func activate(allowDisplaySleep: Bool) throws {
        deactivate()

        try createAssertion(
            type: kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            name: "KeepAwake — preventing idle system sleep" as CFString,
            id: &systemAssertionID
        )

        if !allowDisplaySleep {
            try createAssertion(
                type: kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                name: "KeepAwake — keeping display on" as CFString,
                id: &displayAssertionID
            )
        }
    }

    func deactivate() {
        if systemAssertionID != 0 {
            IOPMAssertionRelease(systemAssertionID)
            systemAssertionID = 0
        }
        if displayAssertionID != 0 {
            IOPMAssertionRelease(displayAssertionID)
            displayAssertionID = 0
        }
    }

    // MARK: - Private

    private func createAssertion(type: CFString, name: CFString, id: inout IOPMAssertionID) throws {
        let result = IOPMAssertionCreateWithName(
            type,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            name,
            &id
        )
        guard result == kIOReturnSuccess else {
            throw WakeAssertionError.couldNotCreateAssertion(name as String)
        }
    }
}
