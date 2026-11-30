"""The dialogue voice blips [Sir, 2026-11-30]: one short sound per few letters, no recorded speech. Synthesized here
(original, no samples), so they can be retuned and rebuilt:

    python tools/make_voice_blips.py

grimoire_blip.wav  a soft, warm bronze chime with a faint page-tick at its start: mid-high, ~55 ms, quick attack,
                   short decay. Gentle enough at the typewriter's 45 letters a second (a blip every 2nd letter).
narrator_tick.wav  the narrator's: the same recipe, lower, plainer (one partial) and softer, ~40 ms.

The tuning lives in VOICES below; playback volume, pitch and spacing per speaker are in data/tutorial/tutorial_voices.json.
"""
import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio", "voice")

# Each voice: length (s), attack (s), decay time constant (s), partials [(frequency Hz, level)], the page-tick's
# level (a burst of soft filtered noise at the start), peak level (0..1).
VOICES = {
    "grimoire_blip": {"length": 0.055, "attack": 0.002, "decay": 0.013,
                      # a bronze bell's inharmonic partials over a 1.1 kHz fundamental: warm, mid-high
                      "partials": [(1100.0, 1.0), (2970.0, 0.32), (5940.0, 0.08), (550.0, 0.18)],
                      "tick": 0.18, "peak": 0.42},
    "narrator_tick": {"length": 0.040, "attack": 0.002, "decay": 0.009,
                      "partials": [(620.0, 1.0), (1240.0, 0.12)],
                      "tick": 0.10, "peak": 0.26},
}


def render(v, seed=7):
    rnd = random.Random(seed)
    n = int(v["length"] * RATE)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / v["attack"]) * math.exp(-max(0.0, t - v["attack"]) / v["decay"])
        tone = sum(level * math.sin(2.0 * math.pi * f * t) for f, level in v["partials"])
        tone /= sum(level for _, level in v["partials"])
        # the page-tick: noise through a one-pole low-pass, only in the first 4 ms
        lp += 0.35 * (rnd.uniform(-1.0, 1.0) - lp)
        tick = lp * v["tick"] * math.exp(-t / 0.0015) if t < 0.004 else 0.0
        out.append((tone * env + tick) * v["peak"])
    # a 2 ms fade at the end: no click when it stops
    fade = int(0.002 * RATE)
    for k in range(fade):
        out[n - 1 - k] *= k / fade
    return out


def write(path, samples):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, v in VOICES.items():
        s = render(v)
        write(os.path.join(OUT, name + ".wav"), s)
        print(name, "%d ms, peak %.2f" % (len(s) * 1000 // RATE, max(abs(x) for x in s)))
