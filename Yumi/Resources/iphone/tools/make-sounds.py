#!/usr/bin/env python3
"""Yumi's iPhone sounds, synthesised from scratch: nothing is sampled from anywhere.

Building blocks:
- a small creature voice: harmonics of a pitch contour shaped by vowel formants, so he can say
  « mmh », « oui », « beuh », laugh, sigh, all without words;
- plucked strings (Karplus-Strong) for a kalimba and a music box;
- bells (FM), bubbles (fast rising sines), water and brushing (filtered noise), a coin;
- a soft room reverb on everything that sings.

Run it to rebuild ../sounds (pure Python, a few seconds):
    python3 make-sounds.py
"""
import math, os, random, struct, wave

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds")
TAU = 2 * math.pi
random.seed(7)  # the same sounds at every run


# ---------- helpers ----------

def n(sec):
    return int(sec * RATE)


def zeros(sec):
    return [0.0] * n(sec)


def mix(*parts):
    """(start seconds, samples, gain) or (start, samples)."""
    end = max(n(p[0]) + len(p[1]) for p in parts)
    out = [0.0] * end
    for p in parts:
        start, x = n(p[0]), p[1]
        g = p[2] if len(p) > 2 else 1.0
        for i, v in enumerate(x):
            out[start + i] += v * g
    return out


def fade(x, inn=0.004, out=0.02):
    a, b = n(inn), n(out)
    y = list(x)
    for i in range(min(a, len(y))):
        y[i] *= 0.5 - 0.5 * math.cos(math.pi * i / max(a, 1))
    for i in range(min(b, len(y))):
        y[-1 - i] *= 0.5 - 0.5 * math.cos(math.pi * i / max(b, 1))
    return y


