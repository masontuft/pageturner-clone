import Foundation

/// The reader's gesture choices, saved between launches.
struct GestureSettings {

    private static let modeKey: String = "gestureMode"
    private static let swapKey: String = "isWinkSwapped"
    private static let sensitivityKey: String = "gestureSensitivity"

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

    /// How easily gestures fire, 0 to 1. Standard until the user moves it.
    /// A missing key reads as standard, not 0, which is the lowest setting.
    var sensitivity: Float {
        get {
            guard defaults.object(forKey: Self.sensitivityKey) != nil else {
                return GestureSensitivity.standard
            }
            return GestureSensitivity.clamped(defaults.float(forKey: Self.sensitivityKey))
        }
        nonmutating set { defaults.set(GestureSensitivity.clamped(newValue), forKey: Self.sensitivityKey) }
    }
}
