import SwiftUI
import UIKit
import WidgetKit

/// A short palette. The first color is the original Stride terracotta.
enum AccentID: String, CaseIterable, Identifiable {
    case terracotta
    case forest
    case ocean
    case plum
    case amber
    case slate

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .terracotta:
            Color(light: rgb(0.776, 0.353, 0.196), dark: rgb(0.886, 0.455, 0.290))
        case .forest:
            Color(light: rgb(0.286, 0.478, 0.345), dark: rgb(0.420, 0.620, 0.470))
        case .ocean:
            Color(light: rgb(0.196, 0.400, 0.620), dark: rgb(0.380, 0.580, 0.780))
        case .plum:
            Color(light: rgb(0.490, 0.286, 0.490), dark: rgb(0.680, 0.430, 0.670))
        case .amber:
            Color(light: rgb(0.690, 0.455, 0.145), dark: rgb(0.820, 0.590, 0.250))
        case .slate:
            Color(light: rgb(0.310, 0.365, 0.430), dark: rgb(0.560, 0.620, 0.690))
        }
    }

    var title: String {
        switch self {
        case .terracotta: Copy.accentTerracotta
        case .forest: Copy.accentForest
        case .ocean: Copy.accentOcean
        case .plum: Copy.accentPlum
        case .amber: Copy.accentAmber
        case .slate: Copy.accentSlate
        }
    }
}

/// Remembers the chosen accent on this device.
enum AccentMemory {
    static let key = "stride.accent"
    static let fallback = AccentID.terracotta

    static func load(defaults: UserDefaults = .standard) -> AccentID {
        guard let raw = defaults.string(forKey: key), let id = AccentID(rawValue: raw) else {
            return fallback
        }
        return id
    }

    static func save(_ id: AccentID, defaults: UserDefaults = .standard) {
        defaults.set(id.rawValue, forKey: key)
    }

    /// The widget can read the accent only when the App Store build has the shared group.
    /// The SideInstaller build has no App Group, so this write is skipped there.
    static func shareWithWidget(_ id: AccentID) {
        guard let group = UserDefaults(suiteName: WidgetSnapshot.appGroup) else { return }
        group.set(id.rawValue, forKey: key)
        WidgetCenter.shared.reloadTimelines(ofKind: "StrideSteps")
    }
}

@MainActor
final class AccentStore: ObservableObject {
    @Published private(set) var id: AccentID
    private let defaults: UserDefaults

    var color: Color { id.color }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.id = AccentMemory.load(defaults: defaults)
        AccentMemory.shareWithWidget(self.id)
    }

    func select(_ id: AccentID) {
        self.id = id
        AccentMemory.save(id, defaults: defaults)
        AccentMemory.shareWithWidget(id)
    }
}

private func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color {
    Color(red: red, green: green, blue: blue)
}

private extension Color {
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}
