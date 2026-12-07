import Foundation
import SwiftData

@Model
final class WorkoutSession {
    var date: Date
    var bodyWeight: Double          // その日の体重(kg)
    var sets: [ExerciseSet]

    init(date: Date = .now, bodyWeight: Double, sets: [ExerciseSet] = []) {
        self.date = date
        self.bodyWeight = bodyWeight
        self.sets = sets
    }
}

struct ExerciseSet: Codable, Hashable {
    var weight: Double               // 挙上重量(kg)
    var reps: Int                    // 回数
    var rpe: Int?                    // 任意: 主観的運動強度(1-10)。v1では未使用
}
