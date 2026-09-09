import Foundation

enum MessageRole: String, Codable {
    case user, assistant, system
}

struct ChatMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let role: MessageRole
    let content: String
    let timestamp: Date
    var isError: Bool

    init(id: UUID = UUID(), role: MessageRole, content: String,
         timestamp: Date = Date(), isError: Bool = false) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = timestamp
        self.isError = isError
    }
}
