import SwiftUI

struct ChatView: View {
    @Environment(ChatViewModel.self) private var chat
    @Environment(HealthKitService.self) private var healthKit
    @Environment(SettingsViewModel.self) private var settings

    @FocusState private var inputFocused: Bool

    private let suggestions = [
        "How did I sleep last night?",
        "Analyze my workout trends this week",
        "How's my heart health looking?",
        "Give me today's fitness summary",
        "What should I focus on to improve recovery?"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                messagesArea
                inputBar
            }
            .navigationTitle("Mei")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !chat.messages.isEmpty {
                        Button("Clear") { chat.clearConversation() }
                            .font(.subheadline)
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    if !settings.isConfigured {
                        Label("No AI key", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .font(.caption)
                    }
                }
            }
        }
    }

    // MARK: - Messages

    private var messagesArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    if chat.messages.isEmpty {
                        emptyState
                    } else {
                        ForEach(chat.messages) { msg in
                            MessageBubble(message: msg)
                                .id(msg.id)
                        }
                        if chat.isLoading {
                            TypingIndicator()
                                .id("typing")
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 12)
            }
            .onChange(of: chat.messages.count) { _, _ in
                withAnimation { proxy.scrollTo(chat.messages.last?.id, anchor: .bottom) }
            }
            .onChange(of: chat.isLoading) { _, loading in
                if loading { withAnimation { proxy.scrollTo("typing", anchor: .bottom) } }
            }
        }
    }

    // MARK: - Empty state with suggestions

    private var emptyState: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 40)
            Image(systemName: "figure.run.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.teal)
            VStack(spacing: 6) {
                Text("Your AI Fitness Coach")
                    .font(.title2.bold())
                Text("Chat about your sleep, workouts,\nactivity, and recovery.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            VStack(spacing: 10) {
                ForEach(suggestions, id: \.self) { s in
                    Button {
                        @Bindable var chatB = chat
                        chat.inputText = s
                        sendMessage()
                    } label: {
                        Text(s)
                            .font(.subheadline)
                            .foregroundStyle(.teal)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(.teal.opacity(0.1), in: Capsule())
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 4)
            Spacer(minLength: 20)
        }
        .padding()
    }

    // MARK: - Input bar

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Ask your coach…", text: Bindable(chat).inputText, axis: .vertical)
                .lineLimit(1...5)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 20))
                .focused($inputFocused)
                .onSubmit { sendMessage() }

            Button(action: sendMessage) {
                Image(systemName: chat.isLoading ? "stop.circle.fill" : "arrow.up.circle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(canSend ? .teal : .secondary)
            }
            .disabled(!canSend && !chat.isLoading)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var canSend: Bool {
        !chat.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !chat.isLoading
    }

    private func sendMessage() {
        inputFocused = false
        Task {
            await chat.sendMessage(config: settings.config, snapshot: healthKit.snapshot)
        }
    }
}

// MARK: - Message Bubble

struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.role == .user { Spacer(minLength: 60) }

            if message.role == .assistant {
                Image(systemName: "sparkles")
                    .font(.caption)
                    .foregroundStyle(.teal)
                    .frame(width: 24, height: 24)
                    .background(.teal.opacity(0.1), in: Circle())
            }

            Text(message.content)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(bubbleColor, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .foregroundStyle(message.role == .user ? .white : (message.isError ? .red : .primary))
                .textSelection(.enabled)

            if message.role == .assistant { Spacer(minLength: 60) }
        }
        .frame(maxWidth: .infinity, alignment: message.role == .user ? .trailing : .leading)
    }

    private var bubbleColor: AnyShapeStyle {
        if message.isError { return AnyShapeStyle(.red.opacity(0.1)) }
        if message.role == .user { return AnyShapeStyle(.teal) }
        return AnyShapeStyle(.fill.secondary)
    }
}

// MARK: - Typing indicator

struct TypingIndicator: View {
    @State private var animating = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Image(systemName: "sparkles")
                .font(.caption)
                .foregroundStyle(.teal)
                .frame(width: 24, height: 24)
                .background(.teal.opacity(0.1), in: Circle())

            HStack(spacing: 5) {
                ForEach(0..<3) { i in
                    Circle()
                        .frame(width: 8, height: 8)
                        .foregroundStyle(.secondary)
                        .scaleEffect(animating ? 1.0 : 0.5)
                        .animation(
                            .easeInOut(duration: 0.4)
                                .repeatForever()
                                .delay(Double(i) * 0.15),
                            value: animating
                        )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(.fill.secondary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            Spacer(minLength: 60)
        }
        .onAppear { animating = true }
    }
}
