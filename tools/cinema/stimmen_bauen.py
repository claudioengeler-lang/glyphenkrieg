#!/usr/bin/env python3
"""Erzeugt die vorlaeufigen Sprechertexte aus drehbuch.json mit freien Piper-Stimmen.

    python3 stimmen_bauen.py ORDNER_MIT_STIMMEN ../../assets/cinema

Stimmen (github.com/rhasspy/piper, Version v0.0.2): thorsten-low und kerstin-low (CC0),
karlsson-low, ramona-low und eva_k-x-low (M-AILABS-Datensatz). Braucht piper-tts, numpy, ffmpeg.

Jede Zeile wird ton/stimmen/<sequenz>_<nr>.ogg. Wer echte Sprecher aufnimmt, ersetzt
einfach die Datei; danach mit --nur-pegel die Lippenbewegung neu berechnen.
"""
import glob
import json
import os
import subprocess
import sys
import unicodedata

import numpy as np

# Figur: Stimme, Sprechtempo (groesser = langsamer), Tonhoehe, Hall (0..1), Zusatzfilter
STIMMEN = {
    "mira":   ("kerstin-low", 1.02, 0.97, ""),
    "brandt": ("thorsten-low", 1.16, 0.84, "bass=g=4:f=140"),
    "arak":   ("ramona-low", 1.04, 1.0, ""),
    "kael":   ("karlsson-low", 1.06, 0.92, "chorus=0.8:0.6:22|31:0.22|0.18:0.4|0.3:1.6|2.1"),
    "juno":   ("eva_k-x-low", 0.95, 1.05, ""),
}
RATE = 16000


def laute_ids(stimme, text):
    """Piper zerlegt das "ch" aus "ich" in c + Haken; die Stimmen kennen nur das ganze Zeichen."""
    fertig = []
    for satz in stimme.phonemize(text):
        fertig.append(list(unicodedata.normalize("NFC", "".join(satz)).replace("c\u0327", "\u00e7")))
    return [stimme.phonemes_to_ids(p) for p in fertig]


def pegel(pfad):
    roh = subprocess.run(["ffmpeg", "-v", "error", "-i", pfad, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(roh, np.float32)
    n = RATE // 50
    a = a[:len(a) // n * n].reshape(-1, n)
    r = np.sqrt((a ** 2).mean(1))
    return len(a) / 50, np.round(np.clip(r / (np.percentile(r, 92) + 1e-6), 0, 1), 2).tolist()


def main():
    ordner, ziel = sys.argv[1], sys.argv[2]
    nur_pegel = "--nur-pegel" in sys.argv
    aus = os.path.join(ziel, "ton", "stimmen")
    os.makedirs(aus, exist_ok=True)
    buch = json.load(open(os.path.join(ziel, "drehbuch.json"), encoding="utf-8"))
    geladen, daten = {}, {}
    for s in buch["sequenzen"]:
        nr = 0
        for e in s["einstellungen"]:
            for z in e["zeilen"]:
                nr += 1
                if z["wer"] == "axiom":
                    continue
                name = f"{s['id']}_{nr:02d}"
                pfad = os.path.join(aus, name + ".ogg")
                if not nur_pegel:
                    from piper import PiperVoice, SynthesisConfig
                    modell, tempo, hoehe, filt = STIMMEN[z["wer"]]
                    if modell not in geladen:
                        geladen[modell] = PiperVoice.load(glob.glob(os.path.join(ordner, modell, "*.onnx"))[0])
                    ausruf = z.get("gefuehl") in ("wut", "angst")
                    langsam = z.get("gefuehl") == "traurig"
                    t = tempo * (0.93 if ausruf else 1.09 if langsam else 1.0) * hoehe
                    cfg = SynthesisConfig(length_scale=t, noise_scale=0.75 if ausruf else 0.6, noise_w_scale=0.85)
                    # "Glyphit" klingt sonst englisch
                    text = z["text"].replace("Glyphit", "Glüfiet").replace("AXIOM", "Axiom").replace(" ...", ".")
                    st, stuecke = geladen[modell], []
                    for ids in laute_ids(st, text):
                        a = st.phoneme_ids_to_audio(ids, cfg)
                        a = np.asarray(a[0] if isinstance(a, tuple) else a, np.float32).squeeze()
                        a = a / max(np.abs(a).max(), 1e-4) * 0.9
                        stuecke += [(a * 32767).astype("<i2").tobytes(), b"\0\0" * int(RATE * 0.28)]
                    roh = b"".join(stuecke[:-1])
                    f = f"asetrate={int(RATE * hoehe)},aresample=32000,highpass=f=70,"
                    f += (filt + ",") if filt else ""
                    f += "acompressor=threshold=-20dB:ratio=3:attack=8:release=120,aecho=0.9:0.5:23|41|67:0.10|0.07|0.05,loudnorm=I=-18:TP=-2,aresample=32000"
                    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-af", f, "-c:a", "libvorbis", "-q:a", "3", pfad], input=roh, check=True)
                dauer, p = pegel(pfad)
                daten[name] = {"dauer": round(dauer, 2), "pegel": p}
    json.dump(daten, open(os.path.join(ziel, "ton", "stimmen.json"), "w"), separators=(",", ":"))
    print(len(daten), "Zeilen,", round(sum(d["dauer"] for d in daten.values())), "Sekunden")


main()
