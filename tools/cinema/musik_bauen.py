#!/usr/bin/env python3
"""Berechnet Musik und Geraeusche der Filmsequenzen (eigene Klaenge, keine Samples).

    python3 musik_bauen.py ../../assets/cinema/ton      # braucht numpy und ffmpeg
"""
import os
import subprocess
import sys

import numpy as np

SR = 32000
rng = np.random.default_rng(2071)


def hz(n):
    return 440 * 2 ** ((n - 69) / 12)


def huelle(n, an, ab):
    t = np.arange(n) / SR
    return np.clip(t / an, 0, 1) * np.clip((n / SR - t) / ab, 0, 1)


def tief(x, f):
    """weicher Tiefpass im Frequenzraum"""
    X = np.fft.rfft(x)
    q = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X / (1 + (q / f) ** 4), len(x))


def flaeche(noten, dauer, hell=900, an=1.5, ab=2.0):
    n = int(dauer * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for m in noten:
        for v in (-.06, 0, .07):
            f = hz(m + v)
            p = rng.random() * 6.28
            for h in range(1, 9):
                x += np.sin(2 * np.pi * f * h * t + p * h) / h ** 1.25
    return tief(x, hell) * huelle(n, an, ab) / len(noten) / 3


def zupfen(m, dauer=1.6, art="saite"):
    n = int(dauer * SR)
    t = np.arange(n) / SR
    f = hz(m)
    if art == "glas":
        return (np.sin(2 * np.pi * f * t) + .5 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 5) + .2 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 9)) * np.exp(-t * 2.6) * np.clip(t / .004, 0, 1)
    if art == "klavier":
        return sum(np.sin(2 * np.pi * f * h * (1 + .0004 * h * h) * t) * np.exp(-t * (1.1 + .7 * h)) / h ** 1.5 for h in range(1, 8)) * np.clip(t / .006, 0, 1)
    return sum(np.sin(2 * np.pi * f * h * t) * np.exp(-t * (3 + 1.8 * h)) / h for h in range(1, 10)) * np.clip(t / .003, 0, 1)


def trommel(f0=58, dauer=.7, rausch=.15):
    n = int(dauer * SR)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * (f0 * t + 22 * (1 - np.exp(-t * 28)) / 28 * 2)) * np.exp(-t * 7)
    return x + tief(rng.normal(size=n), 1800) * np.exp(-t * 32) * rausch * 6


class Spur:
    def __init__(self, dauer):
        self.n = int(dauer * SR)
        self.x = np.zeros((self.n, 2))

    def dazu(self, a, zeit, laut=1.0, seite=0.0):
        i = int(zeit * SR)
        idx = (i + np.arange(len(a))) % self.n          # laeuft nahtlos in den Anfang
        for k, g in ((0, 1 - max(seite, 0)), (1, 1 + min(seite, 0))):
            np.add.at(self.x[:, k], idx, a * laut * g)

    def fertig(self, pfad, hall=.35, laut=-20):
        X = np.fft.rfft(self.x, axis=0)
        m = int(2.6 * SR)
        ir = np.zeros((self.n, 2))
        for k in (0, 1):
            ir[:m, k] = tief(rng.normal(size=m), 3500) * np.exp(-np.arange(m) / SR * 2.4)
        ir /= np.sqrt((ir ** 2).sum(0))
        nass = np.fft.irfft(X * np.fft.rfft(ir, axis=0), self.n, axis=0)
        speichern(self.x * (1 - hall * .5) + nass * hall, pfad, laut)


def speichern(x, pfad, laut):
    if x.ndim == 1:
        x = np.stack([x, x], 1)
    r = np.sqrt((x ** 2).mean())
    x = np.tanh(x / r * 10 ** (laut / 20) * 1.1)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", pfad],
                   input=x.astype("<f4").tobytes(), check=True)


def eisenbund(z):
    b = 60 / 72
    s = Spur(b * 32)
    for i, (akk, bass) in enumerate([([50, 57, 62, 65], 26), ([46, 53, 58, 65], 22), ([43, 50, 58, 62], 31), ([45, 52, 57, 61], 33)]):
        t = i * b * 8
        s.dazu(flaeche(akk, b * 9, 520), t, .8)
        s.dazu(flaeche([bass, bass + 12], b * 9, 220, .3), t, 1.3)
        for k in range(8):
            s.dazu(trommel(52), t + k * b, .55 if k % 4 == 0 else .25)
            if k % 2:
                s.dazu(trommel(150, .2, .5), t + k * b, .1, .3)
                s.dazu(trommel(150, .2, .5), t + (k + .75) * b, .06, -.3)
    for t, m, d in [(4, 62, 3), (7, 65, 1), (8, 69, 6), (16, 70, 3), (19, 69, 1), (20, 67, 4), (24, 64, 3), (27, 65, 1), (28, 61, 4)]:
        s.dazu(flaeche([m], d * b + .6, 1100, .15, .6), t * b, .55, -.2)
    s.fertig(z + "eisenbund.ogg")


