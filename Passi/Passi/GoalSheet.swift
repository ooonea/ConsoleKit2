import SwiftUI

struct GoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Int
    let onSave: (Int) -> Void

    init(goal: Int, onSave: @escaping (Int) -> Void) {
        _draft = State(initialValue: goal)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                GoalPicker(draft: $draft)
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
}
