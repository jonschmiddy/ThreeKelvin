"""The material reveal's tick (Jon, Nov 28: "just the tick as things are flying by").

The Material Reveal Round 2 page's WebAudio tick, baked: a square wave at 1500 Hz, 30 ms, its gain
falling exponentially to silence, very quiet. The reveal plays it once per item passing, pitched for
the plinko's pins and the needle's bands, and no faster than one per 38 ms (`Audio.play`'s limit).

    python3 reveal_tick.py   # -> ../assets/audio/sfx/reveal_tick.wav
"""
import math
import os
import struct
import wave

RATE = 44100
FREQ = 1500.0
DUR = 0.030
# the page's gain was .025 on a full-scale square; this is the peak, about -24 dBFS
PEAK = 0.063
TAIL = 0.0001


def main():
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "sfx", "reveal_tick.wav")
    n = int(RATE * (DUR + 0.02))
    frames = bytearray()
    for i in range(n):
        t = i / RATE
        if t > DUR:
            v = 0.0
        else:
            env = PEAK * math.pow(TAIL / PEAK, t / DUR)
            v = env * (1.0 if math.sin(2.0 * math.pi * FREQ * t) >= 0.0 else -1.0)
        frames += struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767))
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(bytes(frames))
    print("wrote", os.path.normpath(out))


if __name__ == "__main__":
    main()
