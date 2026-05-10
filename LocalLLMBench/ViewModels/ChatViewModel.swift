import Foundation
import SwiftUI

struct ChatMessage: Identifiable, Equatable {
    enum Role { case user, assistant }
    let id = UUID()
    var role: Role
    var text: String
    var stats: GenerationStats?
}

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var input: String = ""
    @Published var selectedModel: ModelID = .appleFM
    @Published var thinkingEnabled: Bool = false
    @Published var isGenerating: Bool = false
    @Published var loadStatus: String = ""
    @Published var errorMessage: String?

    private let registry = BackendRegistry.shared
    private var task: Task<Void, Never>?

    func send() {
        let prompt = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isGenerating else { return }

        messages.append(ChatMessage(role: .user, text: prompt))
        var assistantMessage = ChatMessage(role: .assistant, text: "")
        messages.append(assistantMessage)
        let assistantIndex = messages.count - 1
        input = ""
        isGenerating = true
        errorMessage = nil

        let backend = registry.backend(for: selectedModel)
        let modelID = selectedModel
        let thinking = thinkingEnabled

        task = Task { [weak self] in
            guard let self else { return }
            do {
                self.loadStatus = "Loading \(modelID.displayName)…"
                try await backend.load()
                self.loadStatus = ""

                let stats = try await backend.generate(
                    prompt: prompt,
                    systemPrompt: nil,
                    maxTokens: 512,
                    thinkingEnabled: thinking
                ) { [weak self] delta in
                    guard let self else { return }
                    if assistantIndex < self.messages.count {
                        self.messages[assistantIndex].text += delta
                    }
                }

                if assistantIndex < self.messages.count {
                    assistantMessage = self.messages[assistantIndex]
                    assistantMessage.stats = stats
                    self.messages[assistantIndex] = assistantMessage
                }
            } catch {
                self.errorMessage = error.localizedDescription
                if assistantIndex < self.messages.count,
                   self.messages[assistantIndex].text.isEmpty {
                    self.messages.remove(at: assistantIndex)
                }
            }
            self.isGenerating = false
            self.loadStatus = ""
        }
    }

    func cancel() {
        task?.cancel()
        isGenerating = false
        loadStatus = ""
    }

    func clear() {
        cancel()
        messages.removeAll()
    }
}
