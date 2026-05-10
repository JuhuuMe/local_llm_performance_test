import Foundation
import MLX
import MLXLLM
import MLXLMCommon
import MLXHuggingFace

/// Runs Qwen / Gemma (and similar) via mlx-swift-lm.
actor MLXBackend: LLMBackend {
    let id: ModelID
    let displayName: String
    nonisolated let supportsThinkingToggle: Bool

    private let huggingFaceID: String
    private let extraEOSTokens: [String]

    private var container: ModelContainer?
    private var _status: BackendStatus = .unloaded
    var status: BackendStatus { _status }

    init(
        id: ModelID,
        displayName: String,
        huggingFaceID: String,
        extraEOSTokens: [String] = [],
        supportsThinkingToggle: Bool = false
    ) {
        self.id = id
        self.displayName = displayName
        self.huggingFaceID = huggingFaceID
        self.extraEOSTokens = extraEOSTokens
        self.supportsThinkingToggle = supportsThinkingToggle
    }

    func load() async throws {
        if container != nil { return }
        _status = .loading(progress: 0)

        // Cap the buffer cache so we don't OOM on iPhone. mlx-swift-examples uses 20 MB.
        MLX.GPU.set(cacheLimit: 20 * 1024 * 1024)

        let configuration = ModelConfiguration(
            id: huggingFaceID,
            extraEOSTokens: Set(extraEOSTokens)
        )

        do {
            let downloader = #hubDownloader(HubClient())
            let tokenizerLoader = #huggingFaceTokenizerLoader()
            let loaded = try await loadModelContainer(
                from: downloader,
                using: tokenizerLoader,
                configuration: configuration
            ) { [weak self] progress in
                Task { [weak self] in
                    await self?.updateProgress(progress.fractionCompleted)
                }
            }
            self.container = loaded
            _status = .ready
        } catch {
            _status = .failed(error.localizedDescription)
            throw error
        }
    }

    func unload() async {
        container = nil
        _status = .unloaded
    }

    private func updateProgress(_ fraction: Double) {
        if case .loading = _status {
            _status = .loading(progress: fraction)
        }
    }

    func generate(
        prompt: String,
        systemPrompt: String?,
        maxTokens: Int,
        thinkingEnabled: Bool,
        onDelta: @MainActor @escaping (String) -> Void
    ) async throws -> GenerationStats {
        if container == nil { try await load() }
        guard let container else { throw MLXBackendError.notLoaded }

        // Qwen3.5 hybrid models accept /think and /no_think directives appended
        // to the latest user message. Other models receive the prompt as-is.
        let finalPrompt: String = {
            guard supportsThinkingToggle else { return prompt }
            return prompt + (thinkingEnabled ? " /think" : " /no_think")
        }()

        var chat: [Chat.Message] = []
        if let systemPrompt, !systemPrompt.isEmpty {
            chat.append(.system(systemPrompt))
        }
        chat.append(.user(finalPrompt))

        let userInput = UserInput(chat: chat)
        let input = try await container.prepare(input: userInput)

        let parameters = GenerateParameters(
            maxTokens: maxTokens,
            temperature: 0.7,
            topP: 0.9
        )

        let start = Date()
        var firstTokenAt: Date?
        let stream = try await container.generate(input: input, parameters: parameters)

        var info: GenerateCompletionInfo?
        for await event in stream {
            switch event {
            case .chunk(let text):
                if firstTokenAt == nil { firstTokenAt = Date() }
                let captured = text
                await onDelta(captured)
            case .info(let i):
                info = i
            case .toolCall:
                continue
            }
        }

        let end = Date()
        let ttft = (firstTokenAt ?? end).timeIntervalSince(start)
        let total = end.timeIntervalSince(start)

        if let info {
            return GenerationStats(
                timeToFirstToken: ttft,
                totalTime: total,
                generatedTokens: info.generationTokenCount,
                promptTokens: info.promptTokenCount
            )
        } else {
            return GenerationStats(
                timeToFirstToken: ttft,
                totalTime: total,
                generatedTokens: 0,
                promptTokens: 0
            )
        }
    }
}

enum MLXBackendError: LocalizedError {
    case notLoaded
    var errorDescription: String? {
        switch self { case .notLoaded: return "Model not loaded" }
    }
}
