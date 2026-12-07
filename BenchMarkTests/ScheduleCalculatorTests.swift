import Testing
import Foundation
@testable import BenchMark

struct OneRMFormulaTests {

    @Test func epley式() {
        // 80kg×5回 → 80 × (1 + 5/30) = 93.33
        #expect(abs(OneRMFormula.epley.estimate(weight: 80, reps: 5) - 93.333) < 0.01)
    }

    @Test func brzycki式() {
        // 80kg×5回 → 80 × 36 / 32 = 90.0
        #expect(abs(OneRMFormula.brzycki.estimate(weight: 80, reps: 5) - 90.0) < 0.01)
    }

    @Test func 不正な入力は0を返す() {
        #expect(OneRMFormula.epley.estimate(weight: 80, reps: 0) == 0)
        #expect(OneRMFormula.epley.estimate(weight: 0, reps: 5) == 0)
        #expect(OneRMFormula.brzycki.estimate(weight: 80, reps: 40) == 0)
    }
}

struct ScheduleCalculatorTests {

    /// テスト用の固定基準日（2023-11-14頃）から日数オフセットで日付を作る
    private func day(_ offset: Int) -> Date {
        Date(timeIntervalSince1970: 1_700_000_000).addingTimeInterval(Double(offset) * 86_400)
    }

    @Test func セット内の最大推定1RMを採用する() {
        let sets = [
            ExerciseSet(weight: 60, reps: 10, rpe: nil), // → 80.0
            ExerciseSet(weight: 80, reps: 3, rpe: nil),  // → 88.0
        ]
        #expect(abs(ScheduleCalculator.estimatedOneRM(sets: sets) - 88.0) < 0.01)
    }

    @Test func セットが空なら0() {
        #expect(ScheduleCalculator.estimatedOneRM(sets: []) == 0)
    }

    @Test func 週次成長率_線形データ() {
        // 週+2kgずつ伸びるデータ → 傾き2.0
        let points: [(date: Date, oneRM: Double)] = (0..<6).map { i in
            (date: day(i * 7), oneRM: 80 + Double(i) * 2)
        }
        let rate = ScheduleCalculator.weeklyGrowthRate(points: points)
        #expect(rate != nil && abs(rate! - 2.0) < 0.001)
    }

    @Test func 週次成長率_データ不足でnil() {
        #expect(ScheduleCalculator.weeklyGrowthRate(points: []) == nil)
        #expect(ScheduleCalculator.weeklyGrowthRate(points: [(date: day(0), oneRM: 80)]) == nil)
    }

    @Test func 週次成長率_直近windowのみ使う() {
        // 古い10件は横ばい、直近6件は+3kg/週 → 直近だけ見て3.0
        var points: [(date: Date, oneRM: Double)] = (0..<10).map { i in
            (date: day(i * 7), oneRM: 70.0)
        }
        let recent: [(date: Date, oneRM: Double)] = (0..<6).map { i in
            (date: day((10 + i) * 7), oneRM: 80 + Double(i) * 3)
        }
        points.append(contentsOf: recent)
        let rate = ScheduleCalculator.weeklyGrowthRate(points: points)
        #expect(rate != nil && abs(rate! - 3.0) < 0.001)
    }

    @Test func 週次成長率_全点同日ならnil() {
        let points = [(date: day(0), oneRM: 80.0), (date: day(0), oneRM: 82.0)]
        #expect(ScheduleCalculator.weeklyGrowthRate(points: points) == nil)
    }

    @Test func 必要ペース() {
        // 残り10kgを5週間で → 2.0 kg/週
        let pace = ScheduleCalculator.requiredWeeklyPace(
            current: 90, targetWeight: 100, targetDate: day(35), now: day(0)
        )
        #expect(pace != nil && abs(pace! - 2.0) < 0.001)
    }

    @Test func 必要ペース_目標日が過去ならnil() {
        let pace = ScheduleCalculator.requiredWeeklyPace(
            current: 90, targetWeight: 100, targetDate: day(-1), now: day(0)
        )
        #expect(pace == nil)
    }

    @Test func 到達予測日_成長中() {
        // 残り10kgを週2kgペース → 5週間 = 35日後
        let now = day(0)
        let projected = ScheduleCalculator.projectedDate(
            current: 90, target: 100, growthRate: 2, from: now
        )
        let expected = Calendar.current.date(byAdding: .day, value: 35, to: now)
        #expect(projected == expected)
    }

    @Test func 到達予測日_停滞中はnil() {
        #expect(ScheduleCalculator.projectedDate(current: 90, target: 100, growthRate: 0) == nil)
        #expect(ScheduleCalculator.projectedDate(current: 90, target: 100, growthRate: -1) == nil)
    }

    @Test func 到達予測日_達成済みなら現在日() {
        let now = day(0)
        #expect(ScheduleCalculator.projectedDate(current: 100, target: 100, growthRate: 2, from: now) == now)
    }
}
