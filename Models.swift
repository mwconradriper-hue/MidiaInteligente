@Published var geminiAPIKey: String = "" {
    didSet {
        UserDefaults.standard.set(geminiAPIKey, forKey: geminiKeyName)
    }
}
private let geminiKeyName = "midia_inteligente_gemini_api_key_v1"
