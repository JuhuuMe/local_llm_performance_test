import Foundation
import SwiftUI

struct BenchmarkRun: Identifiable, Equatable {
    let id = UUID()
    let modelID: ModelID
    var output: String = ""
    var stats: GenerationStats?
    var error: String?
    var rating: Int = 0
    var isRunning: Bool = false
    var phase: String = ""
}

@MainActor
final class BenchmarkViewModel: ObservableObject {
    @Published var prompt: String = "Explain quantum entanglement to a curious 12-year-old in 4 short paragraphs."
    @Published var maxTokens: Int = 256
    @Published var thinkingEnabled: Bool = false
    @Published var runs: [BenchmarkRun] = []
    @Published var isRunning: Bool = false

    private let registry = BackendRegistry.shared
    private var task: Task<Void, Never>?

    init() {
        runs = ModelID.allCases.map { BenchmarkRun(modelID: $0) }
    }

    func runAll() {
        guard !isRunning else { return }
        let prompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        isRunning = true

        // Reset existing runs but keep ratings cleared so each run scores fresh.
        runs = ModelID.allCases.map { BenchmarkRun(modelID: $0) }

        task = Task { [weak self] in
            guard let self else { return }
            for (idx, modelID) in ModelID.allCases.enumerated() {
                if Task.isCancelled { break }
                await self.runOne(at: idx, prompt: prompt)
            }
            self.isRunning = false
        }
    }

    func cancel() {
        task?.cancel()
        isRunning = false
    }

    func setRating(for runID: UUID, value: Int) {
        guard let idx = runs.firstIndex(where: { $0.id == runID }) else { return }
        runs[idx].rating = value
    }

    private func runOne(at idx: Int, prompt: String) async {
        let modelID = runs[idx].modelID
        let backend = registry.backend(for: modelID)

        runs[idx].isRunning = true
        runs[idx].phase = "Loading…"

        do {
            try await backend.load()
            runs[idx].phase = "Generating…"

            let stats = try await backend.generate(
                prompt: prompt,
                systemPrompt: nil,
                maxTokens: maxTokens,
                thinkingEnabled: thinkingEnabled
            ) { [weak self] delta in
                guard let self else { return }
                if idx < self.runs.count {
                    self.runs[idx].output += delta
                }
            }

            runs[idx].stats = stats
            runs[idx].phase = ""
        } catch {
            runs[idx].error = error.localizedDescription
            runs[idx].phase = ""
        }
        runs[idx].isRunning = false
    }
}
