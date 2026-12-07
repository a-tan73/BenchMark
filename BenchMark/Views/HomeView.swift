import SwiftUI
import SwiftData
import Charts

/// ホーム画面。スケジュールは保存値ではなく、常に現在のデータから計算する派生値。
/// `@Query` が変更を検知するとビューが再描画され、以下の computed property が
/// `ScheduleCalculator` を再実行して即時反映される。
struct HomeView: View {
    @Query(sort: \WorkoutSession.date) private var sessions: [WorkoutSession]
    @Query private var goals: [Goal]
    @State private var showingEntry = false

    private var goal: Goal? { goals.first }

    private var currentOneRM: Double? {
        sessions.last.map { ScheduleCalculator.estimatedOneRM(for: $0) }
    }

    private var growthRate: Double? {
        ScheduleCalculator.weeklyGrowthRate(sessions: sessions)
    }

    private var requiredPace: Double? {
        guard let goal, let currentOneRM else { return nil }
        return ScheduleCalculator.requiredWeeklyPace(
            current: currentOneRM,
            targetWeight: goal.targetWeight,
            targetDate: goal.targetDate
        )
    }

    private var projectedDate: Date? {
        guard let goal, let currentOneRM, let growthRate else { return nil }
        return ScheduleCalculator.projectedDate(
            current: currentOneRM,
            target: goal.targetWeight,
            growthRate: growthRate
        )
    }

    private var isToughPace: Bool {
        guard let requiredPace, let growthRate, growthRate > 0 else { return false }
        return requiredPace > growthRate * 1.5
    }

    /// 次回セッションの目標推定1RM。達成済みなら現状維持
    private var nextTargetOneRM: Double? {
        guard let currentOneRM, let goal else { return nil }
        if currentOneRM >= goal.targetWeight { return currentOneRM }
        return WorkoutPlanner.nextTargetOneRM(
            current: currentOneRM,
            requiredWeeklyPace: requiredPace,
            actualWeeklyGrowth: growthRate
        )
    }

    /// 前回セッションのトップセット（最も推定1RMが高いセット）
    private var lastTopSet: ExerciseSet? {
        sessions.last?.sets.max {
            OneRMFormula.epley.estimate(weight: $0.weight, reps: $0.reps)
                < OneRMFormula.epley.estimate(weight: $1.weight, reps: $1.reps)
        }
    }

