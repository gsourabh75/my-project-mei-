import Foundation

enum AIProviderType: String, CaseIterable, Codable, Identifiable {
    case openAI = "OpenAI"
    case anthropic = "Anthropic"
    case gemini = "Gemini"
    case deepSeek = "DeepSeek"
    case grok = "Grok"
    case custom = "Custom"

    var id: String { rawValue }

    var iconSystemName: String {
        switch self {
        case .openAI: return "brain"
        case .anthropic: return "sparkles"
        case .gemini: return "star.circle.fill"
        case .deepSeek: return "magnifyingglass.circle.fill"
        case .grok: return "bolt.circle.fill"
        case .custom: return "wrench.and.screwdriver.fill"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .openAI:    return "https://api.openai.com/v1"
        case .anthropic: return "https://api.anthropic.com"
        case .gemini:    return "https://generativelanguage.googleapis.com/v1beta"
        case .deepSeek:  return "https://api.deepseek.com/v1"
        case .grok:      return "https://api.x.ai/v1"
        case .custom:    return ""
        }
    }

    var defaultModels: [String] {
        switch self {
        case .openAI:    return ["gpt-4o", "gpt-4o-mini", "gpt-4-turbo", "o1", "o1-mini"]
        case .anthropic: return ["claude-opus-4-8", "claude-sonnet-4-6", "claude-haiku-4-5-20251001"]
        case .gemini:    return ["gemini-2.0-flash", "gemini-2.0-pro", "gemini-1.5-flash", "gemini-1.5-pro"]
        case .deepSeek:  return ["deepseek-chat", "deepseek-reasoner"]
        case .grok:      return ["grok-3", "grok-3-mini", "grok-2"]
        case .custom:    return []
        }
    }

    var usesOpenAICompatibleAPI: Bool {
        switch self {
        case .openAI, .deepSeek, .grok, .custom: return true
        case .anthropic, .gemini:                return false
        }
    }

    var apiKeyURL: String {
        switch self {
        case .openAI:    return "https://platform.openai.com/api-keys"
        case .anthropic: return "https://console.anthropic.com/settings/keys"
        case .gemini:    return "https://aistudio.google.com/app/apikey"
        case .deepSeek:  return "https://platform.deepseek.com/api_keys"
        case .grok:      return "https://console.x.ai/"
        case .custom:    return ""
        }
    }
}

struct AIProviderConfig: Codable, Equatable {
    var providerType: AIProviderType = .openAI
    var apiKey: String = ""
    var selectedModel: String = "gpt-4o"
    var customBaseURL: String = ""
    var customModelName: String = ""

    var effectiveBaseURL: String {
        customBaseURL.isEmpty ? providerType.defaultBaseURL : customBaseURL
    }

    var effectiveModel: String {
        customModelName.isEmpty ? selectedModel : customModelName
    }

    static let `default` = AIProviderConfig()
}
