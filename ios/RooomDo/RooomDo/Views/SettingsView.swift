import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var taskStore: TaskStore
    @EnvironmentObject private var subscription: SubscriptionManager

    let onShowPremium: () -> Void

    @State private var confirmsDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section("プラン") {
                    if subscription.hasPremium {
                        Label("Premium利用中", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(Color.accentColor)
                        LabeledContent("iCloud同期", value: taskStore.isCloudSyncEnabled ? "オン" : "準備中")
                        Button("サブスクリプションを管理") {
                            Task { await subscription.showManageSubscriptions() }
                        }
                    } else {
                        LabeledContent("今月の無料音声入力", value: "残り\(subscription.remainingFreeVoiceUses)回")
                        Button("Premiumを試す", action: onShowPremium)
                            .fontWeight(.semibold)
                    }
                }

                Section("リスト") {
                    Button("完了済みをすべて削除", role: .destructive) {
                        confirmsDelete = true
                    }
                }

                Section("このアプリについて") {
                    LabeledContent("バージョン", value: "1.0.0")
                    Link("プライバシーポリシー", destination: URL(string: "https://github.com/softrenzu/RooomVoice/blob/main/ios/RooomDo/PRIVACY.md")!)
                    Link("サポート", destination: URL(string: "https://github.com/softrenzu/RooomVoice/issues")!)
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
            .confirmationDialog("完了済みの項目をすべて削除しますか？", isPresented: $confirmsDelete) {
                Button("削除", role: .destructive) { taskStore.deleteCompleted() }
                Button("キャンセル", role: .cancel) {}
            }
        }
    }
}
