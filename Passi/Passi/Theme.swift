import SwiftUI

enum Theme {
    static let paper = Color("Paper")
    static let ink = Color("Ink")
    static let accent = Color("AccentColor")
    static let muted = Color("Ink").opacity(0.48)
    static let track = Color("Ink").opacity(0.08)
    static let card = Color("Ink").opacity(0.045)

    static let ringSize: CGFloat = 268
    static let ringWidth: CGFloat = 16
}
