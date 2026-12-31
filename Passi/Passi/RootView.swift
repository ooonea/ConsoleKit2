import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: StepStore

    var body: some View {
        Group {
            if store.needsIntro {
                IntroView(goal: store.goal) { goal in
                    Task { await store.finishIntro(goal: goal) }
                }
            } else {
                accessView
            }
        }
        .animation(.easeInOut(duration: 0.45), value: store.needsIntro)
        .animation(.easeInOut(duration: 0.35), value: store.access)
    }

    @ViewBuilder
    private var accessView: some View {
        Group {
            switch store.access {
            case .unknown:
                Theme.paper.ignoresSafeArea()
            case .needsPermission:
                PermissionView(
                    title: Copy.allowTitle,
                    message: Copy.allowBody,
                    actionTitle: Copy.allowAction
                ) {
                    Task { await store.requestAccess() }
                }
            case .denied:
                PermissionView(
                    title: Copy.deniedTitle,
                    message: Copy.deniedBody,
                    actionTitle: Copy.openSettings
                ) {
                    store.openSettings()
                }
            case .unavailable:
                PermissionView(
                    title: Copy.unavailableTitle,
                    message: Copy.unavailableBody,
                    actionTitle: Copy.retry
                ) {
                    store.start()
                }
            case .ready:
                HomeView()
            }
        }
    }
}
