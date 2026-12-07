import SwiftUI
import SwiftData

/// 過去のセッション一覧・編集画面
struct HistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    @State private var editingSession: WorkoutSession?
    @State private var showingNew = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(sessions) { session in
                    Button {
                        editingSession = session
                    } label: {
                        SessionRow(session: session)
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { offsets in
                    for index in offsets {
                        context.delete(sessions[index])
                    }
                }
            }
            .overlay {
                if sessions.isEmpty {
                    ContentUnavailableView("記録がありません", systemImage: "dumbbell")
                }
            }
            .navigationTitle("履歴")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingNew = true
                    } label: {
                        Label("記録を追加", systemImage: "plus")
                    }
                }
            }
            .sheet(item: $editingSession) { session in
                WorkoutEntryView(session: session)
            }
            .sheet(isPresented: $showingNew) {
                WorkoutEntryView(session: nil)
            }
        }
    }
}

private struct SessionRow: View {
    let session: WorkoutSession

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(session.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.headline)
                Spacer()
                Text("推定1RM \(ScheduleCalculator.estimatedOneRM(for: session).kgText) kg")
                    .font(.subheadline)
                    .foregroundStyle(.blue)
            }
            Text(session.sets.map { "\($0.weight.kgText)kg×\($0.reps)" }.joined(separator: " / "))
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("体重 \(session.bodyWeight.kgText) kg")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
