<p align="center">
  <img src="assets/icon.png" alt="blood-scribe icon" width="180" />
</p>

<h1 align="center">blood-scribe</h1>

<p align="center">
  A standalone, modular multi-stream speech transcription engine written in <a href="https://github.com/anomalyco/blood">Blood</a> (<code>v0.0.26</code>).
</p>

`blood-scribe` accepts concurrent, multi-speaker audio streams (Opus or raw PCM) over a framed TCP protocol or from standalone fixture files, isolates per-speaker utterances, transcribes them via a concurrent STT worker pool, and renders speaker-attributed Markdown Transcript Artifacts with YAML frontmatter.

See [GLOSSARY.md](GLOSSARY.md) for canonical domain terms.

## Architecture

`blood-scribe` is organized around five explicit module seams:

1. **Ingest Adapter** ([src/server.blood](src/server.blood), [src/replay.blood](src/replay.blood))
   - `serve`: Framed TCP server accepting concurrent Recording Sessions (`scope`/`fork`), heartbeat `ping`/`pong`, optional shared-token authentication, live `segment_ready` events, and graceful `SIGINT`/`SIGTERM` shutdown.
   - `replay`: Offline CLI fixture replayer feeding wire-framed Opus or PCM fixture files directly through the full pipeline without TCP.
2. **Codec Decoder** ([src/opus_ffi.blood](src/opus_ffi.blood), [src/codec.blood](src/codec.blood))
   - `OpusDecoder`: Safe `libopus` C FFI (`opus_decoder_create(16000, 1, ...)`) decoding 48 kHz stereo/mono Opus frames directly into 16 kHz mono `i16` PCM, one decoder handle per Speaker Track, with zero `std.Unsafe`.
   - `PcmS16LeDecoder`: Signed 16-bit little-endian PCM passthrough and downmix/decimation to 16 kHz mono.
3. **Utterance Segmenter** ([src/segmenter.blood](src/segmenter.blood))
   - Per-Speaker Track accumulator enforcing silence gap splitting, trailing low-energy splitting, explicit `speaker_silence` closure, minimum duration and RMS energy gating, soft splitting on low-energy dips, hard max-duration cap, and clean `session_end` flush.
4. **STT Backend** ([src/stt.blood](src/stt.blood), [src/wav.blood](src/wav.blood), [csrc/curl_shim.c](csrc/curl_shim.c))
   - Bounded `std.sync.Channel` decoupling socket ingest/decode from a fixed pool of blocking STT worker tasks.
   - Pure-Blood 44-byte RIFF/WAVE PCM16 encoder.
   - `OpenAiHttp`: Minimal C11 `libcurl` multipart/form-data POST shim (zero `std.Unsafe` in Blood) supporting ordered primary + fallback endpoints, `verbose_json` hallucination filtering (`no_speech_prob`, `compression_ratio`, short phantom outros), and plain JSON fallback.
   - `MockStt`: Deterministic offline backend (`STT_BACKEND=mock`) for testing and CI.
5. **Output Formatter & Sink** ([src/formatter.blood](src/formatter.blood))
   - `MarkdownFormatter`: YAML frontmatter, chronological ordering by `(start_ms, speaker_id, seq)`, consecutive same-speaker merging (`< 2000 ms` with no intervening speaker), and relative `[HH:MM:SS]` timestamps.
   - Delivers `0x83 session_result` over TCP and optionally writes `<session_id>.md` to `BLOOD_SCRIBE_OUTPUT_DIR`.

## Wire Protocol

Single persistent TCP connection per Recording Session. Every message uses a big-endian length-prefixed frame envelope:

```
[u32_be frame_len][u8 msg_type][payload]
```

- `frame_len = 1 + payload.len()`, maximum `16_777_216` bytes (16 MiB).
- Client → Engine: `0x01 session_start` (JSON), `0x02 speaker_meta` (JSON), `0x03 audio_frame` (binary: `[u64_be timestamp_ms][u32_be seq][u16_be speaker_id_len][utf8 speaker_id][raw_codec_bytes]`), `0x04 speaker_silence` (JSON), `0x05 session_end` (JSON), `0x06 ping` (JSON).
- Engine → Client: `0x81 session_ack` (JSON), `0x82 segment_ready` (JSON), `0x83 session_result` (JSON), `0x84 error` (JSON), `0x86 pong` (JSON).

## Configuration

| Environment Variable | Default | Description |
|---|---|---|
| `BLOOD_SCRIBE_BIND` | `0.0.0.0:7474` | TCP listen address (`--bind` overrides) |
| `BLOOD_SCRIBE_AUTH_TOKEN` | _(unset)_ | Optional shared token checked on `session_start` |
| `BLOOD_SCRIBE_STT_WORKERS` | `4` | Fixed STT worker pool size per session |
| `BLOOD_SCRIBE_OUTPUT_DIR` | _(unset)_ | Optional directory for writing `<session_id>.md` |
| `BLOOD_SCRIBE_SILENCE_MS` | `650` | Silence gap / trailing silence split threshold (ms) |
| `BLOOD_SCRIBE_MIN_UTTERANCE_MS` | `300` | Minimum utterance duration to keep (ms) |
| `BLOOD_SCRIBE_MIN_RMS` | `150` | Minimum PCM16 RMS energy floor (out of 32768) |
| `BLOOD_SCRIBE_MAX_UTTERANCE_MS` | `25000` | Hard maximum utterance length (ms) |
| `BLOOD_SCRIBE_SOFT_SPLIT_MS` | `20000` | Soft split threshold on low-energy dip (ms) |
| `STT_BACKEND` | `openai` | `openai` (HTTP) or `mock` (deterministic offline) |
| `STT_PRIMARY_URL` / `STT_API_URL` | `https://api.groq.com/openai/v1/audio/transcriptions` | Primary OpenAI-compatible transcription URL |
| `STT_PRIMARY_MODEL` / `STT_MODEL` | `whisper-large-v3-turbo` | Primary model identifier |
| `STT_PRIMARY_API_KEY` / `STT_API_KEY` / `GROQ_API_KEY` | _(empty)_ | Bearer token (omitted when empty for local LAN servers) |
| `STT_PRIMARY_CONNECT_TIMEOUT_MS` | `3000` | Connect timeout for primary endpoint (ms) |
| `STT_PRIMARY_TOTAL_TIMEOUT_MS` | `30000` | Total request timeout for primary endpoint (ms) |
| `STT_FALLBACK_URL` | _(unset)_ | Optional failover endpoint URL |
| `STT_FALLBACK_MODEL` | `whisper-large-v3-turbo` | Failover model identifier |
| `STT_FALLBACK_API_KEY` | `$GROQ_API_KEY` | Failover Bearer token |
| `STT_LANGUAGE` | _(unset)_ | Optional ISO-639-1 language hint |

## Build & Usage

### Local (macOS / Linux)

Requires Blood `0.0.26`, Clang 16+, `libopus`, and `libcurl`:

```sh
blood check --all-errors
blood lint
blood test
blood build --release -o ./blood-scribe
```

Run standalone offline fixture generation & replay:

```sh
./blood-scribe gen-fixture ./demo.fixture --codec opus
STT_BACKEND=mock ./blood-scribe replay ./demo.fixture
```

Start the TCP server:

```sh
STT_BACKEND=mock ./blood-scribe serve --bind 127.0.0.1:7474
```

### Docker

```sh
docker build --platform linux/arm64 -t blood-scribe:local .
docker run --rm -e STT_BACKEND=mock -p 7474:7474 blood-scribe:local
```
