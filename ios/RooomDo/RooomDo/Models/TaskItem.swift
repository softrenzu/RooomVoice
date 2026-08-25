import Foundation

enum TaskPriority: String, Codable, CaseIterable, Identifiable {
    case low
    case normal
    case high

    var id: String { rawValue }

    var label: String {
        switch self {
        case .low: "低"
        case .normal: "通常"
        case .high: "重要"
        }
    }
}

enum TaskRepeatRule: String, Codable, CaseIterable, Identifiable {
    case never
    case daily
    case weekly
    case monthly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .never: "繰り返さない"
        case .daily: "毎日"
        case .weekly: "毎週"
        case .monthly: "毎月"
        }
    }

    func nextDate(after date: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .never:
            nil
        case .daily:
            calendar.date(byAdding: .day, value: 1, to: date)
        case .weekly:
            calendar.date(byAdding: .weekOfYear, value: 1, to: date)
        case .monthly:
            calendar.date(byAdding: .month, value: 1, to: date)
        }
    }
}

struct TaskItem: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var notes: String
    var dueDate: Date?
    var priority: TaskPriority
    var repeatRule: TaskRepeatRule
    var isCompleted: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        dueDate: Date? = nil,
        priority: TaskPriority = .normal,
        repeatRule: TaskRepeatRule = .never,
        isCompleted: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.priority = priority
        self.repeatRule = repeatRule
        self.isCompleted = isCompleted
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

struct ParsedTask: Equatable {
    var title: String
    var dueDate: Date?
    var priority: TaskPriority
}
