import SwiftUI

struct TestView: View {
    @StateObject private var vm = BenchmarkViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    promptCard
                    runButton
                    ForEach($vm.runs) { $run in
                        runCard($run: $run)
                    }
                }
                .padding()
            }
            .navigationTitle("Test")
        }
    }

    private var promptCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Prompt").font(.headline)
            TextEditor(text: $vm.prompt)
                .frame(minHeight: 100, maxHeight: 200)
                .padding(8)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .disabled(vm.isRunning)

            HStack {
                Text("Max tokens: \(vm.maxTokens)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Slider(value: Binding(
                    get: { Double(vm.maxTokens) },
                    set: { vm.maxTokens = Int($0) }
                ), in: 64...1024, step: 32)
                .disabled(vm.isRunning)
            }

            Toggle(isOn: $vm.thinkingEnabled) {
                HStack(spacing: 4) {
                    Image(systemName: "brain")
                    Text("Thinking mode")
                    Text("(Qwen only)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
            .toggleStyle(.switch)
            .disabled(vm.isRunning)
        }
    }

    private var runButton: some View {
        HStack {
            if vm.isRunning {
                Button(role: .destructive, action: vm.cancel) {
                    Label("Cancel", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button(action: vm.runAll) {
                    Label("Run on all models", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.prompt.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    @ViewBuilder
    private func runCard(@Binding var run: BenchmarkRun) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(run.modelID.displayName).font(.headline)
                    Text(run.modelID.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if run.isRunning {
                    ProgressView()
                }
            }

            if !run.phase.isEmpty {
                Text(run.phase)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let error = run.error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            if !run.output.isEmpty {
                Text(run.output)
                    .font(.callout)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .textSelection(.enabled)
            }

            if let stats = run.stats {
                statsRow(stats)
            }

            if !run.output.isEmpty || run.stats != nil {
                ratingRow($run: $run)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private func statsRow(_ s: GenerationStats) -> some View {
        HStack(spacing: 16) {
            stat("TTFT", String(format: "%.0f ms", s.timeToFirstToken * 1000))
            stat("Total", String(format: "%.2f s", s.totalTime))
            stat("Tok/s", String(format: "%.1f", s.tokensPerSecond))
            stat("Tokens", "\(s.generatedTokens)")
        }
        .font(.caption)
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.caption.monospacedDigit().bold())
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func ratingRow(@Binding var run: BenchmarkRun) -> some View {
        HStack(spacing: 6) {
            Text("Quality").font(.caption).foregroundStyle(.secondary)
            ForEach(1...5, id: \.self) { value in
                Button {
                    run.rating = (run.rating == value) ? 0 : value
                } label: {
                    Image(systemName: value <= run.rating ? "star.fill" : "star")
                        .foregroundStyle(value <= run.rating ? Color.yellow : Color.gray)
                }
                .buttonStyle(.plain)
            }
            Spacer()
            if run.rating > 0 {
                Text("\(run.rating)/5")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }
}
