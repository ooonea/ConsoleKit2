import SwiftUI
import UIKit

enum Theme {
    static let paper = Color("Paper")
    static let ink = Color("Ink")
    /// Secondary labels stay dark enough to read on paper and on OLED black.
    static let muted = Color("Ink").opacity(0.62)
    static let track = Color(uiColor: UIColor { traits in
        ink(traits).withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.18 : 0.08)
    })
    static let card = Color(uiColor: UIColor { traits in
        ink(traits).withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.12 : 0.045)
    })

    private static func ink(_ traits: UITraitCollection) -> UIColor {
        (UIColor(named: "Ink") ?? .label).resolvedColor(with: traits)
    }

    static let ringSize: CGFloat = 268
    static let ringWidth: CGFloat = 16
}
