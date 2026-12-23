"""Fabrique tous les sons de combat et les range dans un seul fichier : sons/coups.ogg.
Lancer : blender -b --factory-startup --python tools/build_sounds.py
Écrit aussi src/shared/SoundBank.luau (où commence et finit chaque son).
"""
import os
import aud
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 44100
rng = np.random.default_rng(7)


def t(d):
    return np.arange(int(d * SR)) / SR


def noise(d):
    return rng.standard_normal(int(d * SR))


def band(x, lo, hi):
    """Garde les fréquences entre lo et hi (pentes douces), puis remet au même niveau."""
    f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-6
    y = np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (lo / f) ** 6) / np.sqrt(1 + (f / hi) ** 6), len(x))
    return y / (np.std(y) + 1e-9) * 0.35


def decay(d, tau, attack=0.0008):
    x = t(d)
    return np.minimum(1, x / attack) * np.exp(-x / tau)


def drop(d, start, end, speed):
    """Une note qui tombe de start à end : le « boum » d'un impact."""
    return np.sin(2 * np.pi * np.cumsum(end + (start - end) * np.exp(-t(d) / speed)) / SR)


def whoosh(d, points, width=0.45, peak=0.5, sharp=2.0):
    """Du vent dont la hauteur suit `points` (Hz)."""
    x = t(d) / d
    centre = np.interp(x, np.linspace(0, 1, len(points)), np.log2(points))
    source, out = noise(d), np.zeros(len(x))
    for f in np.geomspace(120, 9000, 26):
        out += band(source, f * 0.88, f * 1.13) * np.exp(-(((np.log2(f) - centre) / width) ** 2))
    return out * np.where(x < peak, x / peak, (1 - x) / (1 - peak)) ** sharp


def ring(d, freqs, tau):
    return sum(np.sin(2 * np.pi * f * t(d)) * np.exp(-t(d) / (tau / (1 + i * 0.5))) / (1 + i * 0.6) for i, f in enumerate(freqs))


def grains(d, count, spread, lo, hi):
    """Des petits débris qui retombent."""
    out = np.zeros(int(d * SR))
    for _ in range(count):
        at = int(min(rng.exponential(spread) + 0.012, d - 0.05) * SR)
        size = rng.uniform(0.004, 0.02)
        g = band(noise(0.045), lo * rng.uniform(0.7, 1.4), hi * rng.uniform(0.6, 1.2)) * decay(0.045, size)
        out[at:at + len(g)] += g * rng.uniform(0.3, 1) * np.exp(-at / SR / (spread * 2.5))
    return out


def room(x, amount, tau=0.12):
    tail = band(noise(tau * 5), 150, 3500) * np.exp(-t(tau * 5) / tau)
    tail /= np.sqrt(np.sum(tail**2))
    n = len(x) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)[: len(x)]
    return x + wet * amount


def mix(d, *layers):
    out = np.zeros(int(d * SR))
    for level, layer, *at in layers:
        i = int((at[0] if at else 0) * SR)
        layer = layer[: len(out) - i]
        out[i:i + len(layer)] += layer * level
    return out


def finish(x, drive=1.0, peak=0.9):
    # Moins de graves profonds : les petites enceintes ne les rendent pas, et ils mangeraient la place du reste.
    f = np.fft.rfftfreq(len(x), 1 / SR)
    x = np.fft.irfft(np.fft.rfft(x) * (0.38 + 0.62 / (1 + (130 / (f + 1e-6)) ** 4)), len(x))
    x = x / np.abs(x).max()
    x = np.tanh(x * drive)
    fade = int(min(0.06, len(x) / SR / 4) * SR)
    x[-fade:] *= np.linspace(1, 0, fade) ** 2
    return x / np.abs(x).max() * peak


def punch(tone):
    d = 0.32
    return finish(room(mix(d,
        (1.3, band(noise(d), 2200, 7500) * decay(d, 0.005)),
        (2.6, band(noise(d), 650 * tone, 2600 * tone) * decay(d, 0.022)),
        (1.6, band(noise(d), 700 * tone, 2200 * tone) * decay(d, 0.016), 0.011),
        (1.8, band(noise(d), 90, 420) * decay(d, 0.05)),
        (1.3, drop(d, 260 * tone, 72 * tone, 0.018) * decay(d, 0.075)),
    ), 0.16, 0.05), 2.4)


def heavy(tone):
    d = 0.75
    return finish(room(mix(d,
        (1.6, band(noise(d), 1800, 7000) * decay(d, 0.007)),
        (3.0, band(noise(d), 380 * tone, 1900 * tone) * decay(d, 0.04)),
        (1.8, band(noise(d), 500, 1800) * decay(d, 0.03), 0.018),
        (2.2, band(noise(d), 60, 300) * decay(d, 0.11)),
        (2.1, drop(d, 230 * tone, 46 * tone, 0.03) * decay(d, 0.19)),
    ), 0.3, 0.11), 3.0)


