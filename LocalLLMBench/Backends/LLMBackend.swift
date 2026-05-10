import Foundation

struct GenerationStats: Sendable {
    var timeToFirstToken: TimeInterval
    var totalTime: TimeInterval
    var generatedTokens: Int
    var promptTokens: Int

    var tokensPerSecond: Double {
        guard totalTime > timeToFirstToken else { return 0 }
        return Double(generatedTokens) / (totalTime - timeToFirstToken)
    }
}

enum BackendStatus: Sendable, Equatable {
    case unloaded
    case loading(progress: Double)
    case ready
    case failed(String)
}

protocol LLMBackend: AnyObject, Sendable {
    var id: ModelID { get }
    var displayName: String { get }
    var status: BackendStatus { get async }

    /// Whether this backend honors a user-controlled thinking toggle.
    /// `false` → the toggle is a no-op for this model.
    var supportsThinkingToggle: Bool { get }

    func load() async throws
    func unload() async

    /// Streams text deltas. The closure is called on the main actor.
    /// Returns final stats when generation completes.
    func generate(
        prompt: String,
        systemPrompt: String?,
        maxTokens: Int,
        thinkingEnabled: Bool,
        onDelta: @MainActor @escaping (String) -> Void
    ) async throws -> GenerationStats
}
