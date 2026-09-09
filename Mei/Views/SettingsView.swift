import SwiftUI

struct SettingsView: View {
    @Environment(SettingsViewModel.self) private var settings
    @State private var showingAPIKey = false
    @State private var customModelInput = ""

    var body: some View {
        NavigationStack {
            Form {
                providerSection
                apiKeySection
                modelSection
                if settings.config.providerType == .custom || !settings.config.customBaseURL.isEmpty {
                    customURLSection
                }
                aboutSection
            }
            .navigationTitle("Settings")
            .onAppear { customModelInput = settings.config.customModelName }
        }
    }

    // MARK: - Provider

    private var providerSection: some View {
        Section {
            ForEach(AIProviderType.allCases) { provider in
                Button {
                    var updated = settings.config
                    updated.providerType = provider
                    updated.selectedModel = provider.defaultModels.first ?? ""
                    updated.customBaseURL = ""
                    settings.config = updated
                } label: {
                    HStack {
                        Image(systemName: provider.iconSystemName)
                            .foregroundStyle(.teal)
                            .frame(width: 28)
                        Text(provider.rawValue)
                            .foregroundStyle(.primary)
                        Spacer()
                        if settings.config.providerType == provider {
                            Image(systemName: "checkmark").foregroundStyle(.teal)
                        }
                    }
                }
            }
        } header: {
            Text("AI Provider")
        } footer: {
            Text("All providers use your own API key. Your data never passes through Mei's servers.")
        }
    }

    // MARK: - API Key

    private var apiKeySection: some View {
        @Bindable var sv = settings
        return Section {
            HStack {
                Group {
                    if showingAPIKey {
                        TextField("API Key", text: $sv.config.apiKey)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    } else {
                        SecureField("API Key", text: $sv.config.apiKey)
                    }
                }
                Button {
                    showingAPIKey.toggle()
                } label: {
                    Image(systemName: showingAPIKey ? "eye.slash" : "eye")
                        .foregroundStyle(.secondary)
                }
            }
            if !settings.config.providerType.apiKeyURL.isEmpty,
               let url = URL(string: settings.config.providerType.apiKeyURL) {
                Link(destination: url) {
                    Label("Get \(settings.config.providerType.rawValue) API key", systemImage: "arrow.up.right")
                        .font(.footnote)
                        .foregroundStyle(.teal)
                }
            }
        } header: {
            Text("API Key")
        } footer: {
            Text("Stored securely on your device. Never shared.")
        }
    }

    // MARK: - Model

    private var modelSection: some View {
        @Bindable var sv = settings
        return Section("Model") {
            let models = settings.config.providerType.defaultModels
            if !models.isEmpty {
                Picker("Model", selection: $sv.config.selectedModel) {
                    ForEach(models, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.menu)
            }
            TextField("Custom model name (optional)", text: $sv.config.customModelName)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .font(.footnote)
        }
    }

    // MARK: - Custom URL

    private var customURLSection: some View {
        @Bindable var sv = settings
        return Section {
            TextField("https://your-api.com/v1", text: $sv.config.customBaseURL)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
        } header: {
            Text("Custom Base URL")
        } footer: {
            Text("For OpenAI-compatible APIs or self-hosted models.")
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section("About Mei") {
            LabeledContent("Version", value: "1.0")
            LabeledContent("AI Provider", value: settings.config.providerType.rawValue)
            LabeledContent("Model", value: settings.config.effectiveModel)
            HStack {
                Text("Status")
                Spacer()
                if settings.isConfigured {
                    Label("API key set", systemImage: "checkmark.shield.fill").foregroundStyle(.green)
                } else {
                    Label("No API key", systemImage: "exclamationmark.shield.fill").foregroundStyle(.orange)
                }
            }
        }
    }
}
