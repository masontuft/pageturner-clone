import XCTest
@testable import PageTurnClone

/// Holds the palette to the contrast floors in ui-design-foundations, in
/// both light and dark mode.
final class DesignTokensTests: XCTestCase {

    /// WCAG relative luminance of a 0xRRGGBB color.
    private func luminance(_ hex: UInt32) -> Double {
        let channels: [Double] = [16, 8, 0].map { (shift: UInt32) -> Double in
            let value: Double = Double((hex >> shift) & 0xFF) / 255.0
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
    }

    private func assertContrast(
        _ foreground: ColorToken,
        on background: ColorToken,
        atLeast minimum: Double,
        _ name: String
    ) {
        let pairs: [(String, UInt32, UInt32)] = [
            ("light", foreground.lightHex, background.lightHex),
            ("dark", foreground.darkHex, background.darkHex),
        ]
        for (mode, front, back) in pairs {
            let values: [Double] = [luminance(front), luminance(back)].sorted()
            let ratio: Double = (values[1] + 0.05) / (values[0] + 0.05)
            XCTAssertGreaterThanOrEqual(ratio, minimum, "\(name), \(mode) mode, is \(ratio)")
        }
    }

    func testTextPairsMeetBodyTextContrast() {
        assertContrast(Palette.text, on: Palette.background, atLeast: 4.5, "text on background")
        assertContrast(Palette.text, on: Palette.surface, atLeast: 4.5, "text on surface")
        assertContrast(Palette.textMuted, on: Palette.background, atLeast: 4.5, "muted text on background")
        assertContrast(Palette.textMuted, on: Palette.surface, atLeast: 4.5, "muted text on surface")
        assertContrast(Palette.onBrand, on: Palette.brand, atLeast: 4.5, "text on brand")
        assertContrast(Palette.onAccent, on: Palette.accent, atLeast: 4.5, "text on accent")
    }

    func testBordersMeetInterfaceContrast() {
        assertContrast(Palette.border, on: Palette.background, atLeast: 3.0, "border on background")
    }
}
