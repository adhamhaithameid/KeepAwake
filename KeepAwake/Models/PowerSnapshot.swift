import Foundation

struct PowerSnapshot: Equatable {
    let batteryLevel: Int?
    let isLowPowerModeEnabled: Bool
    var isOnBattery: Bool = true
}
