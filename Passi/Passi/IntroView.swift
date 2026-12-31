import SwiftUI

struct IntroView: View {
    let goal: Int
    let onContinue: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft: Int
    @State private var showName = false
    @State private var showTitle = false
    @State private var showGoal = false
    @State private var showAction = false

    init(goal: Int, onContinue: @escaping (Int) -> Void) {
        self.goal = goal
        self.onContinue = onContinue
        _draft = State(initialValue: goal)
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            // Scroll when a short screen or larger text would otherwise push Continue out of reach.
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Stride")
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .tracking(1.4)
                        .foregroundStyle(Theme.accent)
                        .textCase(.uppercase)
                        .opacity(showName ? 1 : 0)

                    Text(Copy.introTitle)
                        .font(.system(size: 40, weight: .medium, design: .serif))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 28)
                        .opacity(showTitle ? 1 : 0)
                        .offset(y: showTitle ? 0 : 10)

                    Text(Copy.introBody)
                        .font(.system(.body, design: .rounded))
                        .foregroundStyle(Theme.muted)
                        .padding(.top, 16)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(showTitle ? 1 : 0)

                    GoalPicker(draft: $draft)
                        .padding(.top, 36)
                        .opacity(showGoal ? 1 : 0)
                        .offset(y: showGoal ? 0 : 14)

                    Button {
                        onContinue(draft)
                    } label: {
                        Text(Copy.introContinue)
                            .font(.system(.body, design: .rounded).weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .foregroundStyle(Theme.paper)
                            .background(Theme.ink, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 28)
                    .opacity(showAction ? 1 : 0)
                    .offset(y: showAction ? 0 : 8)
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear(perform: reveal)
    }

    private func reveal() {
        if reduceMotion {
            showName = true
            showTitle = true
            showGoal = true
            showAction = true
            return
        }
        withAnimation(.easeOut(duration: 0.9)) { showName = true }
        withAnimation(.easeOut(duration: 1.15).delay(0.35)) { showTitle = true }
        withAnimation(.easeOut(duration: 1.05).delay(0.85)) { showGoal = true }
        withAnimation(.easeOut(duration: 0.8).delay(1.35)) { showAction = true }
    }
}
