# Blood-Scribe Showcase Film (Bloodshot)

A 46-second, 1080p60 deterministic showcase film written in pure Blood for [`anomalyco/bloodshot`](https://github.com/anomalyco/bloodshot), highlighting:

1. **Act 1 — Pure-Blood Core on Unsupported Pi 4 (`0.0–12.0 s`):** Running `blood-scribe` + vendored `blood-stt` (TinyASR + Silero VAD) on a Cortex-A72 ARMv8.0-A Raspberry Pi 4 via `BLOOD_CPU=generic` and `SDOT=false` (`1.7 MB` native ARM64 ELF, `31 MB` model, `0` Python/PyTorch/Cloud runtimes, `0` `std.Unsafe`).
2. **Act 2 — Built-in Formal Verification (`12.0–21.5 s`):** `UtteranceSegmenter` statechart (`Idle → Collecting → Ended`), `pkg/verify` `Spec.explore`, `Spec.liveness`, mutation-gated `Spec.conform` (`conform.drift` detection → `Proof.Proved`), 200-trial shrinking wire property tests, and the `objdump -d` ARMv8.0-A gate (`34/34 PASS`).
3. **Act 3 — Discord DAVE E2EE & Live Pi 4 Footprint (`21.5–33.0 s`):** Thin Node 22 DAVE E2EE voice adapter streaming raw Opus frames to `pi-node-1..5`, with the live memory comparison: **`blood-scribe` (`53 MiB` idle / `71 MiB` steady / `98.5 MiB` peak) uses less RAM than the TypeScript Discord bot (`93 MiB`)** with 0 leaks across a 10-session soak.
4. **Act 4 — Tabletop D&D Finale (`33.0–46.0 s`):** MetalRT path-traced dragon-blood & burnished-gold 3D D20 rolling into a brushed-brass tray beside a live overlapping multi-speaker tabletop chronicle (`[00:00:25]` simultaneous turns captured cleanly into Markdown + Postgres).

## Render from Source

Requires a local checkout of [`anomalyco/bloodshot`](https://github.com/anomalyco/bloodshot) on Apple Silicon macOS (MetalRT + OIDN):

```sh
cp blood_scribe_showcase.blood /path/to/bloodshot/src/examples/flagship/blood_scribe_showcase.blood
cd /path/to/bloodshot
./scripts/bloodshot setup
./scripts/bloodshot verify blood_scribe_showcase --json
BLOODSHOT_DENOISE=oidn ./scripts/bloodshot render blood_scribe_showcase target/blood_scribe_showcase.mp4 --backend ffmpeg --preset print
```

## Verification & QA Summary

- **CPU Verifier (`--lint`):** `CLEAN` across all 2,760 frames (`0` findings, `0` word collisions, `0` contrast issues, `min_font_pt: 11.0`, `max_shutter_step_px: 1.47`).
- **Decoded Picture QA (`bloodshot qa`):** `passed: true`, `1920×1080 @ 60 fps`, `2,760` frames, `46.000 s`, BT.709 color tags, `0` WCAG 2.3.1 flash violations.
- **Decoded Audio QA (`bloodshot qa`):** `passed: true` on all 11 checks (`-16.52 LUFS`, `-1.45 dBTP`, `0` clipped samples, `0` clicks, silent SOF/EOF).
