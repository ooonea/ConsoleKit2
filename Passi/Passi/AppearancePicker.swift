import SwiftUI

/// The theme selector itself: light, OLED, and auto, always visible.
struct AppearancePicker: View {
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var accent: AccentStore

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AppearanceID.allCases) { id in
                Button {
                    appearance.select(id)
                } label: {
                    Image(systemName: id.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(appearance.id == id ? Theme.paper : Theme.ink)
                        .frame(width: 30, height: 30)
                        .background(appearance.id == id ? accent.color : Theme.card, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(id.title)
                .accessibilityAddTraits(appearance.id == id ? [.isSelected] : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.appearanceTitle)
    }
}
