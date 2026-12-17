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
    """Pasos de luz · deep house, 120 BPM. Circular tails keep all 32 bars seamless."""
    beat = RATE // 2
    length = 128 * beat
    mix = [0.0] * length
    rng = random.Random(120)
    sin, exp = math.sin, math.exp

    def voice(start, duration, midi, gain, decay, attack=0.01, detune=1):
        first = round(start * beat)
        omega = TAU * 440 * 2 ** ((midi - 69) / 12) * detune
        for i in range(round(duration * RATE)):
            t = i / RATE
            env = min(1, t / attack, (duration - t) / 0.08) * exp(-decay * t)
            x = omega * t
            wavelet = sin(x) + 0.29 * sin(2*x) + 0.11 * sin(3*x) * exp(-4*t)
            mix[(first + i) % length] += gain * env * wavelet

    def noise(start, duration, gain, decay, hat):
        first = round(start * beat)
        low = 0
        for i in range(round(duration * RATE)):
            raw = rng.uniform(-1, 1)
            low += 0.54 * (raw - low)
            value = raw - low if hat else low
            mix[(first+i) % length] += gain * value * exp(-decay*i/RATE)

    # Dm9 / Bbmaj9 / Fmaj9 / C6/9
    chords = [(38, [53, 57, 60, 64]), (34, [53, 57, 60, 62]),
              (29, [52, 55, 57, 60]), (36, [52, 55, 57, 62])]
    for bar in range(32):
        at = bar * 4
        root, chord = chords[(bar // 2) % 4]
        bridge = 16 <= bar < 20
        for k, key in enumerate(chord):
            voice(at + .02*k, 2.35, key, .036, .69, .25, 1.002)
            for phase, velocity in ((.51, 1), (1.78, .63), (3.03, .46)):
                voice(at+phase+k*.009, .78, key+12, .042*velocity, 4.6)
        if not bridge:
            for phase, interval in ((.48, 0), (1.52, 0), (2.53, 12), (3.49, 0)):
                voice(at+phase, .29, root+interval, .174, 3.6)
            if bar % 2:
                voice(at+2.02, .19, root+7, .095, 6)
        if bar % 8 in (2, 3, 6, 7) or bridge:
            for phase, index in ((.25, 2), (1.5, 3), (2.77, bar % 2)):
                for echo in range(3):
                    voice(at+phase+.75*echo, .85, chord[index]+12, .063*(.38**echo), 4)
    for i in range(length):
        pulse = (i % beat) / RATE
        mix[i] *= 1 - .79 * exp(-11*pulse)
    for step in range(128):
        if not 64 <= step < 79 and step % 32 != 31:
            for i in range(round(.39*RATE)):
                t = i / RATE
                phase = 48*t + 2.65*(1-exp(-42*t))
                mix[step*beat+i] += .52 * min(1, t/.002) * sin(TAU*phase) * exp(-12*t)
        if step % 2 and not 64 <= step < 76:
            for offset in (0, .023, .045):
                noise(step+offset, .10, .076, 46, False)
            noise(step+.055, .27, .046, 19, False)
        noise(step+.515, .22, .082 if step % 2 else .062, 23, True)
        if 16 <= step < 64 or step >= 80:
            noise(step+.79, .07, .039, 67, True)
    peak = max(abs(v) for v in mix)
    data = b"".join(struct.pack("<h", round(26000 * v / peak)) for v in mix)
    with wave.open(str(OUT / "music.wav"), "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        file.writeframes(data)


music()
