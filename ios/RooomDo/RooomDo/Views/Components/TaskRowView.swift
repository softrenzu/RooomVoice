import SwiftUI

struct TaskRowView: View {
    let item: TaskItem
    let onToggle: () -> Void

    private var isOverdue: Bool {
        guard let dueDate = item.dueDate else { return false }
        return !item.isCompleted && dueDate < Date()
    }

    var body: some View {
        HStack(spacing: 13) {
            Button(action: onToggle) {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isCompleted ? Color.accentColor : .secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isCompleted ? "未完了に戻す" : "完了にする")

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    if item.priority == .high {
                        Image(systemName: "flag.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    Text(item.title)
                        .font(.body.weight(.medium))
                        .strikethrough(item.isCompleted)
                        .foregroundStyle(item.isCompleted ? .secondary : .primary)
                        .lineLimit(2)
                }

                HStack(spacing: 10) {
                    if let dueDate = item.dueDate {
                        Label(dueDateText(dueDate), systemImage: "clock")
                            .foregroundStyle(isOverdue ? .red : .secondary)
                    }
                    if item.repeatRule != .never {
                        Label(item.repeatRule.label, systemImage: "repeat")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.caption)
            }

            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .padding(.vertical, 5)
    }

    private func dueDateText(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return "今日 " + date.formatted(date: .omitted, time: .shortened)
        }
        if Calendar.current.isDateInTomorrow(date) {
            return "明日 " + date.formatted(date: .omitted, time: .shortened)
        }
        return date.formatted(.dateTime.month().day().hour().minute())
    }
}
