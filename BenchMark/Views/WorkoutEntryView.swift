import SwiftUI
import SwiftData

/// 記録入力画面。`session` が nil なら新規追加、非 nil なら編集
struct WorkoutEntryView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WorkoutSession.date, order: .reverse) private var allSessions: [WorkoutSession]

    let session: WorkoutSession?

    @State private var date: Date = .now
    @State private var bodyWeight: Double = 65
    @State private var sets: [EditableSet] = [EditableSet(weight: 40, reps: 5)]
    @State private var loaded = false

    private var canSave: Bool {
        bodyWeight > 0 && sets.contains { $0.weight > 0 && $0.reps > 0 }
    }

    private var estimatedOneRM: Double {
        ScheduleCalculator.estimatedOneRM(sets: sets.map(\.exerciseSet))
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("日付", selection: $date, displayedComponents: .date)
                Section("体重") {
                    HStack {
                        TextField("体重", value: $bodyWeight, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text("kg").foregroundStyle(.secondary)
                    }
                }
                Section("セット") {
                    ForEach($sets) { $set in
                        SetEditorRow(set: $set)
                    }
                    .onDelete { sets.remove(atOffsets: $0) }
                    Button("セットを追加") {
                        sets.append(EditableSet(
                            weight: sets.last?.weight ?? 40,
                            reps: sets.last?.reps ?? 5
                        ))
                    }
                }
                if estimatedOneRM > 0 {
                    Section("このセッションの推定1RM") {
                        Text("\(estimatedOneRM.kgText) kg")
                            .font(.headline)
                    }
                }
            }
            .navigationTitle(session == nil ? "記録を追加" : "記録を編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(!canSave)
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let session {
                    // 編集: 既存セッションの内容を読み込む
                    date = session.date
                    bodyWeight = session.bodyWeight
                    sets = session.sets.map { EditableSet(weight: $0.weight, reps: $0.reps) }
                } else if let last = allSessions.first {
                    // 新規: 前回の内容をプリセットして「前回からどう変えるか」を入力しやすくする
                    bodyWeight = last.bodyWeight
                    sets = last.sets.map { EditableSet(weight: $0.weight, reps: $0.reps) }
                }
            }
        }
    }

    private func save() {
        let validSets = sets
            .filter { $0.weight > 0 && $0.reps > 0 }
            .map(\.exerciseSet)
        if let session {
            session.date = date
            session.bodyWeight = bodyWeight
            session.sets = validSets
        } else {
            context.insert(WorkoutSession(date: date, bodyWeight: bodyWeight, sets: validSets))
        }
        dismiss()
    }
}
