# BenchMark — ベンチプレス100kg到達アプリ

[bench_press_app_design.md](bench_press_app_design.md) の設計書に基づく iOS アプリ（iPhone / iOS 17+）。

トレーニングごとに体重・挙上重量・回数を記録し、推定1RM（Epley式）を算出。
目標日までの必要ペースと、現在の成長率での到達予測日を計算・可視化する。

## 技術スタック

- SwiftUI / SwiftData（`@Query` によるリアクティブな再計算）
- Swift Charts（進捗グラフ）
- 計算ロジックは `ScheduleCalculator` / `OneRMFormula` としてUIから分離（単体テスト付き）

## 構成

```
BenchMark/
├── BenchMarkApp.swift        # エントリポイント（ModelContainer設定）
├── Models/
│   ├── WorkoutSession.swift      # セッション（体重・セット）
│   └── Goal.swift                # 目標（重量・目標日・変更履歴）
├── Logic/
│   ├── OneRMFormula.swift        # Epley / Brzycki 1RM推定式
│   ├── ScheduleCalculator.swift  # 成長率(線形回帰)・必要ペース・到達予測
│   └── WorkoutPlanner.swift      # 次回の目標1RM・回数別の推奨重量（式の逆算＋2.5kg丸め）
└── Views/
    ├── RootView.swift            # オンボーディング分岐 + TabView
    ├── OnboardingView.swift      # 初回測定
    ├── HomeView.swift            # 推定1RM・予測・進捗グラフ
    ├── WorkoutEntryView.swift    # 記録入力（新規・編集共用）
    ├── HistoryView.swift         # 履歴一覧・削除・編集
    ├── GoalSettingsView.swift    # 目標編集（保存で自動再計算）
    └── SetEditor.swift           # セット入力の共通部品

BenchMarkTests/
├── ScheduleCalculatorTests.swift # 計算ロジックの単体テスト（Swift Testing）
└── WorkoutPlannerTests.swift     # 次回目標・逆算・丸めのテスト
```

## ビルド・実行

初回のみ Xcode のライセンス同意が必要:

```sh
sudo xcodebuild -license accept
```

その後、`BenchMark.xcodeproj` を Xcode で開いてシミュレータで実行するか:

```sh
xcodebuild -project BenchMark.xcodeproj -scheme BenchMark \
  -destination 'platform=iOS Simulator,name=iPhone 17' build

# 単体テスト
xcodebuild -project BenchMark.xcodeproj -scheme BenchMark \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```

## 設計書からの主な補足

- `requiredWeeklyPace` は `Goal` ではなく値（目標重量・目標日）を受け取る形にし、ロジック層を SwiftData 非依存・テスト可能にした
- `projectedDate` は達成済み（current ≥ target）の場合に現在日を返す
- Brzycki式は reps ≥ 37 で分母が0以下になるため 0 を返すガードを追加
- 「かなり厳しいペース」判定は必要ペースが実測ペースの1.5倍超の場合
- 目標変更履歴（`GoalChange`）はグラフ上に縦線注釈として表示済み（設計書 §9 の検討項目）

## 設計書にない追加機能

**次回のトレーニング目標（ホーム画面）** — 「次回どれくらい持ち上げればよいか」を具体的に提示する。
必要ペースを週2回のトレーニング（設計書§8の前提）に割り振って次回の目標推定1RMを算出し、
1RM式を逆算して「3回なら◯kg / 5回なら◯kg / 8回なら◯kg」と2.5kgプレート刻みで表示する。

- 1セッションあたりの増分は +2.5kg を上限とし、目標日が近くても非現実的な提案はしない
- ペースが負（予定より先行）なら現状維持を提案
- 記録入力画面は前回のセット内容をプリセットするので、前回からの変化分だけ直せばよい
