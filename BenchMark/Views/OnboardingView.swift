import SwiftUI
import SwiftData

/// 初回起動時のオンボーディング / 初回測定画面。
/// 無理に1RMを試技させず、今組める重量×回数から初期の推定1RMを算出する。
struct OnboardingView: View {
    @Environment(\.modelContext) private var context

    @State private var bodyWeight: Double = 65
    @State private var sets: [EditableSet] = [EditableSet(weight: 40, reps: 5)]
    @State private var targetWeight: Double = 100
    @State private var targetDate: Date =
        Calendar.current.date(byAdding: .month, value: 6, to: .now) ?? .now

    private var estimatedOneRM: Double {
        ScheduleCalculator.estimatedOneRM(sets: sets.map(\.exerciseSet))
    }

    private var canStart: Bool {
        bodyWeight > 0
            && targetWeight > 0
            && sets.contains { $0.weight > 0 && $0.reps > 0 }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("無理に1RMを試す必要はありません。今組める重量と回数を1〜2セット入力すると、推定1RMを計算して出発点にします。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("今日の体重") {
                    HStack {
                        TextField("体重", value: $bodyWeight, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("kg").foregroundStyle(.secondary)
                    }
                }
                Section("今組める重量 × 回数") {
                    ForEach($sets) { $set in
                        SetEditorRow(set: $set)
                    }
                    if sets.count < 2 {
                        Button("セットを追加") {
                            sets.append(EditableSet(weight: sets.last?.weight ?? 40, reps: 5))
                        }
                    }
                }
                Section("目標") {
                    HStack {
                        Text("目標重量")
                        TextField("目標重量", value: $targetWeight, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("kg").foregroundStyle(.secondary)
                    }
                    DatePicker("目標日", selection: $targetDate, in: Date.now..., displayedComponents: .date)
                }
                if estimatedOneRM > 0 {
                    Section("現在の推定1RM") {
                        Text("\(estimatedOneRM.kgText) kg")
                            .font(.title2.bold())
                    }
                }
                Button("この内容で始める") {
                    start()
                }
                .disabled(!canStart)
            }
            .navigationTitle("初回測定")
        }
    }

    private func start() {
        let validSets = sets
            .filter { $0.weight > 0 && $0.reps > 0 }
            .map(\.exerciseSet)
        context.insert(WorkoutSession(date: .now, bodyWeight: bodyWeight, sets: validSets))
        context.insert(Goal(targetWeight: targetWeight, targetDate: targetDate))
    }
}
