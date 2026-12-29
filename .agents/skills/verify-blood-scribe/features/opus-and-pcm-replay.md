# Feature: Offline Multi-Speaker Opus & PCM Replay

## User Path
Generate deterministic multi-speaker `.opusfix` (`opus` 48 kHz stereo -> `libopus` direct 16 kHz mono decode) and `.pcmfix` (`pcm_s16le` passthrough) fixtures and transcribe them directly via `blood-scribe replay` without any network or Discord dependency.

## Automated Drive
`.agents/skills/verify-blood-scribe/scripts/verify-e2e.sh` (step 2).

## Pass Criteria
- Both `replay-opus.md` and `replay-pcm.md` exit `0` and emit valid Obsidian YAML frontmatter (`type: voice-transcript`) with chronologically ordered speaker lines for both `Alice` and `Bob`.
