import SwiftUI

struct PaywallView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var subscription: SubscriptionManager

    private let privacyURL = URL(string: "https://github.com/softrenzu/RooomVoice/blob/main/ios/RooomDo/PRIVACY.md")!
    private let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Image(systemName: "waveform.circle.fill")
                        .font(.system(size: 78))
                        .foregroundStyle(Color.accentColor.gradient)

                    VStack(spacing: 8) {
                        Text("RooomDo Premium")
                            .font(.largeTitle.bold())
                        Text("声だけで、やることを忘れない。")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 18) {
                        benefit("mic.fill", "音声登録が無制限", "思いついた瞬間に何件でも追加")
                        benefit("icloud.fill", "iCloudで自動同期", "同じApple Accountの端末でリストを共有")
                        benefit("repeat", "繰り返しタスク", "毎日・毎週・毎月を自動作成")
                    }
                    .padding(20)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))

                    Button {
                        Task {
                            if await subscription.purchase() { dismiss() }
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Text(subscription.isEligibleForIntroOffer ? "7日間無料で試す" : "Premiumを開始")
                                .font(.headline)
                            Text(subscription.isEligibleForIntroOffer ? "その後 \(subscription.priceText)・いつでも解約可能" : "\(subscription.priceText)・いつでも解約可能")
                                .font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(subscription.isLoading)

                    if subscription.isLoading {
                        ProgressView()
                    }

                    Button("購入を復元") {
                        Task { await subscription.restore() }
                    }
                    .font(.subheadline.weight(.semibold))

                    Text("無料期間終了の24時間前までに解約しない限り、自動更新されます。料金はApple Accountに請求されます。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    HStack(spacing: 18) {
                        Link("利用規約", destination: termsURL)
                        Link("プライバシー", destination: privacyURL)
                    }
                    .font(.caption)
                }
                .padding(24)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("閉じる") { dismiss() }
                }
            }
            .alert("購入", isPresented: Binding(
                get: { subscription.errorMessage != nil },
                set: { if !$0 { subscription.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(subscription.errorMessage ?? "")
            }
        }
    }

    private func benefit(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .frame(width: 34)
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}
