import Foundation

struct SetSuggestion: Identifiable, Hashable {
    var reps: Int
    var weight: Double
    var id: Int { reps }
}

/// 「次回どれくらい持ち上げればよいか」を具体的な重量×回数に落とし込む計算群。
/// ScheduleCalculator と同じくUI非依存の純粋関数として実装する。
enum WorkoutPlanner {

    /// トレーニング頻度の前提（設計書§8: 週2回）
    static let defaultSessionsPerWeek: Double = 2
    /// プレートの最小刻み
    static let plateIncrement: Double = 2.5
    /// 1セッションで積み上げる推定1RMの上限。
    /// 目標日が近く必要ペースが非現実的でも、提案自体は現実的な範囲に収める
    static let maxPerSessionGain: Double = 2.5
    /// ペース情報がないときの既定の週次成長（初心者の線形成長を想定）
    static let defaultWeeklyGain: Double = 2.5

    /// 次回セッションの目標推定1RM。
    /// 必要ペース → 実測ペース → 既定値 の順で採用し、1回あたりの積み上げ幅に換算する
    static func nextTargetOneRM(
        current: Double,
        requiredWeeklyPace: Double?,
        actualWeeklyGrowth: Double?,
        sessionsPerWeek: Double = defaultSessionsPerWeek
    ) -> Double {
        let weeklyPace = requiredWeeklyPace ?? actualWeeklyGrowth ?? defaultWeeklyGain
        let perSession = min(max(weeklyPace / sessionsPerWeek, 0), maxPerSessionGain)
        return current + perSession
    }

    /// 1RM推定式の逆算: 目標1RMを狙うために、指定回数で挙げるべき重量
    static func weight(
        forOneRM oneRM: Double,
        reps: Int,
        formula: OneRMFormula = .epley
    ) -> Double {
        guard oneRM > 0, reps > 0 else { return 0 }
        switch formula {
        case .epley:
            return oneRM / (1 + Double(reps) / 30)
        case .brzycki:
            guard reps < 37 else { return 0 }
            return oneRM * (37 - Double(reps)) / 36
        }
    }

    /// プレートで組める重量に丸める（2.5kg刻み）
    static func roundedToPlate(_ weight: Double, increment: Double = plateIncrement) -> Double {
        guard increment > 0 else { return weight }
        return (weight / increment).rounded() * increment
    }

    /// 回数の選択肢ごとの推奨重量
    static func suggestions(
        targetOneRM: Double,
        repsOptions: [Int] = [3, 5, 8],
        formula: OneRMFormula = .epley
    ) -> [SetSuggestion] {
        repsOptions.map {
            SetSuggestion(
                reps: $0,
                weight: roundedToPlate(weight(forOneRM: targetOneRM, reps: $0, formula: formula))
            )
        }
    }
}
