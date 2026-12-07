import Foundation

/// 進捗スケジュールの計算をまとめた純粋関数群。
/// ViewModelやViewから独立させることで単体テストしやすくし、
/// 目標日変更時の再計算パスを一本化している。
enum ScheduleCalculator {

    static let secondsPerWeek: Double = 604_800

    // MARK: - 推定1RM

    /// セッション内の最大推定1RM
    static func estimatedOneRM(
        for session: WorkoutSession,
        formula: OneRMFormula = .epley
    ) -> Double {
        estimatedOneRM(sets: session.sets, formula: formula)
    }

    static func estimatedOneRM(
        sets: [ExerciseSet],
        formula: OneRMFormula = .epley
    ) -> Double {
        sets
            .map { formula.estimate(weight: $0.weight, reps: $0.reps) }
            .max() ?? 0
    }

    // MARK: - 週次成長率

    /// 直近N件のセッションから週次成長率(kg/week)を線形回帰で算出
    static func weeklyGrowthRate(
        sessions: [WorkoutSession],
        window: Int = 6,
        formula: OneRMFormula = .epley
    ) -> Double? {
        let points = sessions
            .sorted { $0.date < $1.date }
            .map { (date: $0.date, oneRM: estimatedOneRM(for: $0, formula: formula)) }
        return weeklyGrowthRate(points: points, window: window)
    }

    static func weeklyGrowthRate(
        points: [(date: Date, oneRM: Double)],
        window: Int = 6
    ) -> Double? {
        let recent = points.suffix(window)
        guard recent.count >= 2, let first = recent.first else { return nil } // データ不足
        let xy = recent.map { point in
            (
                x: point.date.timeIntervalSince(first.date) / secondsPerWeek, // 週単位
                y: point.oneRM
            )
        }
        return linearRegressionSlope(xy)
    }

    // MARK: - 必要ペース / 到達予測

    /// 目標日までに必要な週次ペース(kg/week)。目標日が過去ならnil
    static func requiredWeeklyPace(
        current: Double,
        targetWeight: Double,
        targetDate: Date,
        now: Date = .now
    ) -> Double? {
        let weeksLeft = targetDate.timeIntervalSince(now) / secondsPerWeek
        guard weeksLeft > 0 else { return nil } // 目標日が過去
        return (targetWeight - current) / weeksLeft
    }

    /// 現在の成長率が続いた場合の到達予測日。停滞・後退中(growthRate <= 0)はnil
    static func projectedDate(
        current: Double,
        target: Double,
        growthRate: Double,
        from now: Date = .now
    ) -> Date? {
        guard current < target else { return now } // すでに達成
        guard growthRate > 0 else { return nil }   // 停滞・後退中は予測不可
        let weeksNeeded = (target - current) / growthRate
        return Calendar.current.date(
            byAdding: .day,
            value: Int((weeksNeeded * 7).rounded()),
            to: now
        )
    }

    // MARK: - 線形回帰

    static func linearRegressionSlope(_ points: [(x: Double, y: Double)]) -> Double? {
        guard points.count >= 2 else { return nil }
        let n = Double(points.count)
        let sumX = points.reduce(0) { $0 + $1.x }
        let sumY = points.reduce(0) { $0 + $1.y }
        let sumXY = points.reduce(0) { $0 + $1.x * $1.y }
        let sumXX = points.reduce(0) { $0 + $1.x * $1.x }
        let denominator = n * sumXX - sumX * sumX
        guard abs(denominator) > .ulpOfOne else { return nil } // 全点が同日など
        return (n * sumXY - sumX * sumY) / denominator
    }
}
