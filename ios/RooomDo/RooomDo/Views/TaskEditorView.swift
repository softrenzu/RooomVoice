import SwiftUI

struct TaskEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var taskStore: TaskStore
    @EnvironmentObject private var subscription: SubscriptionManager

    let item: TaskItem?
    let onNeedsPremium: () -> Void

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDueDate = false
    @State private var dueDate = Date().addingTimeInterval(3_600)
    @State private var priority: TaskPriority = .normal
    @State private var repeatRule: TaskRepeatRule = .never

    var body: some View {
        NavigationStack {
            Form {
                Section("やること") {
                    TextField("例：見積書を確認する", text: $title, axis: .vertical)
                        .lineLimit(1...3)
                    TextField("メモ（任意）", text: $notes, axis: .vertical)
                        .lineLimit(1...5)
                }

                Section("期限") {
                    Toggle("日時を設定", isOn: $hasDueDate.animation())
                    if hasDueDate {
                        DatePicker("通知日時", selection: $dueDate, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                    }
                }

                Section("整理") {
                    Picker("優先度", selection: $priority) {
                        ForEach(TaskPriority.allCases) { value in
                            Text(value.label).tag(value)
                        }
                    }

                    Picker("繰り返し", selection: $repeatRule) {
                        ForEach(TaskRepeatRule.allCases) { value in
                            Text(value.label).tag(value)
                        }
                    }
                    .onChange(of: repeatRule) { _, value in
                        if value != .never, !subscription.hasPremium {
                            repeatRule = .never
                            onNeedsPremium()
                        }
                    }
                }
            }
            .navigationTitle(item == nil ? "やることを追加" : "やることを編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", action: save)
                        .fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear(perform: loadItem)
        }
    }

    private func loadItem() {
        guard let item else { return }
        title = item.title
        notes = item.notes
        hasDueDate = item.dueDate != nil
        dueDate = item.dueDate ?? Date().addingTimeInterval(3_600)
        priority = item.priority
        repeatRule = item.repeatRule
    }

    private func save() {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = TaskItem(
            id: item?.id ?? UUID(),
            title: cleanTitle,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: hasDueDate ? dueDate : nil,
            priority: priority,
            repeatRule: repeatRule,
            isCompleted: item?.isCompleted ?? false,
            createdAt: item?.createdAt ?? Date(),
            updatedAt: Date()
        )

        if item == nil {
            taskStore.add(target)
        } else {
            taskStore.update(target)
        }

        if hasDueDate {
            Task { _ = await NotificationService.shared.requestAuthorization() }
        }
        dismiss()
    }
}
