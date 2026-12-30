#!/usr/bin/env python3
"""Generate the 14 timed 48 kHz stereo Kokoro-82M voiceover WAVs for blood_scribe_showcase.blood."""
import json
import os
import subprocess
import sys
import numpy as np
import soundfile as sf
from mlx_audio.tts.utils import load_model

OUT_DIR = sys.argv[1] if len(sys.argv) > 1 else "target/vo"
os.makedirs(OUT_DIR, exist_ok=True)

model = load_model("mlx-community/Kokoro-82M-bf16")

CLIPS = [
    ("vo_01a", "am_michael", 1.04, 0.0, "I wanted my Dungeons and Dragons sessions transcribed on a Raspberry Pi 4."),
    ("vo_01b", "am_michael", 1.06, 0.0, "No GPU. No NPU. No cloud."),
    ("vo_02a", "am_michael", 1.04, 0.0, "One problem. Blood doesn't even support the Pi 4."),
    ("vo_02b", "am_michael", 1.05, 0.0, "First run crashed instantly. Illegal instruction."),
    ("vo_03a", "am_michael", 1.05, 0.0, "So I compiled it generic. No matrix ops. No Python."),
    ("vo_03b", "am_michael", 1.04, 0.0, "Just one point seven megabytes of pure Blood, speech recognition and all."),
    ("vo_04a", "am_michael", 1.05, 0.0, "Then I used Blood's own formal verifier to prove it."),
    ("vo_04b", "am_michael", 1.05, 0.0, "Injected a bug on purpose. Caught it dead on the first try."),
    ("vo_05a", "am_michael", 1.04, 0.0, "Here's the wild part. Running the full neural model takes fifty-three megabytes of RAM."),
    ("vo_05b", "am_michael", 1.02, 0.0, "The TypeScript Discord bot just forwarding audio? Ninety-three."),
    ("vo_06",  "am_michael", 1.04, 0.0, "Best of all, it handles tabletop chaos. Listen to two players talking at the exact same second."),
    ("vo_07_thorin", "am_fenrir", 1.06, -0.62, "Natural twenty! I'm charging straight at the altar!"),
    ("vo_07_lyra",   "af_bella",  1.06,  0.62, "Wait, stop! Don't step on the glowing rune trap!"),
    ("vo_08_setup",  "am_michael", 1.03, 0.0, "No GPU. No matrix ops. All on a Pi 4."),
    ("vo_08_pb_raw", "am_michael", 0.90, 0.0, "Pure Blood."),
]

meta = {}
for name, voice, speed, pan, text in CLIPS:
    chunks = []
    sr = 24000
    for res in model.generate(text=text, voice=voice, speed=speed, lang_code="a"):
        chunks.append(np.array(res.audio, dtype=np.float32).reshape(-1))
        sr = getattr(res, "sample_rate", 24000) or 24000
    audio = np.concatenate(chunks)
    nz = np.where(np.abs(audio) > 0.008)[0]
    if len(nz) > 0:
        pad = int(sr * 0.025)
        audio = audio[max(0, int(nz[0]) - pad) : min(len(audio), int(nz[-1]) + pad)]
    angle = (pan + 1.0) * 0.25 * np.pi
    stereo = np.stack([audio * float(np.cos(angle)), audio * float(np.sin(angle))], axis=1)
    raw_path = os.path.join(OUT_DIR, f"{name}_24k.wav")
    out_path = os.path.join(OUT_DIR, f"{name}.wav")
    sf.write(raw_path, stereo, sr, subtype="PCM_16")
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-i", raw_path, "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le", out_path],
        check=True,
    )
    os.remove(raw_path)
    meta[name] = {"path": out_path, "dur_ms": int(round(len(audio) * 1000.0 / sr)), "voice": voice, "pan": pan, "text": text}
    print(f"  {name:14s} {meta[name]['dur_ms']:5d} ms  ({voice})")

# Synthesize punchy ~1s crystal-clear octave-doubled "PURE BLOOD." into vo_08_pure_blood.wav
pb_raw = os.path.join(OUT_DIR, "vo_08_pb_raw.wav")
pb_out = os.path.join(OUT_DIR, "vo_08_pure_blood.wav")
fc = (
    "[0:a]rubberband=pitch=0.69:tempo=0.88:formant=preserved:pitchq=quality,"
    "highpass=f=120,equalizer=f=2300:t=q:w=1.2:g=4.5,equalizer=f=4500:t=q:w=1.4:g=2.5,volume=1.20[lead];"
    "[0:a]rubberband=pitch=0.50:tempo=0.88:formant=shifted:pitchq=quality,"
    "lowpass=f=900,equalizer=f=88:t=q:w=1.0:g=4.5,volume=0.90[sub];"
    "[lead][sub]amix=inputs=2:duration=longest:normalize=0,"
    "apad=pad_dur=0.28,aecho=0.90:0.82:38|82:0.20|0.10,"
    "afade=t=in:st=0:d=0.010,afade=t=out:st=0.92:d=0.24,alimiter=limit=0.94[out]"
)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", pb_raw, "-filter_complex", fc, "-map", "[out]", "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le", pb_out], check=True)

with open(os.path.join(OUT_DIR, "timing.json"), "w") as f:
    json.dump(meta, f, indent=2)
