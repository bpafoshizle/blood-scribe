# Feature: Framed TCP Ingest & Auth (`blood-scribe serve`)

## User Path
1. Start `blood-scribe serve --bind 127.0.0.1:0` with `BLOOD_SCRIBE_AUTH_TOKEN` set.
2. Attempt `0x01 session_start` with a mismatched token -> engine returns `0x84 error` (`code: "unauthorized"`, `fatal: true`) and closes.
3. Connect with the valid token -> engine responds `0x81 session_ack`, answers `0x06 ping` with `0x86 pong`, accepts `0x02 speaker_meta`, raw binary `0x03 audio_frame`, and `0x04 speaker_silence`, streams `0x82 segment_ready`, and returns `0x83 session_result` after draining all STT workers on `0x05 session_end`.

## Automated Drive
`.agents/skills/verify-blood-scribe/scripts/verify-e2e.sh` (step 3) and `blood test src/pipeline_tests.blood`.

## Pass Criteria
- Unauthorized token fails closed (`code == "unauthorized"`).
- `session_result.utterance_count >= 2` and `live_segments >= 2` for the 2-speaker Opus fixture.
- `SIGTERM` terminates the server with exit code `0`.
