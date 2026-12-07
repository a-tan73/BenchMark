import SwiftUI

/// 入力フォーム用の編集可能なセット。保存時に `ExerciseSet` へ変換する
struct EditableSet: Identifiable {
    let id = UUID()
    var weight: Double
    var reps: Int

    var exerciseSet: ExerciseSet {
        ExerciseSet(weight: weight, reps: reps, rpe: nil)
    }
}

struct SetEditorRow: View {
    @Binding var set: EditableSet

    var body: some View {
        HStack {
            TextField("重量", value: $set.weight, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
            Text("kg ×")
                .foregroundStyle(.secondary)
            TextField("回数", value: $set.reps, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 50)
            Text("回")
                .foregroundStyle(.secondary)
        }
    }
}

extension Double {
    /// 小数1桁の表示用文字列（例: "82.5"）
    var kgText: String {
        String(format: "%.1f", self)
    }
}
