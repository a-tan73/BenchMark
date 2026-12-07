import Testing
import Foundation
@testable import BenchMark

struct WorkoutPlannerTests {

    @Test func 次回目標_必要ペースを週2回に割り振る() {
        // 週+2.0kg必要 → 1回あたり+1.0kg
        let next = WorkoutPlanner.nextTargetOneRM(
            current: 80, requiredWeeklyPace: 2.0, actualWeeklyGrowth: nil
        )
        #expect(abs(next - 81.0) < 0.001)
    }

    @Test func 次回目標_非現実的なペースは上限で頭打ち() {
        // 週+10kg必要でも1回あたり+2.5kgまで
        let next = WorkoutPlanner.nextTargetOneRM(
            current: 80, requiredWeeklyPace: 10.0, actualWeeklyGrowth: nil
        )
        #expect(abs(next - 82.5) < 0.001)
    }

    @Test func 次回目標_ペースが負なら現状維持() {
        // 予定より進んでいる場合は無理に増やさない
        let next = WorkoutPlanner.nextTargetOneRM(
            current: 80, requiredWeeklyPace: -1.0, actualWeeklyGrowth: nil
        )
        #expect(abs(next - 80.0) < 0.001)
    }

    @Test func 次回目標_必要ペースがなければ実測ペースを使う() {
        let next = WorkoutPlanner.nextTargetOneRM(
            current: 80, requiredWeeklyPace: nil, actualWeeklyGrowth: 3.0
        )
        #expect(abs(next - 81.5) < 0.001)
    }

    @Test func 次回目標_情報がなければ既定値() {
        // 既定の週+2.5kg → 1回あたり+1.25kg
        let next = WorkoutPlanner.nextTargetOneRM(
            current: 80, requiredWeeklyPace: nil, actualWeeklyGrowth: nil
        )
        #expect(abs(next - 81.25) < 0.001)
    }

    @Test func 逆算_Epley式の往復が一致する() {
        // 80kg×5回 → 1RM 93.33 → 5回に逆算すると80kgに戻る
        let oneRM = OneRMFormula.epley.estimate(weight: 80, reps: 5)
        let weight = WorkoutPlanner.weight(forOneRM: oneRM, reps: 5)
        #expect(abs(weight - 80.0) < 0.001)
    }

    @Test func 逆算_Brzycki式の往復が一致する() {
        let oneRM = OneRMFormula.brzycki.estimate(weight: 80, reps: 5)
        let weight = WorkoutPlanner.weight(forOneRM: oneRM, reps: 5, formula: .brzycki)
        #expect(abs(weight - 80.0) < 0.001)
    }

    @Test func プレート丸め() {
        #expect(WorkoutPlanner.roundedToPlate(72.1) == 72.5)
        #expect(WorkoutPlanner.roundedToPlate(71.2) == 70.0)
        #expect(WorkoutPlanner.roundedToPlate(75.0) == 75.0)
    }

    @Test func 回数別の提案() {
        // 目標1RM 84.0 → 5回なら 84/(1+5/30)=72.0 → 72.5に丸め
        let suggestions = WorkoutPlanner.suggestions(targetOneRM: 84.0, repsOptions: [3, 5, 8])
        #expect(suggestions.count == 3)
        let five = suggestions.first { $0.reps == 5 }
        #expect(five != nil && five!.weight == 72.5)
        // 回数が多いほど重量は軽い
        #expect(suggestions[0].weight >= suggestions[1].weight)
        #expect(suggestions[1].weight >= suggestions[2].weight)
    }
}
