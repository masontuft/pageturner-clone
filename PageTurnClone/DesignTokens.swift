import SwiftUI
import UIKit

/// One color with a value for light mode and one for dark mode, as
/// 0xRRGGBB numbers.
struct ColorToken {
    let lightHex: UInt32
    let darkHex: UInt32

    /// Follows the system appearance on its own.
    var color: Color {
        Color(uiColor: UIColor { (traits: UITraitCollection) -> UIColor in
            let hex: UInt32 = traits.userInterfaceStyle == .dark ? darkHex : lightHex
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: 1.0
            )
        })
    }
}

/// The Health palette from the ui-design-foundations skill. Views use these
/// names, never raw color values.
enum Palette {
    static let background: ColorToken = ColorToken(lightHex: 0xFFFFFF, darkHex: 0x001925)
    static let surface: ColorToken = ColorToken(lightHex: 0xEEF7FC, darkHex: 0x052A3A)
    static let text: ColorToken = ColorToken(lightHex: 0x005A7B, darkHex: 0x00BFFF)
    static let textMuted: ColorToken = ColorToken(lightHex: 0x0078A1, darkHex: 0x2599C8)
    static let border: ColorToken = ColorToken(lightHex: 0x0093C6, darkHex: 0x237CA2)
    /// A fill only. White text on it fails contrast, so pair it with onBrand.
    static let brand: ColorToken = ColorToken(lightHex: 0x00BFFF, darkHex: 0x00BFFF)
    static let onBrand: ColorToken = ColorToken(lightHex: 0x004862, darkHex: 0x004862)
    /// A fill only. Pair it with onAccent.
    static let accent: ColorToken = ColorToken(lightHex: 0xFF69B4, darkHex: 0xFF69B4)
    static let onAccent: ColorToken = ColorToken(lightHex: 0x62133F, darkHex: 0x62133F)
}

/// Spacing on a 4 point base, from the ui-style-futuristic skill.
enum Spacing {
    static let extraSmall: CGFloat = 4
    static let small: CGFloat = 8
    static let medium: CGFloat = 16
    static let large: CGFloat = 24
    static let extraLarge: CGFloat = 32
}

/// Corner radii from the ui-style-futuristic skill.
enum CornerRadius {
    static let control: CGFloat = 12
    static let card: CGFloat = 20
    static let sheet: CGFloat = 28
}
