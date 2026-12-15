"""Generate the original CC0 gym audio using only the Python standard library."""
from pathlib import Path
import math
import random
import struct
import wave

OUT = Path(__file__).resolve().parents[1] / "game/assets/audio"
RATE = 22050
TAU = math.tau


def render(name, seconds, sample):
    rng = random.Random(172)
    low = 0.0
    data = bytearray()
    for i in range(round(seconds * RATE)):
        t = i / RATE
        low = low * 0.94 + rng.uniform(-1, 1) * 0.06
        # Fade both ends so the seam and one-shot tails are quiet.
        fade = min(1, t / 0.012, (seconds - t) / 0.025)
        value = sample(t, low) * fade
        data.extend(struct.pack("<h", round(32767 * max(-1, min(1, value)))))
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / (name + ".wav")), "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        file.writeframes(data)


def tone(hz, t):
    return math.sin(TAU * hz * t)


render("room", 4, lambda t, n: n * 0.9 + 0.045 * tone(94, t))
render("step", 0.16, lambda t, n: math.exp(-29*t) * (0.48*tone(95-120*t, t) + n))
render("motor", 1, lambda t, n: (0.23*tone(82,t) + n*0.65) * (0.72+0.25*tone(2,t)))
render("pedal", 1, lambda t, n: (n*0.9+0.12*tone(180,t)) * (0.55+0.45*tone(2,t)))
render("row", 2, lambda t, n: n*2 * (0.5-0.5*tone(0.5,t))**2)
render("coin", 0.32, lambda t, n: 0.34*math.exp(-13*t)*tone(988,t) + (0.36*math.exp(-15*(t-0.07))*tone(1480,t-0.07) if t>0.07 else 0))
render("tap", 0.08, lambda t, n: math.exp(-57*t)*(0.29*tone(560,t)+0.2*n))


def bell(hz, t, decay=6.0):
    """Soft bell: fundamental plus a quiet octave, fading out."""
    return math.exp(-decay*t) * (0.6*tone(hz, t) + 0.18*tone(hz*2, t) + 0.08*tone(hz*3, t))


def notes(steps, gap, t, volume, decay=6.0):
    """Arpeggio: each frequency in `steps` starts `gap` seconds after the last."""
    value = 0.0
    for i, hz in enumerate(steps):
        start = i * gap
        if t >= start:
            value += bell(hz, t - start, decay)
    return value * volume


# Goal reached: three rising notes. Level up: a longer major fanfare.
render("chime", 0.9, lambda t, n: notes([784, 988, 1175], 0.09, t, 0.32))
render("fanfare", 1.6, lambda t, n: notes([523, 659, 784, 1047, 1319], 0.11, t, 0.26, 3.2))
# Furniture set down: a soft low thump with a little wood knock.
render("place", 0.28, lambda t, n: math.exp(-18*t)*(0.55*tone(70+40*math.exp(-30*t), t) + 0.25*n) + 0.12*math.exp(-60*t)*tone(420, t))
# Free weights: a metal clink every second over a quiet room tail.
render("clank", 1.2, lambda t, n: 0.3*math.exp(-22*(t % 1.2))*(tone(1800, t)+0.6*tone(2650, t)+0.4*n) + 0.05*n)


def music():
    """Loop suave de 8 compases: acordes de piano eléctrico, bajo y percusión leve."""
    beat = 60 / 84
    length = round(32 * beat * RATE)
    mix = [0.0] * length
    rng = random.Random(84)

    def note(start, seconds, hz, gain, decay, partials):
        first = round(start * RATE)
        for i in range(round(seconds * RATE)):
            t = i / RATE
            env = min(1, t / 0.012) * math.exp(-decay * t) * min(1, (seconds - t) / 0.06)
            value = sum(g * math.sin(TAU * hz * m * t) for m, g in partials)
            # Las colas dan la vuelta al inicio: la unión no se oye.
            mix[(first + i) % length] += gain * env * value

    def midi(n):
        return 440 * 2 ** ((n - 69) / 12)

    keys = [(1, 1.0), (2, 0.28), (3, 0.07)]
    bass = [(1, 1.0), (2, 0.2)]
    chords = [(45, [60, 64, 67, 71]), (41, [60, 64, 65, 69]), (48, [59, 64, 67, 71]), (43, [59, 62, 65, 69])]
    melody = [(0, 76), (1.5, 79), (3, 74), (8, 72), (9.5, 76), (11, 69), (16, 71), (17.5, 74), (19, 79), (24, 77), (25.5, 74), (27, 71)]
    for i, (root, tones) in enumerate(chords):
        bar = i * 8
        for hit, strength in ((0, 1.0), (2.5, 0.6), (4, 0.85), (6.5, 0.55)):
            for k, tone_number in enumerate(tones):
                note((bar + hit) * beat + k * 0.012, 2.2, midi(tone_number), 0.05 * strength, 1.5, keys)
        for hit, offset in ((0, 0), (3, 0), (4, 7), (6, 0)):
            note((bar + hit) * beat, 0.9, midi(root - 5 + offset if offset else root), 0.12, 2.2, bass)
    for start, number in melody:
        note(start * beat, 1.6, midi(number), 0.045, 1.9, keys)
    for step in range(64):
        start = round(step * beat / 2 * RATE)
        loud = 0.018 if step % 2 else 0.008
        for i in range(round(0.05 * RATE)):
            mix[(start + i) % length] += loud * rng.uniform(-1, 1) * math.exp(-70 * i / RATE)
    for step in range(0, 32, 2):
        note(step * beat, 0.22, 58, 0.16, 16, [(1, 1.0)])
    peak = max(abs(v) for v in mix)
    data = b"".join(struct.pack("<h", round(26000 * v / peak)) for v in mix)
    with wave.open(str(OUT / "music.wav"), "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        file.writeframes(data)


music()
