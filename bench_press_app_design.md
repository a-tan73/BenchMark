# ベンチプレス100kg到達アプリ 設計書

## 1. 概要

ベンチプレス100kgを目標とするiOS向けトレーニング記録・進捗管理アプリ。
トレーニングごとに体重・挙上重量・回数を記録し、そこから現在の実力（推定1RM）を算出。
目標日までの必要ペースと、現在のペースでの到達予測日を計算・可視化する。

- プラットフォーム: iPhone（iOS 17+）
- 目標挙上重量: 100kg（変更可能）
- 目標日: いつでも変更可能。変更時はスケジュールを自動再計算する

## 2. データモデル

```swift
@Model
final class WorkoutSession {
    var date: Date
    var bodyWeight: Double          // その日の体重(kg)
    var sets: [ExerciseSet]
}

struct ExerciseSet: Codable {
    var weight: Double               // 挙上重量(kg)
    var reps: Int                    // 回数
    var rpe: Int?                    // 任意: 主観的運動強度(1-10)。v1では未使用でも良い
}

@Model
final class Goal {
    var targetWeight: Double         // 通常100kg固定だが変更可能
    var targetDate: Date
    var createdAt: Date
    var history: [GoalChange] = []   // 目標変更履歴（グラフの注釈用）

    func updateTargetDate(_ newDate: Date) {
        history.append(GoalChange(previousDate: targetDate, changedAt: .now))
        targetDate = newDate
    }
}

struct GoalChange: Codable {
    var previousDate: Date
    var changedAt: Date
}
```

### 設計上のポイント

- `RPE`はオプション項目。初期リリースでは非表示でもよいが、後で推定精度を上げるために予約しておく。
- `GoalChange`履歴は必須ではないが、進捗グラフ上に「目標変更」の縦線注釈を出せるようにするため保持しておく。

## 3. 計算ロジック

計算は ViewModel に直接書かず、**独立した純粋関数群**として実装する。テストしやすく、目標日変更時の再計算パスを一本化できる。

```swift
enum OneRMFormula {
    case epley
    case brzycki

    func estimate(weight: Double, reps: Int) -> Double {
        switch self {
        case .epley:   return weight * (1 + Double(reps) / 30)
        case .brzycki: return weight * 36 / (37 - Double(reps))
        }
    }
}

struct ScheduleCalculator {

    /// セッション内の最大推定1RM
    static func estimatedOneRM(
        for session: WorkoutSession,
        formula: OneRMFormula = .epley
    ) -> Double {
        session.sets
            .map { formula.estimate(weight: $0.weight, reps: $0.reps) }
            .max() ?? 0
    }

    /// 直近N件のセッションから週次成長率(kg/week)を線形回帰で算出
    static func weeklyGrowthRate(
        sessions: [WorkoutSession],
        window: Int = 6
    ) -> Double? {
        let recent = sessions.suffix(window)
        guard recent.count >= 2 else { return nil } // データ不足
        let points = recent.map { session in
            (
                x: session.date.timeIntervalSince(recent.first!.date) / 604_800, // 週単位
                y: estimatedOneRM(for: session)
            )
        }
        return linearRegressionSlope(points)
    }

    /// 目標日までに必要な週次ペース(kg/week)
    static func requiredWeeklyPace(current: Double, goal: Goal) -> Double? {
        let weeksLeft = goal.targetDate.timeIntervalSinceNow / 604_800
        guard weeksLeft > 0 else { return nil } // 目標日が過去
        return (goal.targetWeight - current) / weeksLeft
    }

    /// 現在の成長率が続いた場合の到達予測日
    static func projectedDate(
        current: Double,
        target: Double,
        growthRate: Double
    ) -> Date? {
        guard growthRate > 0 else { return nil } // 停滞・後退中は予測不可
        let weeksNeeded = (target - current) / growthRate
        return Calendar.current.date(
            byAdding: .day,
            value: Int(weeksNeeded * 7),
            to: .now
        )
    }
}
```

## 4. 目標日変更時の自動再計算

スケジュールは保存された値ではなく、**常に現在のデータから計算する派生値**として扱う。
「更新」処理を別途実装する必要はない。

1. 目標日編集画面で `Goal.updateTargetDate()` を呼び保存
2. SwiftDataが変更を検知し、`@Query` で監視しているビューに通知
3. ビューが再描画され、その中の派生プロパティが新しい `targetDate` を使って
   `ScheduleCalculator` を再実行し、UIに即時反映される

この設計により、目標日をどのタイミングで何度変更しても、常に最新の入力データと目標に基づいたスケジュールが表示される。

## 5. エッジケースの扱い

計算結果ではなく「状態」として扱い、誤った数値を見せないようにする。

| 状況 | 挙動 |
|---|---|
| セッションが2件未満 | 「データが不足しています。あと◯回記録すると予測できます」と表示し、予測・グラフは非表示 |
| 週次成長率が0以下（伸び悩み・後退） | 到達予測日は出さず「現在のペースでは予測できません」と表示 |
| 目標日が過去 | 編集画面で警告を出し、必要ペースの計算はスキップ |
| 必要ペースが実測ペースより極端に高い | 数値自体は表示するが「かなり厳しいペースです」の警告バッジを添える |

## 6. 画面構成

1. **オンボーディング / 初回測定**
   - 現在の実力が未計測のユーザー向け
   - 無理に1RMを試技させず、今組める重量×回数を1〜2セット入力してもらい初期の推定1RMを算出
2. **ホーム画面**
   - 現在の推定1RM
   - 100kgまでの残り
   - 到達予測日（計算可能な場合）
   - 進捗グラフ（実測トレンド線＋目標逆算の理想ペース線を重ねて表示）
3. **記録入力画面**
   - その日の体重
   - セット追加式で重量・回数を入力
4. **履歴画面**
   - 過去のセッション一覧・編集
5. **目標設定画面**
   - 目標重量・目標日の編集（いつでも変更可）
   - 変更すると即座に必要ペースが再計算されて表示される
   - 目標日が過去、またはペースが厳しい場合は警告表示

## 7. 技術スタック（想定）

- SwiftUI
- SwiftData（永続化。`@Query` によるリアクティブな変更検知を活用）
- Swift Charts（進捗グラフ表示）
- 計算ロジックはUIから独立したモジュールとして分離し、単体テスト可能にする

## 8. 前提として確認済みの事項

- 現在のベンチプレス実力: 未計測 → オンボーディングで初回測定を行う
- トレーニング頻度: 週2回 → 週次成長率の算出には直近4〜6セッション（約3週分）の移動平均・回帰を使い、データ不足によるノイズを抑える
- 1RM推定式: Epley式をデフォルト採用。`OneRMFormula` として関数を分離しているため、後からBrzycki式への切り替え・比較表示も追加可能

## 9. 未確定・今後検討する項目

- 目標変更履歴（`GoalChange`）をグラフ上にどう可視化するか（v1では省略可）
- RPE入力をUIに含めるかどうか
- 体重変動を推定1RMの正規化（相対的な強さ）にどう活用するか
