# Local LLM Bench

Benchmark and chat with three on-device LLMs (≤ 3B parameters) on iPhone:

| Model | Source | Runtime |
|---|---|---|
| **Apple FM** (~3B, 2-bit) | `FoundationModels` framework | iOS 26 system model |
| **Qwen 3.5 2B** (4-bit) | `mlx-community/Qwen3.5-2B-4bit` | MLX |
| **Gemma 4 E2B** (4-bit) | `mlx-community/gemma-4-e2b-it-4bit` | MLX |

Two tabs:
- **Chat** — pick a model, talk to it. Per-message TTFT and tokens/sec footers.
- **Test** — one prompt → fan-out across all 3 models → speed metrics + a 1-5 star self-rating per output.

A **Thinking-mode** toggle is available on both tabs. It only takes effect on Qwen 3.5 — the soft-switch `/no_think` (off) or `/think` (on) is appended to the user message, which the Qwen3.5 chat template recognizes. Qwen 3.5 small models default to *non-thinking*; flipping the toggle on emits a `<think>...</think>` reasoning block before the final answer (and counts those tokens in tokens/sec, which is what you want when comparing modes). Apple FM and Gemma 4 ignore the toggle.

## Requirements

- Xcode 26+ (iOS 26 SDK)
- iPhone with Apple Intelligence enabled (A18 / iPhone 15 Pro or newer recommended for the MLX models)
- ~3 GB free storage for the two MLX models on first launch
- [`xcodegen`](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

## Build

```bash
xcodegen generate
open LocalLLMBench.xcodeproj
```

In Xcode, set your signing team on the `LocalLLMBench` target, then build & run on a real device. The MLX models download from Hugging Face on first use; Apple FM is built into the OS.

## Notes on the metrics

- **TTFT** (time-to-first-token) and **total time** are wall-clock and exact for all three models.
- **Tokens generated** and **tokens/sec** are exact for the MLX models (reported by `GenerateCompletionInfo`). For **Apple FM**, the framework does not expose token counts; we approximate at 4 chars/token so the column is still comparable. Treat Apple FM tok/s as ≈, not absolute.
- Quality is **self-rated** (1–5 stars, tap a star to set, tap again to clear). It is not persisted between launches.

## Layout

```
LocalLLMBench/
├── LocalLLMBenchApp.swift      # @main
├── ContentView.swift            # TabView
├── Backends/
│   ├── LLMBackend.swift         # protocol + GenerationStats
│   ├── ModelRegistry.swift      # ModelID enum + shared registry
│   ├── AppleFMBackend.swift     # FoundationModels wrapper
│   └── MLXBackend.swift         # mlx-swift-lm wrapper (Qwen + Gemma)
├── Views/
│   ├── ChatView.swift
│   └── TestView.swift
├── ViewModels/
│   ├── ChatViewModel.swift
│   └── BenchmarkViewModel.swift
└── Resources/
    ├── Info.plist
    └── LocalLLMBench.entitlements    # increased-memory-limit for MLX
```

## Swapping models

Change the Hugging Face IDs in `Backends/ModelRegistry.swift`. mlx-swift-lm picks the model architecture automatically from the config, so any 4-bit Qwen 3 / Qwen 3.5 / Gemma 3 / Gemma 4 model on `mlx-community` should work.
