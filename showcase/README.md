# Blood-Scribe Showcase Film v2 (Bloodshot — Blood / Hex Cinema Edition)

A 57.5-second, 1080p60 voice-driven showcase film written in pure Blood for [`anomalyco/bloodshot`](https://github.com/anomalyco/bloodshot), combining:

- **Real Kokoro-82M MLX Voiceover (`gen_vo.py`):** First-person studio narration (`am_michael`) auto-ducking a 124 BPM D-minor groove via `MixGraph.add_voice`, plus **simultaneous stereo-panned D&D dialogue** (`Thorin` left `-0.62`, `Lyra` right `+0.62`) proving multi-speaker overlap live in your ears.
- **Audio-Reactive Glowing Waveforms:** Real 60 fps RMS envelopes extracted directly from the Kokoro-82M WAVs drive smooth rounded `Sketch` equalizer bars under `CinemaGrade.crimson_halation()`.
- **High-Contrast Editorial Grammar (Zero SaaS Cards, Zero Dull Bar Charts):**
  - Velvet obsidian + glowing red condensed serif (`Georgia Bold` / `Georgia Italic` via `FaceTable` + `LayerTransform` horizontal squeeze)
  - Full-bleed blood-red impact slaps (`UNSUPPORTED.`, `PROVED.`, `TABLETOP CHAOS.`)
  - Kinetic fault-injection rail (`INJECTED BUG` slamming into `SPEC.CONFORM` -> `DRIFT CAUGHT.`)
  - Warm editorial cream (`#F5EDE0`) **true area-proportional nested squares**: `blood-scribe` (`53 MiB` full neural STT + matrix math) nested literally *inside* the `93 MiB` TypeScript Discord bot square.
  - **3D MetalRT + OIDN Path-Traced D20 Finale:** Beveled dragon-blood & burnished-gold regular icosahedron rolling into a brushed-brass tray beside live dual overlapping waveforms and `[00:00:25]` Markdown output.

## Render from Source (Apple Silicon macOS)

1. Generate the 14 local Kokoro-82M 48 kHz stereo voiceover WAVs into `<bloodshot>/target/vo/`:

```sh
uv run --python 3.12 \
  --with mlx-audio --with soundfile --with misaki --with espeakng-loader \
  --with phonemizer-fork --with num2words --with spacy \
  --with "en-core-web-sm @ https://github.com/explosion/spacy-models/releases/download/en_core_web_sm-3.8.0/en_core_web_sm-3.8.0-py3-none-any.whl" \
  python3 gen_vo.py /path/to/bloodshot/target/vo
```

2. Build, verify, and render inside [`anomalyco/bloodshot`](https://github.com/anomalyco/bloodshot):

```sh
cp blood_scribe_showcase.blood /path/to/bloodshot/src/examples/flagship/blood_scribe_showcase.blood
cd /path/to/bloodshot
./scripts/bloodshot setup
./scripts/bloodshot verify blood_scribe_showcase --json
BLOODSHOT_DENOISE=oidn ./scripts/bloodshot render blood_scribe_showcase target/blood_scribe_showcase_v2.mp4 --backend ffmpeg --preset print
```

## Verification & QA Summary

- **CPU Verifier (`--lint`):** `CLEAN` across all 3,450 frames (`0` findings, `0` word collisions, `0` overflow, `0` contrast defects, `0` oscillations).
- **Decoded Picture QA (`bloodshot qa`):** `passed: true`, `1920×1080 @ 60 fps`, `3,450` frames, `57.500 s`, BT.709 color tags, `0` WCAG 2.3.1 flash violations (`0` flash warnings on the 3D D20 and red slaps).
- **Decoded Audio QA (`bloodshot qa`):** `passed: true` on all 11 checks (`-16.51 LUFS`, `-1.65 dBTP`, `0` clipped samples, `0` clicks, silent SOF/EOF).
