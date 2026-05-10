import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device ~3B foundation model via the FoundationModels framework (iOS 26+).
///
/// Apple FM does not expose token counts to clients. We approximate generated
/// tokens from the response length using a 1 token ≈ 4 chars heuristic so the
/// tokens/sec column is comparable with MLX models. The TTFT and total time are
/// measured directly and are exact. Each `generate` call uses a fresh
/// `LanguageModelSession` so benchmark runs are independent.
actor AppleFMBackend: LLMBackend {
    let id: ModelID = .appleFM
    let displayName: String = ModelID.appleFM.displayName
    nonisolated let supportsThinkingToggle: Bool = false

    private var _status: BackendStatus = .unloaded
    var status: BackendStatus { _status }

    func load() async throws {
        #if canImport(FoundationModels)
        let model = SystemLanguageModel.default
        switch model.availability {
        case .available:
            _status = .ready
        case .unavailable(let reason):
            let msg = Self.describe(reason)
            _status = .failed(msg)
            throw AppleFMError.unavailable(msg)
        }
        #else
        _status = .failed("FoundationModels not available on this build")
        throw AppleFMError.unavailable("FoundationModels framework not available")
        #endif
    }

    func unload() async {
        _status = .unloaded
    }

    func generate(
        prompt: String,
        systemPrompt: String?,
        maxTokens: Int,
        thinkingEnabled: Bool,
        onDelta: @MainActor @escaping (String) -> Void
    ) async throws -> GenerationStats {
        // Apple FM does not expose a thinking-mode toggle.
        _ = thinkingEnabled
        #if canImport(FoundationModels)
        if case .unloaded = _status { try await load() }

        let session: LanguageModelSession = {
            if let systemPrompt, !systemPrompt.isEmpty {
                return LanguageModelSession(instructions: systemPrompt)
            } else {
                return LanguageModelSession()
            }
        }()

        let start = Date()
        var firstTokenAt: Date?
        var lastText = ""

        let stream = session.streamResponse(to: prompt)
        for try await partial in stream {
            // Apple FM yields cumulative snapshots of `content`. Diff against
            // the previous snapshot to emit only the new fragment.
            let snapshot = partial.content
            if firstTokenAt == nil { firstTokenAt = Date() }
            if snapshot.count > lastText.count {
                let delta = String(snapshot.dropFirst(lastText.count))
                await onDelta(delta)
                lastText = snapshot
            }
        }

        let end = Date()
        let approxTokens = max(1, lastText.count / 4)
        return GenerationStats(
            timeToFirstToken: (firstTokenAt ?? end).timeIntervalSince(start),
            totalTime: end.timeIntervalSince(start),
            generatedTokens: approxTokens,
            promptTokens: max(1, (prompt.count + (systemPrompt?.count ?? 0)) / 4)
        )
        #else
        throw AppleFMError.unavailable("FoundationModels framework not available")
        #endif
    }

    #if canImport(FoundationModels)
    private static func describe(_ reason: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch reason {
        case .deviceNotEligible: return "Device doesn't support Apple Intelligence"
        case .appleIntelligenceNotEnabled: return "Enable Apple Intelligence in Settings"
        case .modelNotReady: return "Model is downloading or not yet ready"
        @unknown default: return "Apple FM unavailable (unknown reason)"
        }
    }
    #endif
}

enum AppleFMError: LocalizedError {
    case unavailable(String)
    var errorDescription: String? {
        switch self { case .unavailable(let m): return m }
    }
}
