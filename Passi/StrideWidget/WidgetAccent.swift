import SwiftUI
import UIKit

/// Same short palette as the app. The widget reads the chosen id from the shared group.
enum WidgetAccent {
    static let key = "stride.accent"

    static func color(from defaults: UserDefaults?) -> Color {
        let raw = defaults?.string(forKey: key) ?? ""
        switch raw {
        case "forest":
            return Color(light: rgb(0.277, 0.464, 0.335), dark: rgb(0.420, 0.620, 0.470))
        case "ocean":
            return Color(light: rgb(0.196, 0.400, 0.620), dark: rgb(0.380, 0.580, 0.780))
        case "plum":
            return Color(light: rgb(0.490, 0.286, 0.490), dark: rgb(0.680, 0.430, 0.670))
        case "amber":
            return Color(light: rgb(0.580, 0.382, 0.122), dark: rgb(0.820, 0.590, 0.250))
        case "slate":
            return Color(light: rgb(0.310, 0.365, 0.430), dark: rgb(0.560, 0.620, 0.690))
        default:
            return Color("AccentColor")
        }
    }

    private static func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color {
        Color(red: red, green: green, blue: blue)
    }
}

private extension Color {
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}
