import SwiftUI

@main
struct RooomDoApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var taskStore = TaskStore()
    @StateObject private var subscription = SubscriptionManager()

    var body: some Scene {
        WindowGroup {
            TaskListView()
                .environmentObject(taskStore)
                .environmentObject(subscription)
                .onAppear {
                    taskStore.setPremium(subscription.hasPremium)
                }
                .onChange(of: subscription.hasPremium) { _, isPremium in
                    taskStore.setPremium(isPremium)
                }
        }
    }
}
