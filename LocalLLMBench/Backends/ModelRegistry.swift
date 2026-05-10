import Foundation

enum ModelID: String, CaseIterable, Identifiable, Sendable, Hashable {
    case appleFM
    case qwen35_2b
    case gemma4_e2b

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .appleFM: return "Apple FM (~3B)"
        case .qwen35_2b: return "Qwen 3.5 2B (4-bit)"
        case .gemma4_e2b: return "Gemma 4 E2B (4-bit)"
        }
    }

    var shortName: String {
        switch self {
        case .appleFM: return "Apple FM"
        case .qwen35_2b: return "Qwen 3.5"
        case .gemma4_e2b: return "Gemma 4"
        }
    }

    var subtitle: String {
        switch self {
        case .appleFM: return "FoundationModels • on-device"
        case .qwen35_2b: return "MLX • mlx-community/Qwen3.5-2B-4bit"
        case .gemma4_e2b: return "MLX • mlx-community/gemma-4-e2b-it-4bit"
        }
    }
}

@MainActor
final class BackendRegistry: ObservableObject {
    static let shared = BackendRegistry()

    let appleFM: AppleFMBackend
    let qwen: MLXBackend
    let gemma: MLXBackend

    private init() {
        self.appleFM = AppleFMBackend()
        self.qwen = MLXBackend(
            id: .qwen35_2b,
            displayName: ModelID.qwen35_2b.displayName,
            huggingFaceID: "mlx-community/Qwen3.5-2B-4bit",
            supportsThinkingToggle: true
        )
        self.gemma = MLXBackend(
            id: .gemma4_e2b,
            displayName: ModelID.gemma4_e2b.displayName,
            huggingFaceID: "mlx-community/gemma-4-e2b-it-4bit",
            extraEOSTokens: ["<turn|>", "<end_of_turn>"]
        )
    }

    func backend(for id: ModelID) -> any LLMBackend {
        switch id {
        case .appleFM: return appleFM
        case .qwen35_2b: return qwen
        case .gemma4_e2b: return gemma
        }
    }

    var all: [any LLMBackend] { [appleFM, qwen, gemma] }
}
