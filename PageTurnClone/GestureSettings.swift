import Foundation

/// The reader's gesture choices, saved between launches.
struct GestureSettings {

    private static let modeKey: String = "gestureMode"
    private static let swapKey: String = "isWinkSwapped"

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Wink until the user picks something else.
    var mode: GestureMode {
        get { defaults.string(forKey: Self.modeKey).flatMap { GestureMode(rawValue: $0) } ?? .wink }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.modeKey) }
    }

    /// When true, a left wink goes forward and a right wink goes back.
    var isWinkSwapped: Bool {
        get { defaults.bool(forKey: Self.swapKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.swapKey) }
    }
}
