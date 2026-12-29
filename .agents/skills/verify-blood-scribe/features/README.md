# `blood-scribe` Feature Verification Map

Each file documents one user-facing surface of `blood-scribe` and how to verify it end-to-end:

| Feature | Surface | Doc |
|---|---|---|
| Framed TCP Ingest & Auth | `blood-scribe serve` (`0x01`–`0x06`, `0x81`–`0x86`) | [`tcp-ingest.md`](tcp-ingest.md) |
| Offline Multi-Speaker Opus & PCM Replay | `blood-scribe gen-fixture` / `replay` | [`opus-and-pcm-replay.md`](opus-and-pcm-replay.md) |
| STT Multipart HTTP, Failover & Markdown Sink | `OpenAiHttp` (`libcurl` FFI) + `MarkdownFormatter` + `FileDirSink` | [`stt-failover-and-markdown.md`](stt-failover-and-markdown.md) |
| Pi 4 ARMv8.0-A Safe Container Build | Multi-stage `Dockerfile` (`BLOOD_CPU=generic` + zero-LSE check) | [`pi4-arm64-container.md`](pi4-arm64-container.md) |
