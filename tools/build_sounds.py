#!/usr/bin/env python3
"""Fabrique les sons du public (sons/*.ogg) en additionnant des centaines de voix de synthèse.
Il faut numpy et ffmpeg. Lancer : python3 tools/build_sounds.py"""
import subprocess
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent.parent / "sons"
RATE = 44100
rng = np.random.default_rng(7)

# Résonances (Hz) des voyelles d'une voix d'homme
VOWELS = {
    "a": (750, 1200, 2600), "o": (450, 800, 2500), "ou": (320, 750, 2300), "é": (480, 1900, 2600), "i": (300, 2200, 3000),
}


def formants(spectrum, vowel, scale):
    freqs = np.fft.rfftfreq((len(spectrum) - 1) * 2, 1 / RATE)
    gain = np.full(len(freqs), 0.02)
    for center, width, level in zip(VOWELS[vowel], (110, 140, 220), (1, 0.7, 0.35)):
        gain += level / (1 + ((freqs - center * scale) / width) ** 2)
    return spectrum * gain * np.exp(-freqs / 9000)


def voice(length, pitch, start_vowel, end_vowel, attack=0.08, release=0.6, rough=0.4, breath=0.25, bend=0.12):
    """Une personne qui crie : une source riche en harmoniques, filtrée comme une bouche qui change de voyelle."""
    n = int(length * RATE) // 2 * 2
    t = np.arange(n) / n
    curve = 1 + bend * np.sin(np.pi * np.minimum(1, t * 1.6)) - bend * 0.9 * t ** 2
    wobble = np.interp(t, np.linspace(0, 1, 24), rng.normal(0, 0.018, 24))
    phase = np.cumsum(pitch * (curve + wobble)) / RATE + rng.random()
    source = 2 * (phase % 1) - 1
    # Une voix qui force est irrégulière
    shake = np.interp(t, np.linspace(0, 1, max(4, int(length * 65))), rng.random(max(4, int(length * 65))))
    source *= 1 - rough * shake
    source += breath * rng.normal(0, 1, n)
    spectrum = np.fft.rfft(source)
    scale = 1.0 if pitch < 330 else 1.17
    first = np.fft.irfft(formants(spectrum, start_vowel, scale), n)
    last = np.fft.irfft(formants(spectrum, end_vowel, scale), n)
    blend = np.clip(t * 3 - 0.3, 0, 1)
    sound = first * (1 - blend) + last * blend
    seconds = t * length
    envelope = np.minimum(1, seconds / attack) * np.minimum(1, (length - seconds) / release)
    sound *= envelope
    return sound / (np.sqrt(np.mean(sound ** 2)) + 1e-9)


def clap():
    n = int(0.05 * RATE)
    noise = np.fft.rfft(rng.normal(0, 1, n))
    freqs = np.fft.rfftfreq(n, 1 / RATE)
    center = rng.uniform(900, 2200)
    sound = np.fft.irfft(noise / (1 + ((freqs - center) / 600) ** 2), n) * np.exp(-np.arange(n) / RATE * 110)
    return sound / np.abs(sound).max() * 3


def whistle():
    n = int(rng.uniform(0.35, 0.8) * RATE)
    t = np.arange(n) / n
    freq = rng.uniform(1900, 2800) * (1 + 0.25 * np.sin(np.pi * t * rng.uniform(1, 2)))
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE) * np.sin(np.pi * t) ** 0.5 + 0.1 * rng.normal(0, 1, n) * np.sin(np.pi * t)


