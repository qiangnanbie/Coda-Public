#if os(iOS)
import SwiftUI
import UIKit

/// SaltUI 中文版 design tokens, aligned with the SaltUI Chinese demo's palette,
/// corner rhythm and card surface. The app keeps its own bottom chrome.
enum SaltPalette {
    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
    static let canvas = adaptive(0xf2f2f7, 0x000000)
    static let card = adaptive(0xffffff, 0x1c1c1e)
    static let accent = adaptive(0x0470e6, 0x0088ff)
    static let ink = adaptive(0x1e1715, 0xebeef1)
    static let stroke = Color(white: 0.55).opacity(0.15)
    static let radius: CGFloat = 26
}

extension View {
    func saltCard(radius: CGFloat = SaltPalette.radius) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(SaltPalette.card, in: shape)
            .overlay { shape.strokeBorder(SaltPalette.stroke, lineWidth: 0.5).allowsHitTesting(false) }
    }
}
#endif
