import SwiftUI

/// One icon. Each tap moves Light, OLED, Auto, then Light again. The icon shows the current mode.
struct AppearancePicker: View {
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var accent: AccentStore

    var body: some View {
        Button {
            appearance.cycle()
        } label: {
            Image(systemName: appearance.id.symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.paper)
                .frame(width: 32, height: 32)
                .background(accent.color, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(appearance.id.title)
        .accessibilityHint(Copy.appearanceHint)
    }
}
