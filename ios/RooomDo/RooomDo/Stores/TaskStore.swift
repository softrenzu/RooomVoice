import Foundation

@MainActor
final class TaskStore: NSObject, ObservableObject {
    @Published private(set) var tasks: [TaskItem] = []
    @Published private(set) var isCloudSyncEnabled = false
    @Published var errorMessage: String?

    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let fileURL: URL
    private let cloudStore: NSUbiquitousKeyValueStore
    private let cloudKey = "rooomdo.tasks.v2"
    private var tombstones: [String: Date] = [:]

    private struct StorePayload: Codable {
        var tasks: [TaskItem]
        var tombstones: [String: Date]
    }

    override init() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder

        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = support.appendingPathComponent("RooomDo", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        self.fileURL = directory.appendingPathComponent("tasks.json")
        self.cloudStore = .default

        super.init()
        loadLocal()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(cloudStoreDidChange(_:)),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: cloudStore
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func setPremium(_ enabled: Bool) {
        guard isCloudSyncEnabled != enabled else { return }
        isCloudSyncEnabled = enabled
        guard enabled else { return }
        cloudStore.synchronize()
        mergeCloudTasks()
        persist()
    }

    func add(_ item: TaskItem) {
        tombstones.removeValue(forKey: item.id.uuidString)
        tasks.append(item)
        sortTasks()
        persist()
        Task { await NotificationService.shared.schedule(for: item) }
    }

    func update(_ item: TaskItem) {
        guard let index = tasks.firstIndex(where: { $0.id == item.id }) else { return }
        var changed = item
        changed.updatedAt = Date()
        tasks[index] = changed
        sortTasks()
        persist()
        Task { await NotificationService.shared.schedule(for: changed) }
    }

    func toggleComplete(_ item: TaskItem) {
        guard let index = tasks.firstIndex(where: { $0.id == item.id }) else { return }
        let isCompleting = !tasks[index].isCompleted
        tasks[index].isCompleted = isCompleting
        tasks[index].updatedAt = Date()
        let completed = tasks[index]
        var repeatedItem: TaskItem?

        if isCompleting,
           completed.repeatRule != .never,
           let dueDate = completed.dueDate,
           let nextDate = completed.repeatRule.nextDate(after: dueDate) {
            let next = TaskItem(
                title: completed.title,
                notes: completed.notes,
                dueDate: nextDate,
                priority: completed.priority,
                repeatRule: completed.repeatRule
            )
            tasks.append(next)
            repeatedItem = next
        }

        sortTasks()
        persist()
        Task {
            if isCompleting {
                await NotificationService.shared.cancel(id: item.id)
            } else {
                await NotificationService.shared.schedule(for: completed)
            }
            if let repeatedItem { await NotificationService.shared.schedule(for: repeatedItem) }
        }
    }

    func delete(_ item: TaskItem) {
        tombstones[item.id.uuidString] = Date()
        tasks.removeAll { $0.id == item.id }
        persist()
        Task { await NotificationService.shared.cancel(id: item.id) }
    }

    func deleteCompleted() {
        let completed = tasks.filter(\.isCompleted)
        let ids = completed.map(\.id)
        let deletionDate = Date()
        for item in completed { tombstones[item.id.uuidString] = deletionDate }
        tasks.removeAll(where: \.isCompleted)
        persist()
        Task {
            for id in ids { await NotificationService.shared.cancel(id: id) }
        }
    }

    private func loadLocal() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        do {
            if let payload = try? decoder.decode(StorePayload.self, from: data) {
                tasks = payload.tasks
                tombstones = payload.tombstones
            } else {
                tasks = try decoder.decode([TaskItem].self, from: data)
            }
            sortTasks()
        } catch {
            errorMessage = "保存済みのやることを読み込めませんでした。"
        }
    }

    private func persist() {
        do {
            let payload = StorePayload(tasks: tasks, tombstones: tombstones)
            let data = try encoder.encode(payload)
            try data.write(to: fileURL, options: .atomic)
            if isCloudSyncEnabled {
                cloudStore.set(data, forKey: cloudKey)
                cloudStore.synchronize()
            }
        } catch {
            errorMessage = "やることを保存できませんでした。"
        }
    }

    @objc private func cloudStoreDidChange(_ notification: Notification) {
        guard isCloudSyncEnabled else { return }
        mergeCloudTasks()
        persist()
    }

    private func mergeCloudTasks() {
        guard let data = cloudStore.data(forKey: cloudKey),
              let cloudPayload = try? decoder.decode(StorePayload.self, from: data) else { return }

        var merged = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        for cloudTask in cloudPayload.tasks {
            if let local = merged[cloudTask.id] {
                merged[cloudTask.id] = cloudTask.updatedAt > local.updatedAt ? cloudTask : local
            } else {
                merged[cloudTask.id] = cloudTask
            }
        }

        for (id, date) in cloudPayload.tombstones {
            if date > (tombstones[id] ?? .distantPast) { tombstones[id] = date }
        }
        tasks = merged.values.filter { task in
            guard let deletionDate = tombstones[task.id.uuidString] else { return true }
            return task.updatedAt > deletionDate
        }
        sortTasks()
    }

    private func sortTasks() {
        tasks.sort { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }
            switch (lhs.dueDate, rhs.dueDate) {
            case let (left?, right?):
                if left != right { return left < right }
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): break
            }
            if lhs.priority != rhs.priority { return priorityValue(lhs.priority) > priorityValue(rhs.priority) }
            return lhs.createdAt > rhs.createdAt
        }
    }

    private func priorityValue(_ priority: TaskPriority) -> Int {
        switch priority {
        case .low: 0
        case .normal: 1
        case .high: 2
        }
    }
}
