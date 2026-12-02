import Foundation

/// The reader's gesture choices, saved between launches.
struct GestureSettings {

    private static let modeKey: String = "gestureMode"
    private static let swapKey: String = "isWinkSwapped"
    private static let sensitivityKey: String = "gestureSensitivity"
    private static let durationKey: String = "gestureDurationSensitivity"

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        migrateSensitivityIfNeeded()
    }

    /// Sensitivity used to move the hold time too. Now it moves only the
    /// thresholds, so a saved sensitivity gets the duration that gives the same
    /// hold time in seconds as before: 0.25 + sensitivity / 2. Runs once, the
    /// first time the duration key is missing.
    private func migrateSensitivityIfNeeded() {
        guard defaults.object(forKey: Self.durationKey) == nil,
              defaults.object(forKey: Self.sensitivityKey) != nil else { return }
        let oldSensitivity: Float = sensitivity
        durationSensitivity = 0.25 + oldSensitivity / 2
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

    /// How far a gesture must move, 0 to 1. Standard until the user moves it.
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

    /// How long a gesture must be held, 0 to 1. Standard until the user moves it.
    var durationSensitivity: Float {
        get {
            guard defaults.object(forKey: Self.durationKey) != nil else {
                return GestureSensitivity.standard
            }
            return GestureSensitivity.clamped(defaults.float(forKey: Self.durationKey))
        }
        nonmutating set { defaults.set(GestureSensitivity.clamped(newValue), forKey: Self.durationKey) }
    }
}
