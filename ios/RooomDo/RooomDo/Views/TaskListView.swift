import SwiftUI

private enum TaskFilter: String, CaseIterable, Identifiable {
    case today = "今日"
    case all = "すべて"
    case completed = "完了"

    var id: String { rawValue }
}

struct TaskListView: View {
    @EnvironmentObject private var taskStore: TaskStore
    @EnvironmentObject private var subscription: SubscriptionManager

    @State private var filter: TaskFilter = .today
    @State private var searchText = ""
    @State private var showsVoiceCapture = false
    @State private var showsEditor = false
    @State private var editingTask: TaskItem?
    @State private var showsSettings = false
    @State private var showsPremium = false

    private var visibleTasks: [TaskItem] {
        taskStore.tasks.filter { item in
            let matchesSearch = searchText.isEmpty || item.title.localizedStandardContains(searchText)
            guard matchesSearch else { return false }

            switch filter {
            case .today:
                guard !item.isCompleted else { return false }
                guard let dueDate = item.dueDate else { return true }
                return dueDate <= Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))!
            case .all:
                return !item.isCompleted
            case .completed:
                return item.isCompleted
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("表示", selection: $filter) {
                    ForEach(TaskFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 10)

                if visibleTasks.isEmpty {
                    ContentUnavailableView {
                        Label(emptyTitle, systemImage: emptyIcon)
                    } description: {
                        Text(emptyDetail)
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    List {
                        ForEach(visibleTasks) { item in
                            TaskRowView(item: item) {
                                withAnimation { taskStore.toggleComplete(item) }
                            }
                            .onTapGesture { editingTask = item }
                            .swipeActions(edge: .trailing) {
                                Button("削除", role: .destructive) { taskStore.delete(item) }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("RooomDo")
            .searchable(text: $searchText, prompt: "やることを検索")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showsSettings = true } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("設定")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showsEditor = true } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("手入力で追加")
                }
            }
            .safeAreaInset(edge: .bottom) {
                voiceButton
            }
            .sheet(isPresented: $showsVoiceCapture) {
                VoiceCaptureView { showsPremium = true }
                    .environmentObject(taskStore)
                    .environmentObject(subscription)
            }
            .sheet(isPresented: $showsEditor) {
                TaskEditorView(item: nil) { showsPremium = true }
                    .environmentObject(taskStore)
                    .environmentObject(subscription)
            }
            .sheet(item: $editingTask) { item in
                TaskEditorView(item: item) { showsPremium = true }
                    .environmentObject(taskStore)
                    .environmentObject(subscription)
            }
            .sheet(isPresented: $showsSettings) {
                SettingsView { showsPremium = true }
                    .environmentObject(taskStore)
                    .environmentObject(subscription)
            }
            .sheet(isPresented: $showsPremium) {
                PaywallView()
                    .environmentObject(subscription)
            }
            .alert("保存", isPresented: Binding(
                get: { taskStore.errorMessage != nil },
                set: { if !$0 { taskStore.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(taskStore.errorMessage ?? "")
            }
        }
    }

    private var voiceButton: some View {
        Button {
            if subscription.canUseVoice {
                showsVoiceCapture = true
            } else {
                showsPremium = true
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "mic.fill")
                Text("声で追加")
                    .fontWeight(.bold)
                if !subscription.hasPremium {
                    Text("残り\(subscription.remainingFreeVoiceUses)回")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.18), in: Capsule())
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: Color.accentColor.opacity(0.28), radius: 16, y: 7)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .accessibilityHint("話した内容をやることとして登録します")
    }

    private var emptyTitle: String {
        filter == .completed ? "完了した項目はありません" : "いまは何もありません"
    }

    private var emptyIcon: String {
        filter == .completed ? "checkmark.circle" : "checklist"
    }

    private var emptyDetail: String {
        filter == .completed ? "完了にすると、ここで確認できます。" : "下の「声で追加」を押して話すだけです。"
    }
}
