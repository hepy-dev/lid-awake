import AppKit
import SwiftUI

enum Theme {
    // MARK: - Satin-inspired Semantic Surfaces & Labels

    static let labelPrimary = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.114, green: 0.114, blue: 0.122, alpha: 1.0), // #1d1d1f
        dark: NSColor(srgbRed: 0.961, green: 0.961, blue: 0.969, alpha: 1.0)   // #f5f5f7
    ))

    static let labelSecondary = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.259, green: 0.259, blue: 0.271, alpha: 1.0), // #424245
        dark: NSColor(srgbRed: 0.682, green: 0.682, blue: 0.698, alpha: 1.0)    // #aeaeb2
    ))

    static let labelTertiary = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.431, green: 0.431, blue: 0.451, alpha: 1.0), // #6e6e73
        dark: NSColor(srgbRed: 0.525, green: 0.525, blue: 0.545, alpha: 1.0)    // #86868b
    ))

    static let surfaceSunken = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.065),
        dark: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.30)
    ))

    static let surfaceRaised = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.98),
        dark: NSColor(srgbRed: 0.215, green: 0.215, blue: 0.235, alpha: 1.0)
    ))

    static let surfaceRow = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.038),
        dark: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.055)
    ))

    static let surfaceHover = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.06),
        dark: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.09)
    ))

    static let hairline = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.09),
        dark: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.12)
    ))

    static let controlBorder = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.12),
        dark: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.14)
    ))

    static let thumbShadow = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.10),
        dark: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 0.36)
    ))

    // MARK: - Status Colors (Reserved Strictly for Status Signals)

    static let amberNSColor = dynamicColor(
        light: NSColor(srgbRed: 0.851, green: 0.467, blue: 0.024, alpha: 1.0), // #d97706
        dark: NSColor(srgbRed: 0.961, green: 0.620, blue: 0.043, alpha: 1.0)   // #f59e0b
    )

    static let amberAccent = Color(nsColor: amberNSColor)

    static let amberSoftFill = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.851, green: 0.467, blue: 0.024, alpha: 0.09),
        dark: NSColor(srgbRed: 0.961, green: 0.620, blue: 0.043, alpha: 0.13)
    ))

    static let amberSoftBorder = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.851, green: 0.467, blue: 0.024, alpha: 0.20),
        dark: NSColor(srgbRed: 0.961, green: 0.620, blue: 0.043, alpha: 0.24)
    ))

    static let success = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.141, green: 0.541, blue: 0.239, alpha: 1.0), // #248a3d
        dark: NSColor(srgbRed: 0.188, green: 0.820, blue: 0.345, alpha: 1.0)   // #30d158
    ))

    static let warning = Color(nsColor: dynamicColor(
        light: NSColor(srgbRed: 0.698, green: 0.314, blue: 0.0, alpha: 1.0),   // #b25000
        dark: NSColor(srgbRed: 0.961, green: 0.620, blue: 0.043, alpha: 1.0)   // #f59e0b
    ))

    // MARK: - Motion (Matching Satin tokens.css)

    static let durFast: Double = 0.12
    static let durBase: Double = 0.20
    static let pressScale: CGFloat = 0.97

    static let easeOpen = Animation.timingCurve(0.32, 0.72, 0.0, 1.0, duration: durBase)
    static let easeFast = Animation.timingCurve(0.0, 0.0, 0.58, 1.0, duration: durFast)

    private static func dynamicColor(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua ? dark : light
        }
    }
}