def slam():
    d = 1.7
    return finish(room(mix(d,
        (1.8, band(noise(d), 1500, 7000) * decay(d, 0.009)),
        (3.2, band(noise(d), 200, 1300) * decay(d, 0.075)),
        (2.6, drop(d, 190, 34, 0.05) * decay(d, 0.42)),
        (1.6, drop(d, 95, 52, 0.1) * decay(d, 0.28)),
        (2.0, band(noise(d), 35, 150) * decay(d, 0.5, 0.01)),
        (2.4, grains(d, 70, 0.2, 700, 4200)),
    ), 0.35, 0.22), 3.2)


def knock_out():
    d = 1.6
    hit = np.pad(heavy(0.85), (0, int((d - 0.75) * SR)))
    return finish(room(mix(d,
        (1.0, hit),
        (0.9, drop(d, 120, 30, 0.12) * decay(d, 0.5), 0.03),
        (0.28, ring(d, [622, 933, 1492, 2211], 0.55), 0.02),
    ), 0.3, 0.25), 2.0)


def wall():
    d = 1.1
    return finish(room(mix(d,
        (1.4, band(noise(d), 1400, 6000) * decay(d, 0.006)),
        (3.0, band(noise(d), 160, 1100) * decay(d, 0.06)),
        (2.2, drop(d, 170, 48, 0.035) * decay(d, 0.24)),
        (2.2, grains(d, 45, 0.13, 900, 4500)),
    ), 0.32, 0.16), 2.8)


def blocked():
    d = 0.28
    return finish(mix(d,
        (2.4, band(noise(d), 180, 850) * decay(d, 0.03)),
        (1.2, drop(d, 240, 120, 0.02) * decay(d, 0.05)),
        (0.25, ring(d, [540, 1130], 0.05)),
    ), 1.6)


def guard_break():
    d = 1.0
    shards = sum(mix(d, (rng.uniform(0.2, 0.6), ring(0.25, [rng.uniform(1800, 5200)], 0.06), a))
                 for a in rng.exponential(0.12, 22).clip(0, 0.7))
    return finish(room(mix(d,
        (2.6, band(noise(d), 350, 2000) * decay(d, 0.04)),
        (1.6, drop(d, 260, 60, 0.03) * decay(d, 0.16)),
        (1.8, band(noise(d), 3000, 9000) * decay(d, 0.09)),
        (0.6, shards),
    ), 0.25, 0.15), 2.0)


def bell():
    """Une cloche de boxe, deux coups."""
    one = ring(1.5, [784, 1568 * 1.01, 2093, 3322, 4210], 0.6)
    one[: int(0.05 * SR)] += band(noise(0.05), 2000, 7000) * decay(0.05, 0.006) * 2
    return finish(room(mix(1.9, (1, one), (1, one, 0.22)), 0.15, 0.2), 1.2)


def synth(f, d, tau):
    x = t(d)
    saw = sum(np.sin(2 * np.pi * f * k * x) / k * np.exp(-x * k / (tau * 3)) for k in range(1, 9))
    return (saw + 0.6 * np.sin(2 * np.pi * f * 1.006 * x)) * decay(d, tau, 0.006)


def tune(notes, step, last):
    d = step * (len(notes) - 1) + last
    return finish(room(mix(d, *[(1, synth(f, last if i == len(notes) - 1 else 0.35, last / 3 if i == len(notes) - 1 else 0.16), i * step)
                                for i, f in enumerate(notes)]), 0.25, 0.2), 1.3)


def victory():
    d = 1.9
    chord = mix(d, *[(0.7, synth(f, 1.4, 0.5), 0.36) for f in (392, 523.25, 659.25, 783.99)])
    return finish(room(mix(d, (1, tune([392, 523.25, 659.25], 0.12, 0.3)), (1, chord),
                           (0.8, drop(1.0, 110, 50, 0.08) * decay(1.0, 0.25), 0.36)), 0.25, 0.25), 1.4)


def jump():
    d = 0.24
    glide = np.sin(2 * np.pi * np.cumsum(190 + 260 * (t(d) / d) ** 0.7) / SR)
    return finish(mix(d, (1, whoosh(d, [500, 1500, 2300], peak=0.3)), (0.22, glide * decay(d, 0.07, 0.01))), 1.2)


