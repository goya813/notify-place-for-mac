# NotifyPlace for Mac

macOS の通知バナーの表示位置を変更するメニューバーアプリケーションです。

デフォルトでは画面右上に表示される通知バナーを、左上・右上・左下・右下の任意のコーナーに移動できます。

## 動作要件

- macOS 13.0 (Ventura) 以降
- アクセシビリティ権限の許可

## インストール・起動

### Xcode から

1. Xcode で `NotifyPlace/NotifyPlace.xcodeproj` を開く
2. ビルド & 実行 (⌘R)
3. 初回起動時にアクセシビリティ権限のダイアログが表示されるので許可する
   - システム設定 > プライバシーとセキュリティ > アクセシビリティ から手動で追加も可能
4. メニューバーのベルアイコン (🔔) から通知の表示位置を選択

### CLI から

**ビルド (Debug):**

```bash
cd NotifyPlace
xcodebuild -project NotifyPlace.xcodeproj -scheme NotifyPlace -configuration Debug build
```

**ビルド (Release):**

出力先を `build/` ディレクトリに指定してビルドします。

```bash
cd NotifyPlace
xcodebuild -project NotifyPlace.xcodeproj \
  -scheme NotifyPlace \
  -configuration Release \
  CONFIGURATION_BUILD_DIR="$(pwd)/build" \
  build
```

ビルド成功後、`NotifyPlace/build/NotifyPlace.app` が生成されます。

**実行:**

```bash
open build/NotifyPlace.app
```

**`/Applications` にインストールして実行:**

```bash
cp -r build/NotifyPlace.app /Applications/
open /Applications/NotifyPlace.app
```

**終了:**

メニューバーから「Quit NotifyPlace」を選択するか、以下のコマンドで終了できます。

```bash
killall NotifyPlace
```

**クリーン:**

```bash
cd NotifyPlace
xcodebuild -project NotifyPlace.xcodeproj -scheme NotifyPlace clean
rm -rf build
```

## システム概要

```
┌─────────────────────────────────────────────────────┐
│  NotifyPlaceApp (@main)                             │
│  ├── AppState (ObservableObject)                    │
│  │   ├── 権限チェック・ポーリング                       │
│  │   ├── NotificationObserver の管理                 │
│  │   └── NC プロセス再起動の監視                       │
│  ├── MenuBarExtra (SwiftUI)                         │
│  │   ├── MenuBarView                                │
│  │   └── PositionPickerView (2×2 グリッド)            │
│  └── Services                                       │
│      ├── PermissionManager     … 権限管理             │
│      ├── AccessibilityService  … AX API 操作         │
│      ├── NotificationObserver  … バナー検出・移動      │
│      └── ScreenGeometry        … 座標計算             │
└─────────────────────────────────────────────────────┘
```

### 処理フロー

1. アプリ起動時に `AXIsProcessTrustedWithOptions` でアクセシビリティ権限を確認・要求
2. `com.apple.notificationcenterui` プロセスの PID を取得
3. `AXObserverCreate` で AX オブザーバーを作成し、`kAXWindowCreatedNotification` を購読
4. 通知バナーのウィンドウ生成を検知すると:
   - AX 属性 (サイズ・subrole) でバナーかどうかを判定（属性未準備時は最大5回リトライ）
   - ユーザーが選択した画面コーナーの座標を計算
   - `AXUIElementSetAttributeValue` でウィンドウ位置を設定
   - スライドインアニメーションに対抗するため、50ms 間隔で 10 回位置を再設定
5. `NotificationCenter` プロセスが再起動された場合、自動的にオブザーバーを再接続

## 技術詳細

### Accessibility API (AXUIElement)

macOS のアクセシビリティフレームワークを使用して、他プロセスのウィンドウ情報の取得と操作を行います。

- **`AXUIElementCreateApplication`** — PID からアプリケーション要素を取得
- **`AXUIElementCopyAttributeValue`** — ウィンドウのサイズ・位置・subrole を読み取り
- **`AXUIElementSetAttributeValue`** — ウィンドウの位置を変更
- **`AXObserverCreate` / `AXObserverAddNotification`** — ウィンドウ生成イベントのリアルタイム監視

### 通知バナーの識別

`com.apple.notificationcenterui` プロセスは複数のウィンドウを持ちます。通知バナーを他のウィンドウ（通知センターパネル、ウィジェットなど）と区別するために以下の条件を使用しています:

- subrole が `AXSystemDialog`（通知センターパネル）でないこと
- ウィンドウサイズが幅 300〜450pt、高さ 40〜250pt の範囲であること

### 座標系変換

macOS には2つの座標系があり、変換が必要です:

| 座標系 | 原点 | 用途 |
|--------|------|------|
| AppKit (`NSScreen.frame`) | プライマリディスプレイの左下 | UI レイアウト |
| Accessibility (AX) | プライマリディスプレイの左上 | ウィンドウ操作 |

`ScreenGeometry` モジュールが `visibleFrame`（メニューバー・Dock を除いた領域）を AX 座標に変換し、画面外にはみ出さないようクランプ処理を行います。

### アプリサンドボックス

Accessibility API はアプリサンドボックス内では動作しないため、サンドボックスは無効にしています。そのため Mac App Store での配布はできません。

## 既知のリスクと制限事項

### 機能面のリスク

| リスク | 詳細 | 軽減策 |
|--------|------|--------|
| **macOS アップデートによる動作不良** | 通知バナーのサイズや AX プロパティが変更されると、バナーの識別に失敗して位置が変わらなくなる可能性があります | サイズ範囲のヒューリスティックを定数化し、調整しやすくしています |
| **マルチモニター環境での位置ずれ** | ディスプレイの着脱時に画面座標が変わるため、一時的に意図しない位置に通知が表示される可能性があります | `visibleFrame` をリアルタイムで参照し、画面境界へのクランプ処理を行っています |
| **アニメーション対抗の不完全さ** | macOS 側のスライドインアニメーションと位置設定が競合し、通知が一瞬ちらつく場合があります | 50ms × 10 回のリトライで上書きしていますが、完全には抑制できません |
| **非バナーウィンドウの誤判定** | サイズヒューリスティックに合致する通知センター以外のウィンドウ（例: 一部のウィジェット）が誤って移動される可能性があります | subrole による除外フィルタを併用しています |

### セキュリティ面のリスク

| リスク | 詳細 | 軽減策 |
|--------|------|--------|
| **広範なアクセシビリティ権限** | 本アプリに付与されるアクセシビリティ権限は、NotificationCenter だけでなく全プロセスのウィンドウ操作を可能にします。コードが改変された場合、任意のアプリの操作に悪用される可能性があります | コード上は `com.apple.notificationcenterui` のみを対象にしています。信頼できるソースからのみインストールしてください |
| **サンドボックス無効** | ファイルシステムやネットワークへのアクセスが制限されていません | 本アプリはネットワーク通信を一切行わず、ファイルアクセスは UserDefaults（設定保存）のみです |

### 本アプリが行わないこと

- 通知の配信そのものには一切干渉しません。アプリを終了すれば、通知は即座にデフォルト位置（右上）に戻ります
- システム設定やプロセスの永続的な変更は行いません
- ネットワーク通信や外部へのデータ送信は行いません
- 通知の内容を読み取ったり記録したりしません
