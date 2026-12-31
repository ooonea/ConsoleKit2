import SwiftUI

struct AchievementsView: View {
    @EnvironmentObject private var store: StepStore
    @EnvironmentObject private var accent: AccentStore
    @Environment(\.dismiss) private var dismiss

    private var unlockedCount: Int {
        AchievementID.allCases.filter(store.achievements.isUnlocked).count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(Copy.unlockedCount(unlockedCount, AchievementID.allCases.count))
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(Theme.muted)

                    ForEach(AchievementID.allCases, id: \.self) { id in
                        row(for: id)
                    }
                }
                .padding(24)
            }
            .background(Theme.paper)
            .navigationTitle(Copy.achievements)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Copy.done) { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func row(for id: AchievementID) -> some View {
        let unlocked = store.achievements.isUnlocked(id)
        return HStack(spacing: 16) {
            Image(systemName: id.symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(unlocked ? Theme.paper : Theme.muted)
                .frame(width: 48, height: 48)
                .background(unlocked ? accent.color : Theme.card, in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(Copy.achievementTitle(id))
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(unlocked ? Theme.ink : Theme.muted)
                Text(Copy.achievementDetail(id))
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if let date = store.achievements.unlocked[id.rawValue] {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(accent.color)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.card.opacity(unlocked ? 1 : 0.55), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
