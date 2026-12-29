# Feature: Raspberry Pi 4 ARMv8.0-A Safe Container Build

## User Path
Build `Dockerfile` for `linux/arm64` with `BLOOD_CPU=generic` so the compiled binary executes cleanly on Cortex-A72 (ARMv8.0-A, Raspberry Pi 4) without `SIGILL`, while remaining portable to Pi 5.

## Automated Drive
`.agents/skills/verify-blood-scribe/scripts/verify-e2e.sh --docker`

## Pass Criteria
- `blood-0.0.26-linux-arm64.tar.gz` SHA-256 verification succeeds.
- `Dockerfile` `objdump -d` gate prints `arm64 dotprod count: 0, unguarded LSE count: 0`.
- In-container `blood-scribe gen-fixture` + `blood-scribe replay` emits valid attributed Markdown and exits `0`.
