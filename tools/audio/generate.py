"""Maakt alle geluiden opnieuw: python tools/audio/generate.py

Uitvoer: assets/audio/<Naam>.ogg (deze bestanden upload je naar Roblox).
Nodig: Python 3 met numpy en scipy, en ffmpeg.
"""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import anime_music  # noqa: E402
import anime_sfx  # noqa: E402
import creatures  # noqa: E402
import sfx  # noqa: E402
from synth import SR, fade, normalize, trim_silence  # noqa: E402

OUT = HERE.parent.parent / "assets" / "audio"


def write_ogg(name: str, x: np.ndarray, quality: int = 5) -> dict:
    OUT.mkdir(parents=True, exist_ok=True)
    pcm = np.clip(x, -1, 1)
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / f"{name}.wav"
        with wave.open(str(wav_path), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((pcm * 32767).astype("<i2").tobytes())
        ogg_path = OUT / f"{name}.ogg"
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path), "-c:a", "libvorbis", "-q:a", str(quality),
             "-map_metadata", "-1", str(ogg_path)],
            check=True,
        )
    return {"name": name, "seconds": round(len(x) / SR, 2), "bytes": ogg_path.stat().st_size}


def main() -> None:
    only = set(sys.argv[1:])
    manifest = []
    # v4 (anime) vervangt geluiden met dezelfde naam; de oude brainrot-lettergrepen vervallen.
    old_voices = {"VoiceBa", "VoiceTi", "VoiceKo", "VoiceLu", "VoiceMe"}
    v3 = {k: v for k, v in creatures.V3.items() if k not in old_voices}
    for name, fn in {**sfx.ALL, **v3, **anime_sfx.V4}.items():
        if only and name not in only:
            continue
        x = fade(normalize(trim_silence(fn())), 0.001, 0.02)
        manifest.append(write_ogg(name, x))
        print("sfx  ", manifest[-1])
    if not only or any(n.startswith("Music") for n in only):
        # Muziek is al samen genormaliseerd (lagen); geen fade, want hij moet naadloos loopen.
        for name, x in anime_music.build().items():
            manifest.append(write_ogg(name, x, 6))
            print("music", manifest[-1])
    if not only:
        (OUT / "manifest.json").write_text(json.dumps(manifest, indent=1))


if __name__ == "__main__":
    main()
