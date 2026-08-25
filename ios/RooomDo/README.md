# RooomDo for iPhone

RooomDoは、話した内容をそのまま「やること」に変える、シンプルなiPhoneアプリです。

## 主な機能

- 1タップの日本語音声入力
- 「明日の10時」「金曜日」「8月30日」の期限抽出
- 「至急」「重要」から優先度を自動設定
- 今日・すべて・完了の3画面だけの管理
- 端末内JSON保存とローカル通知
- PremiumのiCloud同期と繰り返しタスク
- StoreKit 2による月額サブスクリプション

## 料金設計

- 無料: 手入力、基本リスト管理、毎月5回の音声登録
- RooomDo Premium: 月額500円、7日間無料体験、音声登録無制限、iCloud同期、繰り返しタスク

App Store Connectの商品IDは `com.rooomtech.rooomdo.premium.monthly` です。表示価格はStoreKitから取得するため、Apple側の設定が正本になります。

## 開発環境

- Xcode 16.4以降
- iOS 17.0以降
- Swift 5
- Bundle ID: `com.rooomtech.rooomdo`

## 起動

1. `RooomDo.xcodeproj` をXcodeで開きます。
2. Signing & CapabilitiesでROOOMTECHのTeamを選びます。
3. iCloudのKey-value storageを有効にします。
4. RooomDoスキームを選択してiPhoneまたはシミュレータで実行します。

StoreKitのローカルテスト設定は `StoreKit/RooomDo.storekit` です。

## テスト

```bash
xcodebuild test \
  -project RooomDo.xcodeproj \
  -scheme RooomDo \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro' \
  CODE_SIGNING_ALLOWED=NO
```

## プライバシー

録音音声はアプリで保存しません。端末が対応する場合はオンデバイス音声認識を優先し、対応しない場合はAppleの音声認識サービスが処理することがあります。詳細は [PRIVACY.md](PRIVACY.md) を参照してください。

## ライセンス

非商用利用はPolyForm Noncommercial License 1.0.0、商用利用はROOOMTECHとの別途有償契約です。詳細は [LICENSE.md](LICENSE.md) を参照してください。

Copyright 2026 ROOOMTECH K.K.
