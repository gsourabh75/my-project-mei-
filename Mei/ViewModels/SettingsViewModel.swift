import Foundation

@Observable
@MainActor
final class SettingsViewModel {
    var config: AIProviderConfig {
        didSet { persist() }
    }

    private let storageKey = "mei_ai_provider_config_v1"

    init() {
        if let data   = UserDefaults.standard.data(forKey: "mei_ai_provider_config_v1"),
           let saved  = try? JSONDecoder().decode(AIProviderConfig.self, from: data) {
            config = saved
        } else {
            config = .default
        }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(config) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    var isConfigured: Bool { !config.apiKey.isEmpty }

    var providerSummary: String {
        "\(config.providerType.rawValue) · \(config.effectiveModel)"
    }
}
