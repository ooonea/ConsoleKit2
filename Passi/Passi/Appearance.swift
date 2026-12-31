import SwiftUI
import UIKit

/// Light keeps the current paper look. OLED is true black. Auto follows the iPhone.
enum AppearanceID: String, CaseIterable, Identifiable {
    case light
    case oled
    case auto

    var id: String { rawValue }

    var title: String {
        switch self {
        case .light: Copy.appearanceLight
        case .oled: Copy.appearanceOLED
        case .auto: Copy.appearanceAuto
        }
    }

    var symbol: String {
        switch self {
        case .light: "sun.max.fill"
        case .oled: "moon.fill"
        case .auto: "circle.lefthalf.filled"
        }
    }

    /// Light, then OLED, then Auto, then Light again.
    var next: AppearanceID {
        switch self {
        case .light: .oled
        case .oled: .auto
        case .auto: .light
        }
    }

    /// Window override. Auto uses unspecified so the iPhone appearance comes back
    /// even after Light or OLED had forced a scheme.
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .light: .light
        case .oled: .dark
        case .auto: .unspecified
        }
    }
}

/// Applies the chosen appearance on every window, including sheets.
enum AppearanceWindow {
    @MainActor
    static func apply(_ id: AppearanceID) {
        let style = id.interfaceStyle
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }
}

/// Remembers the chosen appearance on this device.
enum AppearanceMemory {
    static let key = "stride.appearance"
    static let fallback = AppearanceID.auto

    static func load(defaults: UserDefaults = .standard) -> AppearanceID {
        guard let raw = defaults.string(forKey: key), let id = AppearanceID(rawValue: raw) else {
            return fallback
        }
        return id
    }

    static func save(_ id: AppearanceID, defaults: UserDefaults = .standard) {
        defaults.set(id.rawValue, forKey: key)
    }
}

@MainActor
final class AppearanceStore: ObservableObject {
    @Published private(set) var id: AppearanceID
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.id = AppearanceMemory.load(defaults: defaults)
        AppearanceWindow.apply(self.id)
    }

    func select(_ id: AppearanceID) {
        self.id = id
        AppearanceMemory.save(id, defaults: defaults)
        AppearanceWindow.apply(id)
    }

    func cycle() {
        select(id.next)
    }

    func applyToWindows() {
        AppearanceWindow.apply(id)
    }
}
