import SwiftUI

@main
struct PassiApp: App {
    @StateObject private var store = StepStore()
    @StateObject private var accent = AccentStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        EveningReminder.registerBackgroundRefresh()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(accent)
                .tint(accent.color)
                .task { store.start() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        Task {
                            await store.refresh()
                            await store.askForNotificationsIfNeeded()
                        }
                    }
                }
        }
    }
}