def slide():
    d = 0.7
    grit = 0.65 + 0.35 * np.interp(t(d), np.arange(0, d + 0.02, 0.012), rng.uniform(0, 1, len(np.arange(0, d + 0.02, 0.012))))
    return finish(whoosh(d, [2600, 1700, 900], width=0.9, peak=0.12, sharp=1.2) * grit, 1.3)


def zipline():
    d = 0.9
    buzz = np.sign(np.sin(2 * np.pi * np.cumsum(np.linspace(140, 330, int(d * SR))) / SR))
    return finish(mix(d, (0.5, band(buzz, 400, 2500) * np.sin(np.pi * t(d) / d)), (1, whoosh(d, [900, 2500, 3600], peak=0.6))), 1.2)


# nom -> (volume dans le jeu, variantes)
SOUNDS = {
    "Swing": (0.35, [finish(whoosh(0.22, p, peak=0.45)) for p in ([500, 1500, 700], [600, 1800, 800], [450, 1300, 600])]),
    "HeavySwing": (0.5, [finish(whoosh(0.36, [220, 950, 380], width=0.6, peak=0.55, sharp=2.4), 1.4)]),
    "KickSwing": (0.5, [finish(whoosh(0.3, [260, 1250, 420], width=0.55, peak=0.4), 1.4)]),
    "SlamDive": (0.5, [finish(whoosh(0.45, [350, 900, 2400], width=0.6, peak=0.8), 1.4)]),
    "Light": (0.75, [punch(1.0), punch(1.12), punch(0.9), punch(1.05)]),
    "Heavy": (0.95, [heavy(1.0), heavy(0.9)]),
    "Slam": (1.0, [slam()]),
    "Blocked": (0.6, [blocked()]),
    "Countered": (0.85, [guard_break()]),
    "Dodged": (0.45, [finish(whoosh(0.28, [900, 3200, 1500], width=0.4, peak=0.3))]),
    "WallStun": (0.95, [wall()]),
    "KO": (1.0, [knock_out()]),
    "Jump": (0.25, [jump()]),
    "Slide": (0.35, [slide()]),
    "JumpPad": (0.4, [finish(room(mix(0.7, (1, ring(0.7, [410, 1083, 1770, 2690], 0.2)), (1, band(noise(0.7), 1500, 5000) * decay(0.7, 0.006))), 0.2, 0.1), 1.2)]),
    "Zipline": (0.35, [zipline()]),
    "Countdown": (0.4, [finish(synth(523.25, 0.22, 0.07))]),
    "RoundStart": (0.5, [bell()]),
    "Victory": (0.6, [victory()]),
    "Defeat": (0.55, [tune([392, 349.23, 311.13, 233.08], 0.2, 1.1)]),
}

GAP = np.zeros(int(0.15 * SR))
parts, at, lines = [GAP], len(GAP), []
for name, (volume, takes) in SOUNDS.items():
    regions = []
    for x in takes:
        regions.append(f"NumberRange.new({at / SR:.3f}, {(at + len(x)) / SR:.3f})")
        parts += [x, GAP]
        at += len(x) + len(GAP)
    lines.append(f"\t{name} = {{ Volume = {volume}, Regions = {{ {', '.join(regions)} }} }},")

bank = np.concatenate(parts).astype(np.float32).reshape(-1, 1)
aud.Sound.buffer(np.ascontiguousarray(bank), SR).write(
    os.path.join(ROOT, "sons", "coups.ogg"), SR, aud.CHANNELS_MONO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 192000)
with open(os.path.join(ROOT, "src", "shared", "SoundBank.luau"), "w", encoding="utf-8", newline="\n") as f:
    f.write("--!strict\n-- Fabriqué par tools/build_sounds.py : où se trouve chaque son dans sons/coups.ogg, et son volume (0 à 1).\n\n"
            "export type Entry = { Volume: number, Regions: { NumberRange } }\n\nlocal SoundBank: { [string]: Entry } = {\n"
            + "\n".join(lines) + "\n}\n\nreturn SoundBank\n")

for name, (volume, takes) in SOUNDS.items():
    x = takes[0]
    p = np.abs(np.fft.rfft(x)) ** 2
    f = np.fft.rfftfreq(len(x), 1 / SR)
    s = p.sum()
    loud = max(np.sqrt(np.mean(x[i:i + 2205] ** 2)) for i in range(0, max(1, len(x) - 2205), 441))
    print(f"SND {name:11} {len(x) / SR:.2f}s fort={loud * volume:.3f} <150Hz={p[f < 150].sum() / s:.0%} 150-1k={p[(f >= 150) & (f < 1000)].sum() / s:.0%} >1k={p[f >= 1000].sum() / s:.0%} pic={np.abs(x).argmax() / SR * 1000:.0f}ms")
print("SND total", len(bank) / SR)
