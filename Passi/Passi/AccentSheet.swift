import SwiftUI

/// One sheet, six colors. Choosing a color applies it at once and keeps it after relaunch.
struct AccentSheet: View {
    @EnvironmentObject private var accent: AccentStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Circle()
                    .fill(accent.color)
                    .frame(width: 72, height: 72)
                    .accessibilityHidden(true)

                Text(accent.id.title)
                    .font(.system(.title3, design: .rounded).weight(.medium))
                    .foregroundStyle(Theme.ink)

                HStack(spacing: 14) {
                    ForEach(AccentID.allCases) { id in
                        Button {
                            accent.select(id)
                        } label: {
                            Circle()
                                .fill(id.color)
                                .frame(width: 36, height: 36)
                                .overlay {
                                    Circle()
                                        .stroke(Theme.ink, lineWidth: accent.id == id ? 2.5 : 0)
                                        .padding(-4)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(id.title)
                        .accessibilityAddTraits(accent.id == id ? [.isSelected] : [])
                    }
                }
                .padding(.top, 4)

                Spacer()
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.paper)
            .navigationTitle(Copy.accentTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.done) { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .background(Theme.paper)
    }
}

/// The Stride wordmark. Tapping it opens the accent palette.
struct StrideWordmark: View {
    @EnvironmentObject private var accent: AccentStore
    @EnvironmentObject private var appearance: AppearanceStore
    @State private var showAccent = false

    var body: some View {
        Button {
            showAccent = true
        } label: {
            Text("Stride")
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .tracking(1.4)
                .foregroundStyle(accent.color)
                .textCase(.uppercase)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Copy.accentHint)
        .sheet(isPresented: $showAccent) {
            AccentSheet()
                .environmentObject(accent)
                .tint(accent.color)
                .preferredColorScheme(appearance.colorScheme)
        }
    }
}