    /// 提案する回数の選択肢。前回のトップセットの回数を必ず含める
    private var repsOptions: [Int] {
        var options: Set<Int> = [3, 5, 8]
        if let reps = lastTopSet?.reps, reps > 0 {
            options.insert(reps)
        }
        return options.sorted()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    summaryCard
                    nextWorkoutCard
                    predictionCard
                    if sessions.count >= 2 {
                        chartCard
                    }
                }
                .padding()
            }
            .navigationTitle("BenchMark")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingEntry = true
                    } label: {
                        Label("記録を追加", systemImage: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showingEntry) {
                WorkoutEntryView(session: nil)
            }
        }
    }

    // MARK: - 現在の実力

    private var summaryCard: some View {
        GroupBox {
            VStack(spacing: 8) {
                Text("現在の推定1RM")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(currentOneRM.map { "\($0.kgText) kg" } ?? "—")
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                if let goal, let currentOneRM {
                    let remaining = goal.targetWeight - currentOneRM
                    if remaining > 0 {
                        Text("目標 \(goal.targetWeight.kgText) kg まで あと \(remaining.kgText) kg")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("🎉 目標 \(goal.targetWeight.kgText) kg 達成！")
                            .font(.subheadline.bold())
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - 次回の目標

    @ViewBuilder
    private var nextWorkoutCard: some View {
        if let currentOneRM, let nextTargetOneRM {
            let gain = nextTargetOneRM - currentOneRM
            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    Label("次回のトレーニング目標", systemImage: "figure.strengthtraining.traditional")
                        .font(.headline)
                    if gain > 0 {
                        infoRow("目標推定1RM",
                                "\(nextTargetOneRM.kgText) kg（+\(gain.kgText) kg）")
                    } else {
                        Text("目標を達成済みです。現在の水準を維持しましょう。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Divider()
                    ForEach(WorkoutPlanner.suggestions(targetOneRM: nextTargetOneRM,
                                                       repsOptions: repsOptions)) { suggestion in
                        HStack {
                            Text("\(suggestion.reps)回で組むなら")
                                .foregroundStyle(.secondary)
                            if suggestion.reps == lastTopSet?.reps {
                                Text("前回と同じ回数")
                                    .font(.caption2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.blue.opacity(0.15), in: Capsule())
                                    .foregroundStyle(.blue)
                            }
                            Spacer()
                            Text("\(suggestion.weight.kgText) kg")
                                .bold()
                        }
                        .font(.subheadline)
                    }
                    if let lastTopSet {
                        Text("前回のトップセット: \(lastTopSet.weight.kgText)kg×\(lastTopSet.reps)回")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text("必要ペースを週\(Int(WorkoutPlanner.defaultSessionsPerWeek))回のトレーニングに割り振った目安です。重量は\(WorkoutPlanner.plateIncrement.kgText)kg刻みに丸めています。")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - 予測・ペース

    private var predictionCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                if sessions.count < 2 {
                    Label("データが不足しています。あと\(2 - sessions.count)回記録すると予測できます。",
                          systemImage: "info.circle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    if let projectedDate {
                        infoRow("到達予測日", projectedDate.formatted(date: .long, time: .omitted))
                    } else {
                        Label("現在のペースでは予測できません（停滞・後退中）",
                              systemImage: "exclamationmark.circle")
                            .font(.subheadline)
                            .foregroundStyle(.orange)
                    }
                    if let growthRate {
                        infoRow("実測ペース", String(format: "%+.2f kg/週", growthRate))
                    }
                    if let goal, goal.targetDate <= .now {
                        Label("目標日が過去です。目標設定から変更してください。",
                              systemImage: "calendar.badge.exclamationmark")
                            .font(.subheadline)
                            .foregroundStyle(.red)
                    } else if let requiredPace {
                        infoRow("必要ペース", String(format: "%+.2f kg/週", requiredPace))
                        if isToughPace {
                            Label("かなり厳しいペースです", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).bold()
        }
        .font(.subheadline)
    }

    // MARK: - 進捗グラフ

    private struct ChartPoint: Identifiable {
        let date: Date
        let oneRM: Double
        var id: Date { date }
    }

    private var actualPoints: [ChartPoint] {
        sessions.map {
            ChartPoint(date: $0.date, oneRM: ScheduleCalculator.estimatedOneRM(for: $0))
        }
    }

    private var yDomain: ClosedRange<Double> {
        let ys = actualPoints.map(\.oneRM) + [goal?.targetWeight ?? 100]
        let minY = (ys.min() ?? 0) - 5
        let maxY = (ys.max() ?? 100) + 5
        return minY...maxY
    }

    /// グラフ範囲内で起きた目標変更（縦線注釈用）
    private var goalChangeMarks: [Date] {
        guard let goal, let first = sessions.first else { return [] }
        return goal.history.map(\.changedAt).filter { $0 >= first.date }
    }

    private var chartCard: some View {
        GroupBox("進捗グラフ") {
            Chart {
                // 実測トレンド線
                ForEach(actualPoints) { point in
                    LineMark(
                        x: .value("日付", point.date),
                        y: .value("推定1RM", point.oneRM),
                        series: .value("系列", "実測")
                    )
                    .foregroundStyle(.blue)
                    PointMark(
                        x: .value("日付", point.date),
                        y: .value("推定1RM", point.oneRM)
                    )
                    .foregroundStyle(.blue)
                }
                // 目標から逆算した理想ペース線
                if let goal, let last = actualPoints.last, goal.targetDate > last.date {
                    LineMark(
                        x: .value("日付", last.date),
                        y: .value("推定1RM", last.oneRM),
                        series: .value("系列", "理想ペース")
                    )
                    .foregroundStyle(.green)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    LineMark(
                        x: .value("日付", goal.targetDate),
                        y: .value("推定1RM", goal.targetWeight),
                        series: .value("系列", "理想ペース")
                    )
                    .foregroundStyle(.green)
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                }
                // 目標重量の水平線
                if let goal {
                    RuleMark(y: .value("目標", goal.targetWeight))
                        .foregroundStyle(.gray.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                }
                // 目標変更の縦線注釈
                ForEach(goalChangeMarks, id: \.self) { changedAt in
                    RuleMark(x: .value("目標変更", changedAt))
                        .foregroundStyle(.orange.opacity(0.5))
                        .annotation(position: .top, alignment: .leading) {
                            Text("目標変更")
                                .font(.caption2)
                                .foregroundStyle(.orange)
                        }
                }
            }
            .chartYScale(domain: yDomain)
            .frame(height: 260)
        }
    }
}
