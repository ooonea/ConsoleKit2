import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: StepStore

    var body: some View {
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
        .animation(.easeInOut(duration: 0.35), value: store.access)
    }
}