class Track:
    def __init__(self, length, loop=False):
        self.data, self.loop = np.zeros((2, int(length * RATE))), loop

    def add(self, sound, at, level):
        """Place un son à un endroit au hasard dans les gradins. En boucle, la fin déborde sur le début."""
        start, pan = int(at * RATE), rng.uniform(0.1, 0.9)
        size = self.data.shape[1]
        index = np.arange(start, start + len(sound))
        if self.loop:
            index %= size
        else:
            keep = index < size
            index, sound = index[keep], sound[keep]
        self.data[0, index] += sound * level * np.sqrt(1 - pan)
        self.data[1, index] += sound * level * np.sqrt(pan)

    def reverb(self, decay, wet):
        """L'écho d'une grande salle."""
        n = int(decay * RATE)
        size = self.data.shape[1]
        total = size if self.loop else size + n
        for side in range(2):
            tail = rng.normal(0, 1, n) * np.exp(-np.arange(n) / RATE * 6.9 / decay)
            tail = np.convolve(tail, np.ones(6) / 6, "same")
            tail /= np.sqrt(np.sum(tail ** 2))
            if self.loop and n > size:
                raise ValueError("boucle trop courte")
            echo = np.fft.irfft(np.fft.rfft(self.data[side], total) * np.fft.rfft(tail, total), total)[:size]
            self.data[side] = self.data[side] * (1 - wet) + echo * wet

    def save(self, name, fade=0.4, loudness=0.16):
        data = self.data
        if not self.loop:
            n = int(fade * RATE)
            data[:, -n:] *= np.linspace(1, 0, n)
        level = np.sqrt(np.mean(np.sort(np.mean(data, 0) ** 2)[-data.shape[1] // 2:]))
        data = np.tanh(data / level * loudness * 1.1) * 0.95
        raw = (np.clip(data.T, -1, 1) * 32767).astype("<i2").tobytes()
        OUT.mkdir(exist_ok=True)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-",
             "-c:a", "libvorbis", "-q:a", "5", str(OUT / f"{name}.ogg")], input=raw, check=True,
        )
        print(name, f"{data.shape[1] / RATE:.1f} s")


def person():
    return rng.uniform(130, 300) if rng.random() < 0.62 else rng.uniform(300, 560)


def ambience():
    track = Track(24, loop=True)
    for _ in range(1500):  # des bouts de phrases
        vowels = rng.choice(list(VOWELS), 2)
        track.add(
            voice(rng.uniform(0.15, 0.5), person() * 0.75, *vowels, attack=0.03, release=0.1, rough=0.2),
            rng.uniform(0, 24), rng.uniform(0.1, 0.5),
        )
    for _ in range(45):  # quelques cris au loin
        track.add(voice(rng.uniform(0.6, 1.6), person() * 1.25, "é", "a"), rng.uniform(0, 24), rng.uniform(0.4, 0.9))
    for _ in range(500):
        track.add(clap(), rng.uniform(0, 24), rng.uniform(0.1, 0.4))
    for _ in range(7):
        track.add(whistle(), rng.uniform(0, 24), 0.7)
    track.reverb(2.2, 0.6)
    track.save("stade_ambiance", loudness=0.12)


def ooh():
    track = Track(3)
    for _ in range(260):
        track.add(
            voice(rng.uniform(0.9, 1.9), person() * 1.05, "o", "ou", attack=0.12, release=0.6, rough=0.2, bend=0.25),
            abs(rng.normal(0.05, 0.1)), rng.uniform(0.4, 1),
        )
    track.reverb(1.8, 0.45)
    track.save("stade_ooh")


def crowd_scream(track, length, people, delay):
    for _ in range(people):
        start, end = [("é", "a"), ("a", "a"), ("ou", "ou"), ("i", "a"), ("o", "a")][rng.integers(5)]
        track.add(
            voice(rng.uniform(length * 0.35, length * 0.85), person() * rng.uniform(1.2, 1.7), start, end, release=1.2, rough=0.55),
            abs(rng.normal(0, delay)), rng.uniform(0.3, 1),
        )


def roar():
    track = Track(7)
    crowd_scream(track, 5.5, 330, 0.22)
    crowd_scream(track, 3, 90, 1.6)
    for _ in range(12):
        track.add(whistle(), rng.uniform(0.4, 4.5), 1.6)
    for _ in range(700):
        track.add(clap(), 0.5 + rng.gamma(2.2, 1.0), rng.uniform(0.4, 1.2))
    track.reverb(2.4, 0.5)
    # Le gros coup de grave au moment du K.O.
    t = np.arange(int(1.6 * RATE)) / RATE
    boom = np.sin(2 * np.pi * np.cumsum(38 + 75 * np.exp(-t * 9)) / RATE) * np.exp(-t * 3.2)
    boom += 0.35 * np.convolve(rng.normal(0, 1, len(t)), np.ones(40) / 40, "same") * np.exp(-t * 14) * 6
    track.data[:, : len(t)] += boom * np.sqrt(np.mean(track.data ** 2)) * 4.5
    track.save("stade_cri_ko", fade=2, loudness=0.24)


def cheer():
    track = Track(10)
    for wave in range(3):
        for _ in range(130):
            start, end = [("é", "a"), ("ou", "ou"), ("a", "a")][rng.integers(3)]
            track.add(
                voice(rng.uniform(1.2, 3.6), person() * rng.uniform(1.1, 1.6), start, end, release=1, rough=0.45),
                wave * 2 + abs(rng.normal(0, 0.7)), rng.uniform(0.3, 1),
            )
    for _ in range(3800):
        track.add(clap(), rng.uniform(0.2, 9.3), rng.uniform(0.4, 1.3))
    for _ in range(16):
        track.add(whistle(), rng.uniform(0.5, 7), 1.6)
    track.reverb(2.2, 0.45)
    track.save("stade_victoire", fade=3, loudness=0.22)


for build in (ambience, ooh, roar, cheer):
    build()
