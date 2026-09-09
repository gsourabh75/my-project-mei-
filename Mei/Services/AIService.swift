import Foundation

// MARK: - Protocol

protocol AIService {
    func chat(messages: [ChatMessage], systemPrompt: String) async throws -> String
}

// MARK: - Errors

enum AIServiceError: LocalizedError {
    case missingAPIKey(AIProviderType)
    case invalidURL(String)
    case httpError(statusCode: Int, body: String)
    case unexpectedResponse(String)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey(let p):
            return "No API key set for \(p.rawValue). Tap Settings to add yours."
        case .invalidURL(let url):
            return "Invalid API URL: \(url)"
        case .httpError(let code, let body):
            return "API returned \(code): \(body.prefix(300))"
        case .unexpectedResponse(let detail):
            return "Unexpected response format: \(detail.prefix(200))"
        case .networkError(let err):
            return err.localizedDescription
        }
    }
}

// MARK: - Factory

enum AIServiceFactory {
    static func make(config: AIProviderConfig) -> AIService {
        switch config.providerType {
        case .anthropic:
            return AnthropicService(config: config)
        case .gemini:
            return GeminiService(config: config)
        case .openAI, .deepSeek, .grok, .custom:
            return OpenAICompatibleService(config: config)
        }
    }
}

// MARK: - Shared HTTP helper

private func validateHTTP(response: URLResponse, data: Data) throws {
    guard let http = response as? HTTPURLResponse else { return }
    guard http.statusCode == 200 else {
        let body = String(data: data, encoding: .utf8) ?? ""
        throw AIServiceError.httpError(statusCode: http.statusCode, body: body)
    }
}

// MARK: - OpenAI-Compatible (OpenAI, DeepSeek, Grok, Custom)

struct OpenAICompatibleService: AIService {
    let config: AIProviderConfig

    func chat(messages: [ChatMessage], systemPrompt: String) async throws -> String {
        guard !config.apiKey.isEmpty else { throw AIServiceError.missingAPIKey(config.providerType) }

        let urlString = "\(config.effectiveBaseURL)/chat/completions"
        guard let url = URL(string: urlString) else { throw AIServiceError.invalidURL(urlString) }

        var payload: [[String: String]] = [["role": "system", "content": systemPrompt]]
        payload += messages.filter { $0.role != .system }.map { ["role": $0.role.rawValue, "content": $0.content] }

        let body: [String: Any] = ["model": config.effectiveModel, "messages": payload, "max_tokens": 1500]

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(config.apiKey)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            try validateHTTP(response: response, data: data)
            guard let json     = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices  = json["choices"] as? [[String: Any]],
                  let message  = choices.first?["message"] as? [String: Any],
                  let content  = message["content"] as? String else {
                throw AIServiceError.unexpectedResponse(String(data: data, encoding: .utf8) ?? "")
            }
            return content
        } catch let e as AIServiceError { throw e
        } catch { throw AIServiceError.networkError(error) }
    }
}

// MARK: - Anthropic (Claude)

struct AnthropicService: AIService {
    let config: AIProviderConfig

    func chat(messages: [ChatMessage], systemPrompt: String) async throws -> String {
        guard !config.apiKey.isEmpty else { throw AIServiceError.missingAPIKey(config.providerType) }

        let urlString = "\(config.effectiveBaseURL)/v1/messages"
        guard let url = URL(string: urlString) else { throw AIServiceError.invalidURL(urlString) }

        let filtered = messages.filter { $0.role != .system }.map { ["role": $0.role.rawValue, "content": $0.content] }
        let body: [String: Any] = [
            "model": config.effectiveModel,
            "max_tokens": 1500,
            "system": systemPrompt,
            "messages": filtered
        ]

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json",  forHTTPHeaderField: "Content-Type")
        req.setValue(config.apiKey,        forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01",         forHTTPHeaderField: "anthropic-version")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            try validateHTTP(response: response, data: data)
            guard let json    = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let content = json["content"] as? [[String: Any]],
                  let text    = content.first?["text"] as? String else {
                throw AIServiceError.unexpectedResponse(String(data: data, encoding: .utf8) ?? "")
            }
            return text
        } catch let e as AIServiceError { throw e
        } catch { throw AIServiceError.networkError(error) }
    }
}

// MARK: - Gemini

struct GeminiService: AIService {
    let config: AIProviderConfig

    func chat(messages: [ChatMessage], systemPrompt: String) async throws -> String {
        guard !config.apiKey.isEmpty else { throw AIServiceError.missingAPIKey(config.providerType) }

        let model     = config.effectiveModel
        let urlString = "\(config.effectiveBaseURL)/models/\(model):generateContent?key=\(config.apiKey)"
        guard let url = URL(string: urlString) else { throw AIServiceError.invalidURL(urlString) }

        let contents: [[String: Any]] = messages.filter { $0.role != .system }.map { msg in
            let role = msg.role == .user ? "user" : "model"
            return ["role": role, "parts": [["text": msg.content]]]
        }

        let body: [String: Any] = [
            "system_instruction": ["parts": [["text": systemPrompt]]],
            "contents": contents,
            "generationConfig": ["maxOutputTokens": 1500]
        ]

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            try validateHTTP(response: response, data: data)
            guard let json       = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let candidates = json["candidates"] as? [[String: Any]],
                  let content    = candidates.first?["content"] as? [String: Any],
                  let parts      = content["parts"] as? [[String: Any]],
                  let text       = parts.first?["text"] as? String else {
                throw AIServiceError.unexpectedResponse(String(data: data, encoding: .utf8) ?? "")
            }
            return text
        } catch let e as AIServiceError { throw e
        } catch { throw AIServiceError.networkError(error) }
    }
}