def splitter(z):
    b = 60 / 96
    s = Spur(b * 48)
    s.dazu(flaeche([40, 47, 52], b * 26, 380), 0, .8)
    s.dazu(flaeche([38, 45, 53], b * 26, 380), 24 * b, .8)
    for t in range(48):
        if t % 8 in (0, 3, 6):
            s.dazu(trommel(70, .5), t * b, .5)
        if t % 8 in (2, 5):
            s.dazu(trommel(115, .3, .3), (t + .5) * b, .25, .4 if t % 3 else -.4)
    skala = [52, 55, 57, 59, 62, 64, 67]
    m = 3
    for t in np.arange(0, 48, .5):
        if rng.random() < .55:
            m = int(np.clip(m + rng.integers(-2, 3), 0, 6))
            s.dazu(zupfen(skala[m] - (2 if t >= 24 and skala[m] in (55, 67) else 0)), t * b, .3, rng.uniform(-.6, .6))
    # summende Kinderstimmen im Rauschen
    for t, n, d in [(8, 71, 4), (12, 74, 2), (14, 72, 2), (16, 71, 6), (32, 69, 4), (36, 72, 2), (38, 71, 2), (40, 67, 6)]:
        n_ = int((d * b + .8) * SR)
        tt = np.arange(n_) / SR
        v = np.sin(2 * np.pi * hz(n) * tt + 4.0 * np.sin(2 * np.pi * 5.2 * tt) * .12)
        s.dazu(v * huelle(n_, .4, .7), t * b, .10, .3)
        s.dazu(v * huelle(n_, .5, .7), t * b + .04, .07, -.4)
    s.fertig(z + "splitter.ogg", .5, -21)


def nova(z):
    b = 60 / 84
    s = Spur(b * 32)
    for i, akk in enumerate([[57, 64, 71, 73], [54, 61, 69, 76], [50, 57, 66, 73], [52, 59, 68, 74]]):
        t = i * 8 * b
        s.dazu(flaeche(akk, b * 10, 1600, 2.5, 2.5), t, .55)
        s.dazu(flaeche([akk[0] - 24], b * 9, 200), t, .8)
        for k in range(32):
            n = akk[[0, 2, 1, 3, 2, 1, 3, 2][k % 8]] + (12 if k % 3 else 24)
            s.dazu(zupfen(n, 1.4, "glas"), t + k * b / 4, .10 + .05 * (k % 4 == 0), np.sin(k * .7) * .7)
    s.fertig(z + "nova.ogg", .6, -22)


def axiom(z):
    s = Spur(28)
    s.dazu(flaeche([28, 34, 40, 41], 30, 300, 3, 3), 0, 1.2)
    s.dazu(flaeche([63, 64, 70], 16, 900, 5, 5), 6, .25)
    for t in np.arange(0, 28, 1.4):
        s.dazu(trommel(38, 1.1, .02), t, .7)
        s.dazu(trommel(38, .9, .02), t + .33, .35)
    for t in np.arange(0, 28, .175):
        if rng.random() < .5:
            n = int(.05 * SR)
            f = rng.choice([880, 1320, 1760, 2093, 2637, 3520])
            s.dazu(np.sign(np.sin(2 * np.pi * f * np.arange(n) / SR)) * huelle(n, .002, .03), t, .035, rng.uniform(-.9, .9))
    s.fertig(z + "axiom.ogg", .45, -21)


def rasterfall(z):
    b = 60 / 60
    s = Spur(b * 32)
    for i, (akk, bass) in enumerate([([57, 60, 64], 33), ([53, 57, 60], 29), ([48, 55, 64], 36), ([52, 56, 62], 28)]):
        t = i * 8 * b
        s.dazu(flaeche(akk, b * 10, 700, 2.5, 2.5), t, .5)
        s.dazu(flaeche([bass], b * 9, 200), t, .7)
        for k, n in enumerate([akk[0], akk[1], akk[2], akk[1] + 12, akk[2], akk[1], akk[2], akk[0] + 12]):
            s.dazu(zupfen(n, 3, "klavier"), t + k * b, .4, -.2)
    for t, m in [(0, 76), (3, 72), (4, 71), (6, 69), (8, 72), (11, 69), (12, 65), (16, 67), (19, 72), (20, 76), (22, 74), (24, 74), (27, 71), (28, 68)]:
        s.dazu(zupfen(m, 3.5, "klavier"), t * b, .5, .2)
    s.fertig(z + "rasterfall.ogg", .55, -21)


def geraeusche(z):
    n = int(2.2 * SR)                                     # Bild zerfaellt in Zeichen
    t = np.arange(n) / SR
    x = np.zeros(n)
    for _ in range(170):
        i = int(rng.beta(1.5, 1.7) * (n - 2000))
        d = int(rng.uniform(.008, .04) * SR)
        x[i:i + d] += np.sin(2 * np.pi * rng.uniform(900, 5200) * t[:d]) * huelle(d, .001, .006)[:len(x[i:i + d])] * rng.uniform(.2, 1)
    x += tief(rng.normal(size=n), 2600) * np.sin(np.pi * t / 2.2) ** 2 * .9
    speichern(x * huelle(n, .05, .5), z + "zerfall.ogg", -21)
    n = int(3 * SR)
    t = np.arange(n) / SR
    speichern((tief(rng.normal(size=n), 90) * 9 + np.sin(2 * np.pi * 34 * t) * .6) * np.exp(-t * 1.1) * np.clip(t / .05, 0, 1), z + "beben.ogg", -17)
    n = int(1.4 * SR)
    t = np.arange(n) / SR
    kn = tief((rng.random(n) < .02 * np.exp(-t * 3)).astype(float) * rng.normal(size=n), 7000) * 20
    speichern(kn + np.sin(2 * np.pi * (1800 * np.exp(-t * 5) + 60) * t) * np.exp(-t * 5), z + "blitz.ogg", -20)
    n = int(.045 * SR)                                    # Schreibgeraeusch von AXIOM
    t = np.arange(n) / SR
    speichern(np.concatenate([(np.sin(2 * np.pi * 1320 * t) + .5 * np.sign(np.sin(2 * np.pi * 660 * t))) * huelle(n, .002, .03), np.zeros(1600)]), z + "tippen.ogg", -24)


if __name__ == "__main__":
    z = sys.argv[1].rstrip("/") + "/"
    os.makedirs(z, exist_ok=True)
    for f in (eisenbund, splitter, nova, axiom, rasterfall, geraeusche):
        f(z)
