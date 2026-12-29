# Feature: STT Multipart HTTP, Failover & Markdown Sink

## User Path
1. `OpenAiHttp` wraps 16 kHz mono PCM in a 44-byte RIFF/WAVE header and POSTs `multipart/form-data` via `csrc/curl_shim.c` (`libcurl`), failing over from primary to fallback URL on connect/5xx failure and stripping Whisper hallucinations (`no_speech_prob > 0.6`, `compression_ratio > 2.4`, `< 2 s` outro phrases).
2. `MarkdownFormatter` sorts segments by `(start_ms, speaker_id, seq)`, merges consecutive same-speaker turns `< 2000 ms` apart, and `FileDirSink` persists `<session_id>.md` when `BLOOD_SCRIBE_OUTPUT_DIR` is set.

## Automated Drive
`blood test src/stt_tests.blood src/formatter_tests.blood` and `.agents/skills/verify-blood-scribe/scripts/verify-e2e.sh` (verifies `FileDirSink` output matches `session_result.markdown` byte-for-byte).
