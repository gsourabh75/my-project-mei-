import Foundation

@Observable
@MainActor
final class ChatViewModel {
    var messages: [ChatMessage] = []
    var inputText: String = ""
    var isLoading: Bool = false

    func sendMessage(config: AIProviderConfig, snapshot: HealthSnapshot?) async {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isLoading else { return }

        inputText = ""
        messages.append(ChatMessage(role: .user, content: text))
        isLoading = true

        let prompt = systemPrompt(snapshot: snapshot)
        let service = AIServiceFactory.make(config: config)

        do {
            let reply = try await service.chat(messages: messages, systemPrompt: prompt)
            messages.append(ChatMessage(role: .assistant, content: reply))
        } catch {
            messages.append(ChatMessage(
                role: .assistant,
                content: error.localizedDescription,
                isError: true
            ))
        }
        isLoading = false
    }

    func clearConversation() {
        messages = []
    }

    private func systemPrompt(snapshot: HealthSnapshot?) -> String {
        var base = """
        You are Mei, a warm and knowledgeable personal fitness and wellness AI coach. \
        Your role is to analyze the user's real health and activity data and deliver \
        personalized, evidence-based insights and actionable coaching advice. \
        Be encouraging, specific, and conversational. Reference the user's actual numbers \
        when relevant. Keep replies concise unless the user asks for detail. \
        Never provide medical diagnoses — for medical concerns, recommend consulting a healthcare professional.
        """
        if let snap = snapshot {
            base += "\n\n" + snap.aiContextString
        } else {
            base += "\n\nNote: No health data is available yet. Encourage the user to grant HealthKit access."
        }
        return base
    }
}
