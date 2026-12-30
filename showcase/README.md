# Blood-Scribe Showcase Film v7 & Icon (Bloodshot — 3D Tabletop Miniatures + Mirror-Water Edition)

A 62.0-second, 1080p60 voice-driven showcase film and standalone 1024×1024 emblem icon written in pure Blood for [`anomalyco/bloodshot`](https://github.com/anomalyco/bloodshot), combining:

- **Stylized 3D Tabletop Miniatures (`props_party.blood`):** Painted-resin Paladin (armor, pauldrons, helm crest, gold kite shield, broadsword), Mage (pointed wizard hat, glowing amber crystal staff), Rogue (sculpted cowl hood, crimson sash, twin daggers), and the signature **Red-Robed Scribe** (SDF-carved hooded cowl with shadowed interior, parchment scroll with crimson script lines, animated glowing golden calligraphic quill, and three concentric crimson acoustic soundwave halo rings).
- **Stylized 3D Hardware & Tech Props (`props_hw.blood`):**
  - **Modeled Raspberry Pi 4** (emerald solder-mask PCB, aluminum Cortex-A72 SoC, Ethernet/USB-A/USB-C/micro-HDMI ports, 40 gold GPIO pins, emissive red/emerald status LED) crashing red on `SIGILL · EXIT 132` and lighting up emerald on `BLOOD_CPU=generic`.
  - **Dual-Fan GPU**, **Gold-Pinned NPU**, **SDF-Sculpted Cloud**, **3×3 Matrix Cube Grid**, and **Coiled SDF Python Serpent**, each struck through with glowing 3D crimson slashes on the spoken beat.
- **Tavern Victory Finale & Real Stereo Overlap (`main.blood`):** The same Paladin, Mage, and Rogue celebrating victory with raised mugs around a walnut tavern table with a MetalRT dragon-blood & gold D20 and candle, while the Red-Robed Scribe sits beside them writing as `Thorin` (left `-0.62`) and `Lyra` (right `+0.62`) talk simultaneously over `[00:00:25]`.
- **High-Contrast Editorial Beats & 3D MetalRT `PURE BLOOD` Mirror-Water Drop:** Full-bleed blood-red impact slaps (`UNSUPPORTED.`, `PROVED.`, `TABLETOP CHAOS.`), `SIGILL` music-drop silence, formal verification fault-injection rail (`DRIFT CAUGHT.`), editorial cream (`#F5EDE0`) area-proportional nested memory squares (`53 MiB` `blood-scribe` inside `93 MiB` TypeScript Discord bot), a crisp 3-beat setup (`NO GPU. / NO MATRIX OPS. / ALL ON A PI 4.`) → 0.4 s silence → punchy ~1 s octave-dropped **`PURE BLOOD.`** vocal + sub-drum/BraamHorn boom carried across 2.55 s by a **3D MetalRT glowing ruby `PURE BLOOD` sign standing on a `DynamicMesh3D` obsidian mirror-water floor** whose inverted reflection breaks outward into physical concentric crimson ripples, dissolving smoothly into a quiet lingering 4.35 s 3D `BLOOD-SCRIBE` emblem finale underscored by a resonant bowed bronze gong and D-fifth brass chord.
- **Standalone 1024×1024 Emblem Icon (`blood_scribe_icon.blood` → `blood_scribe_icon.png` / `../assets/icon.png`):** Path-traced MetalRT + OIDN Red-Robed Scribe emblem with balanced obsidian margins for repo, Discord avatar, and app icons.

## Render from Source (Apple Silicon macOS)

1. Generate the 14 local Kokoro-82M 48 kHz stereo voiceover WAVs into `<bloodshot>/target/vo/`:

```sh
uv run --python 3.12 \
  --with mlx-audio --with soundfile --with misaki --with espeakng-loader \
  --with phonemizer-fork --with num2words --with spacy \
  --with "en-core-web-sm @ https://github.com/explosion/spacy-models/releases/download/en_core_web_sm-3.8.0/en_core_web_sm-3.8.0-py3-none-any.whl" \
  python3 gen_vo.py /path/to/bloodshot/target/vo
```

2. Build, verify, and render the showcase film and icon inside [`anomalyco/bloodshot`](https://github.com/anomalyco/bloodshot):

```sh
cp -r blood_scribe_showcase /path/to/bloodshot/src/examples/flagship/
cp blood_scribe_icon.blood /path/to/bloodshot/src/examples/flagship/
cd /path/to/bloodshot
./scripts/bloodshot setup
./scripts/bloodshot verify blood_scribe_showcase --json
BLOODSHOT_DENOISE=oidn ./scripts/bloodshot render blood_scribe_showcase target/blood_scribe_showcase_v3.mp4 --backend ffmpeg --preset print

./scripts/bloodshot verify blood_scribe_icon
BLOODSHOT_DENOISE=oidn ./target/blood_scribe_icon --stills target/icon --at f0
```

## Verification & QA Summary (v7)

- **CPU Verifier (`--lint`):** `CLEAN` across all 3,720 frames (`0` findings, `0` warnings, `0` word collisions, `0` overflow, `0` contrast defects, `0` oscillations).
- **Decoded Picture QA (`bloodshot qa`):** `passed: true`, `1920×1080 @ 60 fps`, `3,720` frames, `62.000 s`, BT.709 color tags, `0` WCAG 2.3.1 flash violations (`1` small-patch warning on the crimson water ripples at `0.033` area frac), `0` black head/tail frames.
- **Decoded Audio QA (`bloodshot qa`):** `passed: true` on all 11 checks (`-16.53 LUFS`, `-1.65 dBTP`, `0` clipped samples, `0` clicks, silent SOF `-92.71 dBFS` / EOF `-93.05 dBFS`).
