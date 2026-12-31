import SwiftUI

struct PermissionView: View {
    let title: String
    let message: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                Text("Stride")
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.accent)
                    .textCase(.uppercase)

                Spacer()

                Text(title)
                    .font(.system(size: 40, weight: .medium, design: .serif))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)

                Text(message)
                    .font(.system(.body, design: .rounded))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 16)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()

                Button(action: action) {
                    Text(actionTitle)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .foregroundStyle(Theme.paper)
                        .background(Theme.ink, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isButton)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
        }
    }
}
