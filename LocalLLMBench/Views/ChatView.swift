import SwiftUI

struct ChatView: View {
    @StateObject private var vm = ChatViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                modelPicker
                thinkingToggle
                Divider()
                messageList
                inputBar
            }
            .navigationTitle("Chat")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear", action: vm.clear)
                        .disabled(vm.messages.isEmpty)
                }
            }
            .alert("Error", isPresented: Binding(
                get: { vm.errorMessage != nil },
                set: { if !$0 { vm.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(vm.errorMessage ?? "")
            }
        }
    }

    private var modelPicker: some View {
        Picker("Model", selection: $vm.selectedModel) {
            ForEach(ModelID.allCases) { id in
                Text(id.shortName).tag(id)
            }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .disabled(vm.isGenerating)
    }

    private var thinkingToggle: some View {
        let supported = BackendRegistry.shared.backend(for: vm.selectedModel).supportsThinkingToggle
        return Toggle(isOn: $vm.thinkingEnabled) {
            HStack(spacing: 4) {
                Image(systemName: "brain")
                Text("Thinking mode")
                if !supported {
                    Text("(Qwen only)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.subheadline)
        }
        .toggleStyle(.switch)
        .padding(.horizontal)
        .padding(.bottom, 6)
        .disabled(vm.isGenerating || !supported)
        .opacity(supported ? 1 : 0.55)
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(vm.messages) { msg in
                        messageBubble(msg)
                            .id(msg.id)
                    }
                    if !vm.loadStatus.isEmpty {
                        HStack {
                            ProgressView()
                            Text(vm.loadStatus).font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical, 12)
            }
            .onChange(of: vm.messages.last?.text) { _, _ in
                if let last = vm.messages.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }

    @ViewBuilder
    private func messageBubble(_ msg: ChatMessage) -> some View {
        HStack {
            if msg.role == .user { Spacer(minLength: 40) }
            VStack(alignment: msg.role == .user ? .trailing : .leading, spacing: 4) {
                Text(msg.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(msg.role == .user ? Color.accentColor.opacity(0.85) : Color(.systemGray6))
                    .foregroundStyle(msg.role == .user ? Color.white : Color.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .textSelection(.enabled)
                if let stats = msg.stats, msg.role == .assistant {
                    Text(formatStats(stats))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            if msg.role == .assistant { Spacer(minLength: 40) }
        }
        .padding(.horizontal)
    }

    private func formatStats(_ s: GenerationStats) -> String {
        String(
            format: "%.0f ms TTFT • %.1f tok/s • %d tokens",
            s.timeToFirstToken * 1000,
            s.tokensPerSecond,
            s.generatedTokens
        )
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Message", text: $vm.input, axis: .vertical)
                .lineLimit(1...5)
                .textFieldStyle(.roundedBorder)
                .disabled(vm.isGenerating)
                .onSubmit(vm.send)

            if vm.isGenerating {
                Button(action: vm.cancel) {
                    Image(systemName: "stop.circle.fill")
                        .font(.title)
                        .foregroundStyle(.red)
                }
            } else {
                Button(action: vm.send) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title)
                        .foregroundStyle(vm.input.isEmpty ? .gray : .accentColor)
                }
                .disabled(vm.input.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }
}
