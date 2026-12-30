import SwiftUI

struct GoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Int
    let onSave: (Int) -> Void

    private let presets = [6_000, 8_000, 10_000, 12_000]

    init(goal: Int, onSave: @escaping (Int) -> Void) {
        _draft = State(initialValue: goal)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Text(Formatting.steps(draft))
                    .font(.system(size: 56, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())

                HStack(spacing: 18) {
                    stepButton(systemName: "minus") {
                        draft = Formatting.clampGoal(draft - Formatting.goalStep)
                    }
                    stepButton(systemName: "plus") {
                        draft = Formatting.clampGoal(draft + Formatting.goalStep)
                    }
                }

                HStack(spacing: 8) {
                    ForEach(presets, id: \.self) { preset in
                        Button {
                            draft = preset
                        } label: {
                            Text(Formatting.steps(preset))
                                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .foregroundStyle(draft == preset ? Theme.paper : Theme.ink)
                                .background(draft == preset ? Theme.ink : Theme.card, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()
            }
            .padding(28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.paper)
            .navigationTitle(Copy.goalTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Copy.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.save) {
                        onSave(draft)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func stepButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 52, height: 52)
                .background(Theme.card, in: Circle())
        }
        .buttonStyle(.plain)
    }
}
