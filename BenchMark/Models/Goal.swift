import Foundation
import SwiftData

@Model
final class Goal {
    var targetWeight: Double         // 通常100kgだが変更可能
    var targetDate: Date
    var createdAt: Date
    var history: [GoalChange] = []   // 目標変更履歴（グラフの注釈用）

    init(targetWeight: Double = 100, targetDate: Date, createdAt: Date = .now) {
        self.targetWeight = targetWeight
        self.targetDate = targetDate
        self.createdAt = createdAt
    }

    func updateTargetDate(_ newDate: Date) {
        history.append(GoalChange(previousDate: targetDate, changedAt: .now))
        targetDate = newDate
    }
}

struct GoalChange: Codable, Hashable {
    var previousDate: Date
    var changedAt: Date
}
