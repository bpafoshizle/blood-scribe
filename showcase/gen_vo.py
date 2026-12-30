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
    ("vo_08",  "am_michael", 0.98, 0.0, "No GPU. No matrix ops. Pure Blood on a Pi 4. Blood Scribe."),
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

# Synthesize octave-dropped "PURE BLOOD" emphasis into vo_08_blood.wav (2.460..3.080 s span)
vo08 = os.path.join(OUT_DIR, "vo_08.wav")
vo08_blood = os.path.join(OUT_DIR, "vo_08_blood.wav")
pre_w = os.path.join(OUT_DIR, "_pre.wav")
raw_w = os.path.join(OUT_DIR, "_blood_raw.wav")
deep_w = os.path.join(OUT_DIR, "_blood_deep.wav")
post_w = os.path.join(OUT_DIR, "_post.wav")
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", vo08, "-ss", "0", "-to", "2.460", "-c:a", "pcm_s16le", pre_w], check=True)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", vo08, "-ss", "2.460", "-to", "3.080", "-c:a", "pcm_s16le", raw_w], check=True)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", vo08, "-ss", "3.080", "-c:a", "pcm_s16le", post_w], check=True)
fc = (
    "[0:a]rubberband=pitch=0.52:tempo=0.84:formant=shifted:pitchq=quality,"
    "equalizer=f=90:t=q:w=1.1:g=5.0,lowpass=f=3000,volume=1.22[deep];"
    "[0:a]rubberband=pitch=0.76:tempo=0.84:formant=preserved:pitchq=quality,"
    "highpass=f=240,volume=0.46[mid];"
    "[deep][mid]amix=inputs=2:duration=longest:normalize=0,"
    "apad=pad_dur=0.07,aecho=0.88:0.78:32|64:0.18|0.09,"
    "afade=t=in:st=0:d=0.010,afade=t=out:st=0.72:d=0.07,alimiter=limit=0.92[out]"
)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw_w, "-filter_complex", fc, "-map", "[out]", "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le", deep_w], check=True)
subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", pre_w, "-i", deep_w, "-i", post_w, "-filter_complex", "[0:a][1:a][2:a]concat=n=3:v=0:a=1[a]", "-map", "[a]", "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le", vo08_blood], check=True)
for tmp_w in (pre_w, raw_w, deep_w, post_w):
    os.remove(tmp_w)

with open(os.path.join(OUT_DIR, "timing.json"), "w") as f:
    json.dump(meta, f, indent=2)
