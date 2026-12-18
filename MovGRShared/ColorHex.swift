import SwiftUI
import UIKit

public extension Color {
    init(hex: String?, fallback: Color = Color(.systemGray)) {
        guard let hex, !hex.isEmpty else {
            self = fallback
            return
        }
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            self = fallback
            return
        }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

public enum BrandColor {
    public static let metro = Color(hex: "e11d48")
    public static let live = Color(red: 16 / 255, green: 185 / 255, blue: 129 / 255)
    /// Fill colour for Consorcio shapes (pins, badges, live capsules). White content on top has 5:1 contrast.
    public static let ctagr = Color(hex: "15803d")
    /// Consorcio green for text and glyphs on system backgrounds: darker in light mode, lighter in dark mode.
    public static let ctagrAccent = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x4A / 255, green: 0xDE / 255, blue: 0x80 / 255, alpha: 1)
            : UIColor(red: 0x15 / 255, green: 0x80 / 255, blue: 0x3D / 255, alpha: 1)
    })
    public static let ctagrFill = Color.white
}
