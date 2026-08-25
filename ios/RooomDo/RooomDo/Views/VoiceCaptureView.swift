import SwiftUI

struct VoiceCaptureView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var taskStore: TaskStore
    @EnvironmentObject private var subscription: SubscriptionManager
    @StateObject private var speech = SpeechRecognizer()

    let onNeedsPremium: () -> Void

    @State private var editableTranscript = ""
    @State private var didStart = false

    private var parsed: ParsedTask {
        TaskParser().parse(editableTranscript)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer(minLength: 12)

                ZStack {
                    Circle()
                        .fill(Color.accentColor.opacity(0.12))
                        .frame(width: 156 + CGFloat(speech.audioLevel * 38), height: 156 + CGFloat(speech.audioLevel * 38))
                        .animation(.easeOut(duration: 0.12), value: speech.audioLevel)
                    Circle()
                        .fill(Color.accentColor.gradient)
                        .frame(width: 118, height: 118)
                        .shadow(color: Color.accentColor.opacity(0.28), radius: 22, y: 9)
                    Image(systemName: speech.isListening ? "waveform" : "mic.fill")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolEffect(.variableColor.iterative, isActive: speech.isListening)
                }
                .accessibilityHidden(true)

                Text(speech.isListening ? "話してください" : "内容を確認してください")
                    .font(.title2.bold())
                Text("「明日の10時に歯医者へ電話」のように話せます")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                TextEditor(text: $editableTranscript)
                    .font(.title3)
                    .frame(minHeight: 96, maxHeight: 150)
                    .padding(12)
                    .scrollContentBackground(.hidden)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                    .overlay {
                        if editableTranscript.isEmpty {
                            Text("聞き取った内容がここに表示されます")
                                .foregroundStyle(.tertiary)
                                .allowsHitTesting(false)
                        }
                    }

                if !editableTranscript.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(parsed.title, systemImage: "checklist")
                        if let dueDate = parsed.dueDate {
                            Label(dueDate.formatted(date: .abbreviated, time: .shortened), systemImage: "bell")
                                .foregroundStyle(.secondary)
                        }
                        if parsed.priority == .high {
                            Label("重要", systemImage: "flag.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                }

                Spacer()

                HStack(spacing: 14) {
                    Button {
                        speech.isListening ? speech.stop() : speech.start()
                    } label: {
                        Label(speech.isListening ? "停止" : "もう一度", systemImage: speech.isListening ? "stop.fill" : "mic.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                    Button(action: save) {
                        Label("リストに追加", systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(parsed.title.isEmpty)
                }
            }
            .padding()
            .navigationTitle("音声で追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        speech.cancel()
                        dismiss()
                    }
                }
            }
            .onAppear {
                guard !didStart else { return }
                didStart = true
                speech.start()
            }
            .onChange(of: speech.transcript) { _, value in
                editableTranscript = value
            }
            .onDisappear { speech.stop() }
            .alert("音声入力", isPresented: Binding(
                get: { speech.errorMessage != nil },
                set: { if !$0 { speech.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(speech.errorMessage ?? "")
            }
        }
    }

    private func save() {
        guard subscription.canUseVoice else {
            speech.stop()
            dismiss()
            onNeedsPremium()
            return
        }
        speech.stop()
        let parsed = parsed
        let item = TaskItem(title: parsed.title, dueDate: parsed.dueDate, priority: parsed.priority)
        taskStore.add(item)
        subscription.recordVoiceUse()
        if parsed.dueDate != nil {
            Task { _ = await NotificationService.shared.requestAuthorization() }
        }
        dismiss()
    }
}