def adsr(length, a, d, s, r):
    """Attack, decay, sustain level, release, in seconds; length in samples."""
    env = []
    A, D, R = n(a), n(d), n(r)
    S = max(0, length - A - D - R)
    for i in range(A):
        env.append(0.5 - 0.5 * math.cos(math.pi * i / max(A, 1)))
    for i in range(D):
        env.append(1 - (1 - s) * i / max(D, 1))
    env += [s] * S
    for i in range(R):
        env.append(s * (1 - i / max(R, 1)) ** 2)
    return (env + [0.0] * length)[:length]


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff in Hz, or a function of the sample index."""
    y, prev = [], 0.0
    for i, v in enumerate(x):
        c = cutoff(i) if callable(cutoff) else cutoff
        a = 1 - math.exp(-TAU * c / RATE)
        prev += a * (v - prev)
        y.append(prev)
    return y


def highpass(x, cutoff):
    lp = lowpass(x, cutoff)
    return [a - b for a, b in zip(x, lp)]


def noise(sec):
    return [random.uniform(-1, 1) for _ in range(n(sec))]


def reverb(x, wet=0.22, size=1.0):
    """A small, soft room (Schroeder: four combs, two all-passes)."""
    combs = [int(d * size) for d in (1116, 1188, 1277, 1356)]
    tail = n(0.6 * size)
    src = x + [0.0] * tail
    acc = [0.0] * len(src)
    for d in combs:
        buf, fb, damp, last = [0.0] * d, 0.78, 0.35, 0.0
        for i, v in enumerate(src):
            o = buf[i % d]
            last = o * (1 - damp) + last * damp
            buf[i % d] = v + last * fb
            acc[i] += o
    y = [v / len(combs) for v in acc]
    for d in (556, 441):
        buf = [0.0] * d
        for i, v in enumerate(y):
            o = buf[i % d]
            buf[i % d] = v + o * 0.5
            y[i] = o - v * 0.5
    return [a + b * wet for a, b in zip(src, y)]


def write(name, x, peak=0.7):
    x = fade(x)
    m = max(1e-9, max(abs(v) for v in x))
    x = [v / m * peak for v in x]
    with wave.open(os.path.join(OUT, name + ".wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, v)) * 32767)) for v in x))


def midi(m):
    return 440 * 2 ** ((m - 69) / 12)


# ---------- instruments ----------

# Vowel formants (Hz, bandwidth Hz, gain), a small high voice
VOWELS = {
    "a": [(950, 110, 1.0), (1500, 120, 0.55), (3000, 200, 0.2)],
    "e": [(500, 80, 1.0), (2200, 120, 0.45), (3100, 200, 0.2)],
    "i": [(320, 60, 1.0), (2900, 140, 0.4), (3600, 220, 0.18)],
    "o": [(500, 90, 1.0), (900, 100, 0.6), (2800, 200, 0.12)],
    "u": [(350, 70, 1.0), (750, 90, 0.4), (2600, 200, 0.08)],
    "eu": [(450, 80, 1.0), (1400, 120, 0.4), (2600, 200, 0.12)],
    "m": [(280, 60, 1.0), (1100, 150, 0.08), (2500, 250, 0.03)],
}


def formant_gain(f, vowel):
    g = 0.0
    for fc, bw, amp in VOWELS[vowel]:
        g += amp / (1 + ((f - fc) / bw) ** 2)
    return g


def voice(pitch, vowels, sec, *, breath=0.03, vibrato=0.015, vib_rate=5.5, a=0.02, r=0.08, wobble=0.0):
    """A creature voice. `pitch(t)` in Hz (t from 0 to 1), `vowels` a list of (t, vowel) keys:
    the timbre moves from one vowel to the next."""
    N = n(sec)
    env = adsr(N, a, 0.05, 0.85, r)
    out = [0.0] * N
    phase = 0.0
    keys = sorted(vowels)
    for i in range(N):
        t = i / N
        f = pitch(t) * (1 + vibrato * math.sin(TAU * vib_rate * i / RATE))
        if wobble:
            f *= 1 + wobble * math.sin(TAU * 13 * i / RATE)
        phase += TAU * f / RATE
        # Which two vowels we are between
        j = 0
        while j + 1 < len(keys) and keys[j + 1][0] <= t:
            j += 1
        v0 = keys[j][1]
        v1 = keys[min(j + 1, len(keys) - 1)][1]
        t0 = keys[j][0]
        t1 = keys[min(j + 1, len(keys) - 1)][0]
        k = 0 if t1 == t0 else min(1, (t - t0) / (t1 - t0))
        s = 0.0
        h = 1
        while h * f < 5000 and h < 40:
            hf = h * f
            g = (1 - k) * formant_gain(hf, v0) + k * formant_gain(hf, v1)
            s += g * math.sin(phase * h) / h ** 0.6
            h += 1
        out[i] = s * env[i]
    if breath:
        br = highpass(noise(sec), 2500)
        out = [v + b * breath * e * 8 for v, b, e in zip(out, br, env)]
    return out


def glide(f0, f1, curve=1.0):
    return lambda t: f0 * (f1 / f0) ** (t ** curve)


def contour(*points):
    """Pitch through (t, Hz) points, smoothly."""
    pts = list(points)

    def f(t):
        for (ta, fa), (tb, fb) in zip(pts, pts[1:]):
            if ta <= t <= tb:
                k = (t - ta) / max(tb - ta, 1e-9)
                k = 0.5 - 0.5 * math.cos(math.pi * k)
                return fa * (fb / fa) ** k
        return pts[-1][1]
    return f


def pluck(freq, sec, bright=0.5, decay=0.996):
    """Karplus-Strong string: a kalimba when short and soft, a music box when high."""
    period = max(2, int(RATE / freq))
    buf = [random.uniform(-1, 1) for _ in range(period)]
    buf = lowpass(buf, 2000 + 6000 * bright)
    out = []
    for i in range(n(sec)):
        v = buf[i % period]
        nxt = buf[(i + 1) % period]
        buf[i % period] = decay * 0.5 * (v + nxt)
        out.append(v)
    # A soft attack body, like a tine
    body = [math.sin(TAU * freq * i / RATE) * math.exp(-i / (RATE * 0.25)) * 0.6 for i in range(n(sec))]
    return [a + b for a, b in zip(out, body)]


def bell(freq, sec, ratio=3.5, index=2.2, decay=1.6):
    """FM bell: bright at the strike, then a pure ring."""
    out = []
    for i in range(n(sec)):
        t = i / RATE
        e = math.exp(-t * decay)
        mod = index * e * math.sin(TAU * freq * ratio * t)
        out.append(e * math.sin(TAU * freq * t + mod))
    return out


def bubble(f0, f1, sec):
    out = []
    ph = 0.0
    for i in range(n(sec)):
        t = i / n(sec)
        f = f0 * (f1 / f0) ** t
        ph += TAU * f / RATE
        out.append(math.sin(ph) * math.exp(-t * 4) * min(1, i / 60))
    return out


def bubbles(count, sec, low=500, high=1400, spread=None):
    spread = spread or sec
    parts = []
    for _ in range(count):
        f0 = random.uniform(low, high)
        parts.append((random.uniform(0, spread * 0.85), bubble(f0, f0 * random.uniform(1.6, 2.4), random.uniform(0.04, 0.09)),
                      random.uniform(0.4, 1.0)))
    return mix((sec, zeros(0.01)), *parts)


def chime(notes, step, sec_each=0.6, kind="bell", gain=1.0):
    parts = []
    for k, m in enumerate(notes):
        tone = bell(midi(m), sec_each) if kind == "bell" else pluck(midi(m), sec_each, bright=0.35, decay=0.9985)
        parts.append((k * step, tone, gain))
    return mix(*parts)


def sparkle(start_note=96, count=5, step=0.045):
    return chime([start_note + [0, 3, 7, 10, 12, 15, 19][k % 7] for k in range(count)], step, 0.35, gain=0.35)


def whoosh(sec, f0=400, f1=3000):
    x = noise(sec)
    N = len(x)
    y = lowpass(x, lambda i: f0 * (f1 / f0) ** (i / N))
    env = adsr(N, sec * 0.4, sec * 0.2, 0.6, sec * 0.4)
    return [v * e for v, e in zip(y, env)]


def thump(freq=90, sec=0.18):
    return [math.sin(TAU * freq * (i / RATE) * (1 - 0.4 * i / n(sec))) * math.exp(-i / (RATE * 0.05)) for i in range(n(sec))]


def click(sec=0.012, cutoff=3500):
    x = highpass(noise(sec), cutoff)
    return [v * math.exp(-i / (RATE * 0.003)) for i, v in enumerate(x)]


def coin():
    return mix((0, bell(midi(88), 0.35, ratio=2.0, index=1.2, decay=5)), (0.07, bell(midi(95), 0.5, ratio=2.0, index=1.2, decay=4)))


def scrub(sec, strokes):
    x = highpass(noise(sec), 1800)
    N = len(x)
    return [v * (0.35 + 0.65 * abs(math.sin(math.pi * strokes * i / N))) * 0.6 for i, v in enumerate(x)]


def splash(sec=0.35):
    x = lowpass(noise(sec), lambda i: 4000 * math.exp(-i / (RATE * 0.12)) + 300)
    return [v * math.exp(-i / (RATE * 0.09)) for i, v in enumerate(x)]


def raspberry(sec=0.35, f=70):
    """A lip trill: noise switched on and off quickly, low."""
    x = lowpass(noise(sec), 900)
    return [v * (0.5 + 0.5 * math.sin(TAU * f * i / RATE)) for i, v in enumerate(x)]


# Yumi's voice range: a small, high creature
HI, MID, LO = 620, 480, 330

S = {}

# ---------- feelings ----------
# Adore: a delighted « mmmmh ! » that rises, with sparkles
S["eat-love"] = reverb(mix((0, voice(contour((0, MID), (0.6, HI), (1, HI * 1.25)), [(0, "m"), (0.55, "m"), (0.75, "a")], 0.62)),
                           (0.42, sparkle(93, 5), 0.8)))
# Likes: a content little « mm-mh »
S["eat-like"] = reverb(mix((0, voice(contour((0, MID), (1, HI)), [(0, "m"), (1, "m")], 0.16)),
                           (0.2, voice(contour((0, MID * 1.1), (1, HI * 1.05)), [(0, "m"), (1, "u")], 0.2))), 0.15)
# Does not like it: a doubtful « beuh… » going down
S["eat-dislike"] = reverb(voice(contour((0, MID), (0.3, MID * 1.05), (1, LO * 0.85)), [(0, "m"), (0.2, "eu"), (1, "eu")], 0.5,
                                vibrato=0.025, vib_rate=7), 0.12)
# Hates it: « bleuargh » with a raspberry at the end
S["eat-hate"] = reverb(mix((0, voice(contour((0, MID * 0.95), (0.5, LO), (1, LO * 0.7)), [(0, "e"), (0.35, "eu"), (1, "a")], 0.55,
                                     vibrato=0.04, vib_rate=9, wobble=0.02)),
                           (0.42, raspberry(0.32), 0.5)), 0.1)
# Swallows
S["gulp"] = mix((0, bubble(240, 160, 0.09)), (0.11, bubble(210, 140, 0.11)))
# A new taste: a curious « hm ? » then the reveal on two kalimba notes
S["discover"] = reverb(mix((0, voice(contour((0, MID), (1, HI * 1.15)), [(0, "m"), (1, "m")], 0.22)),
                           (0.25, chime([79, 86], 0.12, 0.7, kind="pluck"))))
# What he wanted: « ouiii ! » and three kalimba notes going up
S["wish"] = reverb(mix((0, voice(contour((0, MID), (0.3, HI * 1.2), (1, HI * 1.3)), [(0, "u"), (0.25, "i"), (1, "i")], 0.48)),
                       (0.3, chime([79, 83, 86, 91], 0.09, 0.8, kind="pluck"), 0.8)))
# Hello: « coucou ! » in two syllables
S["greet"] = reverb(mix((0, voice(contour((0, HI), (1, HI * 1.05)), [(0, "u"), (1, "u")], 0.15)),
                        (0.17, voice(contour((0, HI * 1.25), (1, HI * 1.3)), [(0, "u"), (1, "u")], 0.22))))
# Affection: a warm « ooh » and a soft chime
S["love"] = reverb(mix((0, voice(contour((0, HI), (0.5, HI * 1.15), (1, MID)), [(0, "o"), (1, "u")], 0.55, vibrato=0.02)),
                       (0.2, chime([84, 88, 91], 0.1, 0.8), 0.45)), 0.3)
# Grumpy: « hmpf »
S["annoyed"] = mix((0, voice(contour((0, MID), (1, LO)), [(0, "m"), (1, "m")], 0.22, breath=0.12)), (0.2, highpass(noise(0.08), 1200), 0.15))
# A yawn: a long « aaah » going down
S["yawn"] = reverb(voice(contour((0, HI), (0.3, HI * 1.1), (1, LO * 0.8)), [(0, "a"), (0.6, "a"), (1, "o")], 0.95,
                         vibrato=0.02, vib_rate=4, a=0.1, r=0.3, breath=0.05), 0.2)
# Dizzy: « wouhou » that circles
S["dizzy"] = reverb(voice(lambda t: MID * (1 + 0.25 * math.sin(TAU * 2.5 * t)), [(0, "u"), (0.5, "o"), (1, "u")], 0.7,
                          vibrato=0.05, vib_rate=8), 0.2)
# Proud: a short fanfare on the kalimba with sparkles
S["proud"] = reverb(mix((0, chime([72, 76, 79, 84], 0.08, 0.9, kind="pluck")), (0.32, sparkle(96, 6), 0.7)))
# A wink: a sparkle
S["wink"] = reverb(sparkle(100, 4, 0.035), 0.3)
# Teased three times: a springy « boïng »
S["slap"] = [math.sin(TAU * 180 * (i / RATE) * (1 + 0.4 * math.exp(-i / (RATE * 0.08)) * math.sin(TAU * 14 * i / RATE)))
             * math.exp(-i / (RATE * 0.18)) for i in range(n(0.45))]
# A tap
S["blip"] = reverb(bell(midi(91), 0.12, ratio=2, index=0.8, decay=18), 0.1)
S["pop"] = bubble(420, 1100, 0.08)
S["tick"] = click(0.02, 2500)
S["error"] = reverb(mix((0, pluck(midi(62), 0.4, 0.3, 0.995)), (0.15, pluck(midi(58), 0.5, 0.3, 0.995))), 0.15)
S["finish"] = reverb(chime([79, 84, 88], 0.11, 0.8))

# ---------- hugs ----------
S["hug"] = reverb(mix((0, voice(contour((0, MID), (1, HI)), [(0, "a"), (0.6, "o"), (1, "u")], 0.5, vibrato=0.02)),
                      (0.15, chime([79, 84], 0.12, 0.9), 0.35)), 0.3)
# Tickles: a giggle, « hi hi hi hi » going up
S["giggle"] = reverb(mix(*[(k * 0.085, voice(contour((0, HI * (1 + 0.06 * k)), (1, HI * (1.1 + 0.06 * k))),
                                              [(0, "i"), (1, "i")], 0.07, breath=0.08), 1.0) for k in range(6)]), 0.15)
# A kiss: « mouah »
S["kiss"] = reverb(mix((0, click(0.02, 1500), 0.6), (0.01, voice(contour((0, HI), (1, MID)), [(0, "u"), (0.4, "a"), (1, "a")], 0.25))), 0.2)
# High five: a clap and « yé ! »
S["clap"] = reverb(mix((0, lowpass(highpass(noise(0.08), 800), 5000), 1.0),
                       (0.05, voice(contour((0, HI * 1.1), (1, HI * 1.3)), [(0, "e"), (1, "e")], 0.2), 0.7)), 0.2)
# Spun around: a whoosh and « wiii »
S["spin"] = reverb(mix((0, whoosh(0.6), 0.6), (0.1, voice(contour((0, MID), (0.5, HI * 1.3), (1, MID)), [(0, "u"), (0.3, "i"), (1, "i")], 0.5))), 0.2)
# A sulky hug: « hmm… bon »
S["hug-grumpy"] = mix((0, voice(contour((0, MID), (1, LO)), [(0, "m"), (1, "m")], 0.3, breath=0.08)),
                      (0.35, voice(contour((0, LO), (1, MID * 0.9)), [(0, "o"), (1, "o")], 0.18)))

# ---------- care ----------
S["bath"] = reverb(mix((0, splash(0.4), 0.8), (0.1, bubbles(14, 0.8), 0.6)), 0.25)
S["brush"] = mix((0, scrub(0.6, 6), 0.8), (0.62, bell(midi(98), 0.4, ratio=2, index=1, decay=6), 0.5))
S["bandage"] = reverb(mix((0, pluck(midi(74), 0.3, 0.3, 0.996), 0.6),
                          (0.12, voice(contour((0, HI), (1, MID)), [(0, "a"), (1, "a")], 0.45, breath=0.1, a=0.06), 0.9)), 0.2)
S["medicine"] = mix((0, bubble(240, 160, 0.1)), (0.14, voice(contour((0, MID), (1, LO * 0.8)), [(0, "e"), (0.4, "eu"), (1, "eu")], 0.45,
                                                                 vibrato=0.05, vib_rate=10)))

# A comb through his hair: three soft swishes and a happy « mm »
S["hair"] = reverb(mix((0, whoosh(0.16, 1500, 6000), 0.5), (0.18, whoosh(0.16, 1500, 6000), 0.5), (0.36, whoosh(0.16, 1500, 6000), 0.5),
                       (0.5, voice(contour((0, MID), (1, HI)), [(0, "m"), (1, "m")], 0.25), 0.8)), 0.2)
# Blowing his nose: a little « pffrt » then « ah »
S["tissue"] = mix((0, lowpass(raspberry(0.3, 45), 1200), 0.8), (0.32, voice(contour((0, HI), (1, MID)), [(0, "a"), (1, "a")], 0.25), 0.7))
# The thermometer: two gentle beeps and a reassured « mm-hm »
S["thermometer"] = reverb(mix((0, bell(midi(93), 0.12, ratio=1, index=0, decay=20), 0.6), (0.18, bell(midi(93), 0.12, ratio=1, index=0, decay=20), 0.6),
                              (0.45, voice(contour((0, MID), (0.5, HI), (1, MID * 1.1)), [(0, "m"), (1, "m")], 0.3), 0.8)), 0.15)
# Lotion: a soft squish and a contented sigh
S["lotion"] = reverb(mix((0, lowpass(noise(0.12), 900), 0.4), (0.02, bubble(300, 180, 0.12), 0.6),
                         (0.22, voice(contour((0, HI), (1, MID)), [(0, "a"), (0.5, "a"), (1, "o")], 0.45, breath=0.08, a=0.08), 0.8)), 0.25)

# ---------- sleep ----------
# A music box: a small lullaby
S["lullaby"] = reverb(mix(*[(k * 0.32, pluck(midi(m), 1.2, bright=0.8, decay=0.9993), 0.7)
                            for k, m in enumerate([88, 84, 86, 81, 84])]), 0.35, 1.2)
S["sleep"] = reverb(mix(*[(k * 0.3, pluck(midi(m), 1.0, bright=0.7, decay=0.9992), 0.7) for k, m in enumerate([84, 79, 76])]), 0.35, 1.2)
S["wake"] = reverb(mix((0, voice(contour((0, LO), (0.6, MID), (1, HI)), [(0, "m"), (0.5, "a"), (1, "a")], 0.45, a=0.06)),
                       (0.35, chime([79, 84, 91], 0.08, 0.7), 0.5)), 0.25)

# ---------- progress ----------
S["levelup"] = reverb(mix((0, chime([72, 76, 79, 84, 88], 0.07, 1.0, kind="pluck")), (0.4, chime([84, 88, 91, 96], 0.0, 1.2), 0.5),
                          (0.38, sparkle(98, 7, 0.04), 0.6),
                          (0.15, voice(contour((0, MID), (1, HI * 1.3)), [(0, "u"), (0.3, "a"), (1, "a")], 0.45), 0.6)), 0.3)
S["evolve"] = reverb(mix((0, [math.sin(TAU * 300 * (1 + 3 * (i / n(1.4)) ** 2) * i / RATE) * min(1, i / n(1.0)) * 0.4 for i in range(n(1.4))]),
                         (1.3, chime([72, 79, 84, 88, 91], 0.0, 1.6), 0.6), (1.3, sparkle(96, 9, 0.05), 0.7)), 0.35, 1.3)
S["coin"] = reverb(coin(), 0.15)
S["buy"] = reverb(mix((0, coin()), (0.18, bubble(500, 1200, 0.08), 0.6)), 0.15)
S["wear"] = reverb(mix((0, whoosh(0.22, 800, 5000), 0.5), (0.18, sparkle(91, 5, 0.04))), 0.2)
S["recipe"] = reverb(mix((0, chime([79, 83, 86, 91, 95], 0.075, 0.8, kind="pluck")), (0.4, sparkle(98, 5), 0.6)), 0.3)
S["cooked"] = reverb(mix((0, bubbles(6, 0.25), 0.5), (0.2, bell(midi(91), 0.6)), (0.32, bell(midi(96), 0.6), 0.6)), 0.2)
S["cook-fail"] = reverb(mix((0, [math.sin(TAU * (220 * (1 - 0.5 * i / n(0.7))) * i / RATE) * (1 + 0.3 * math.sin(TAU * 7 * i / RATE))
                                * math.exp(-i / (RATE * 0.35)) for i in range(n(0.7))]),
                            (0.45, voice(contour((0, MID), (1, LO)), [(0, "o"), (1, "o")], 0.3), 0.5)), 0.15)

# ---------- games ----------
S["catch"] = reverb(mix((0, pluck(midi(84), 0.25, 0.6, 0.995)), (0.03, pluck(midi(91), 0.25, 0.6, 0.995), 0.6)), 0.1)
S["bonk"] = mix((0, thump(110, 0.2)), (0.05, voice(contour((0, MID), (1, LO)), [(0, "u"), (1, "o")], 0.18, breath=0.1), 0.6))
S["count"] = reverb(mix((0, click(0.015, 1200), 0.7), (0, bell(midi(81), 0.2, ratio=2, index=0.6, decay=12))), 0.1)
S["go"] = reverb(mix((0, bell(midi(88), 0.5, ratio=2, index=1.2, decay=4)),
                     (0, voice(contour((0, HI), (1, HI * 1.4)), [(0, "o"), (1, "o")], 0.3), 0.7)), 0.2)
S["win"] = reverb(mix((0, chime([72, 76, 79, 84], 0.09, 0.8, kind="pluck")), (0.36, chime([79, 84, 88, 91], 0.0, 1.2), 0.5),
                      (0.3, voice(contour((0, MID), (1, HI * 1.35)), [(0, "u"), (0.2, "a"), (1, "i")], 0.5), 0.6)), 0.3)
S["end-ok"] = reverb(mix((0, chime([76, 79, 84], 0.12, 0.8, kind="pluck")),
                         (0.2, voice(contour((0, MID), (1, HI)), [(0, "o"), (1, "u")], 0.35), 0.5)), 0.25)
S["flip"] = mix((0, click(0.01, 2000), 0.8), (0.01, whoosh(0.08, 2000, 6000), 0.3))
S["match"] = reverb(mix((0, bell(midi(84), 0.5)), (0.07, bell(midi(91), 0.6), 0.8)), 0.2)
S["nomatch"] = reverb(mix((0, pluck(midi(67), 0.25, 0.3, 0.994)), (0.09, pluck(midi(64), 0.3, 0.3, 0.994))), 0.1)

# Suis-moi: four kalimba notes, one per pad (a happy major chord)
for k, m in enumerate([72, 76, 79, 84]):
    S[f"pad{k + 1}"] = reverb(pluck(midi(m), 0.6, bright=0.45, decay=0.9975), 0.15)

os.makedirs(OUT, exist_ok=True)
quiet = {"tick", "pop", "blip", "flip", "count"}
for name, x in S.items():
    write(name, x, peak=0.5 if name in quiet else 0.72)
print(f"{len(S)} sounds written to {os.path.normpath(OUT)}")
