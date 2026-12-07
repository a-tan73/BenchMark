import Foundation

enum OneRMFormula {
    case epley
    case brzycki

    func estimate(weight: Double, reps: Int) -> Double {
        guard weight > 0, reps > 0 else { return 0 }
        switch self {
        case .epley:
            return weight * (1 + Double(reps) / 30)
        case .brzycki:
            // 37回以上は式が破綻する（分母が0以下）
            guard reps < 37 else { return 0 }
            return weight * 36 / (37 - Double(reps))
        }
    }
}
