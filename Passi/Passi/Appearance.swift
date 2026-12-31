import SwiftUI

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

    /// Forced scheme for Light and OLED. Auto leaves the system appearance alone.
    var colorScheme: ColorScheme? {
        switch self {
        case .light: .light
        case .oled: .dark
        case .auto: nil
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

    var colorScheme: ColorScheme? { id.colorScheme }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.id = AppearanceMemory.load(defaults: defaults)
    }

    func select(_ id: AppearanceID) {
        self.id = id
        AppearanceMemory.save(id, defaults: defaults)
    }
}
