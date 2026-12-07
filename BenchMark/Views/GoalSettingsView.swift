import SwiftUI
import SwiftData

/// 目標設定画面。目標重量・目標日はいつでも変更可能。
/// 保存すると SwiftData が変更を通知し、ホーム画面のスケジュールが自動再計算される。
struct GoalSettingsView: View {
    @Query private var goals: [Goal]
    @Query(sort: \WorkoutSession.date) private var sessions: [WorkoutSession]

    @State private var targetWeight: Double = 100
    @State private var targetDate: Date = .now
    @State private var loaded = false

    private var goal: Goal? { goals.first }

    private var currentOneRM: Double? {
        sessions.last.map { ScheduleCalculator.estimatedOneRM(for: $0) }
    }

    private var growthRate: Double? {
        ScheduleCalculator.weeklyGrowthRate(sessions: sessions)
    }

    /// 編集中の値でリアルタイムに再計算される必要ペース
    private var previewPace: Double? {
        guard let currentOneRM else { return nil }
        return ScheduleCalculator.requiredWeeklyPace(
            current: currentOneRM,
            targetWeight: targetWeight,
            targetDate: targetDate
        )
    }

    private var isPastDate: Bool { targetDate <= .now }

    private var isToughPace: Bool {
        guard let previewPace, let growthRate, growthRate > 0 else { return false }
        return previewPace > growthRate * 1.5
    }

    private var hasChanges: Bool {
        guard let goal else { return false }
        return goal.targetWeight != targetWeight
            || !Calendar.current.isDate(goal.targetDate, inSameDayAs: targetDate)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("目標") {
                    HStack {
                        Text("目標重量")
                        TextField("目標重量", value: $targetWeight, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("kg").foregroundStyle(.secondary)
                    }
                    DatePicker("目標日", selection: $targetDate, displayedComponents: .date)
                }

                if isPastDate {
                    Section {
                        Label("目標日が過去になっています。未来の日付を設定してください。",
                              systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                    }
                } else {
                    Section("必要ペース") {
                        if let previewPace {
                            if previewPace <= 0 {
                                Text("🎉 すでに目標を達成しています")
                            } else {
                                HStack {
                                    Text("週あたり")
                                    Spacer()
                                    Text(String(format: "%+.2f kg/週", previewPace)).bold()
                                }
                                if let growthRate {
                                    HStack {
                                        Text("実測ペース")
                                        Spacer()
                                        Text(String(format: "%+.2f kg/週", growthRate))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                if isToughPace {
                                    Label("かなり厳しいペースです",
                                          systemImage: "exclamationmark.triangle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                }
                            }
                        } else {
                            Text("記録が増えると必要ペースを表示できます")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let goal, !goal.history.isEmpty {
                    Section("目標変更履歴") {
                        ForEach(goal.history, id: \.changedAt) { change in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(change.changedAt.formatted(date: .abbreviated, time: .omitted) + " に変更")
                                    .font(.subheadline)
                                Text("旧目標日: " + change.previousDate.formatted(date: .abbreviated, time: .omitted))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Button("保存") { save() }
                    .disabled(!hasChanges || isPastDate || targetWeight <= 0)
            }
            .navigationTitle("目標設定")
            .onAppear {
                guard !loaded, let goal else { return }
                loaded = true
                targetWeight = goal.targetWeight
                targetDate = goal.targetDate
            }
        }
    }

    private func save() {
        guard let goal else { return }
        if !Calendar.current.isDate(goal.targetDate, inSameDayAs: targetDate) {
            goal.updateTargetDate(targetDate)
        }
        goal.targetWeight = targetWeight
    }
}
