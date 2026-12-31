import SwiftUI

@main
struct PassiApp: App {
    @StateObject private var store = StepStore()
    @StateObject private var accent = AccentStore()
    @StateObject private var appearance = AppearanceStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        EveningReminder.registerBackgroundRefresh()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(accent)
                .environmentObject(appearance)
                .tint(accent.color)
                .task { store.start() }
                .onAppear { appearance.applyToWindows() }
                .onChange(of: appearance.id) { _, _ in
                    appearance.applyToWindows()
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        appearance.applyToWindows()
                        Task {
                            await store.refresh()
                            await store.askForNotificationsIfNeeded()
                        }
                    }
                }
        }
    }
}
