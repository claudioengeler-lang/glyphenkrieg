#!/usr/bin/env python3
"""Baut die Figuren der Filmsequenzen als GLB (Koerper, Kleidung, Haare, Skelett, Mimik).

Grundlage sind die freien MakeHuman-Daten (CC0) aus dem npm-Paket "ara3d-data".
Es wird nur die Datei-Sammlung gelesen, kein Code aus dem Paket ausgefuehrt.

    npm pack ara3d-data@1.4.0 && tar xzf ara3d-data-1.4.0.tgz
    python3 figuren_bauen.py package/assets ../../assets/cinema/figuren

Braucht nur numpy. Kopiert auch die benoetigten Texturen.
"""
import json
import os
import shutil
import struct
import sys
import zlib

import numpy as np

QUELLE, ZIEL = "", ""

# ---------------------------------------------------------------- Figuren
# alter: Jahre, muskel/gewicht: -1..1, ziele: feine Formregler (Name: Staerke)

FIGUREN = {
    "mira": dict(geschlecht="female", alter=43, muskel=0.2, gewicht=-0.3, groesse=0.1,
        haut="skin_middleage_caucasian_female", brauen="eyebrow001", haar="hair_rehmanpolanski_hair_bun_brown", haar_eng=.985,
        kleidung="outfit_toigo_female_double-breasted_suit",
        ziele={"head/head-oval": .4, "cheek/*-cheek-bones-incr": .55, "chin/chin-width-incr": .15, "head/head-fat-decr": .35,
               "nose/nose-hump-incr": .2, "nose/nose-scale-horiz-decr": .15, "mouth/mouth-scale-horiz-incr": .15,
               "eyes/*-eye-corner2-up": .15, "chin/chin-prominent-incr": .2, "eyes/*-eye-bag-incr": .2}),
    "brandt": dict(geschlecht="male", alter=66, muskel=0.4, gewicht=0.25, groesse=0.05,
        haut="skin_old_caucasian_male_bare", brauen="eyebrow008", haar="hair_short04", haar_eng=.985,
        kleidung="outfit_toigo_male_double-breasted_suit",
        ziele={"head/head-square": .7, "chin/chin-width-incr": .5, "chin/chin-prominent-incr": .4, "nose/nose-hump-incr": .45,
               "nose/nose-scale-vert-incr": .25, "eyebrows/eyebrows-trans-down": .4, "eyebrows/eyebrows-trans-forward": .4,
               "mouth/mouth-upperlip-volume-decr": .5, "mouth/mouth-lowerlip-volume-decr": .3, "mouth/mouth-laugh-lines-in": .5,
               "eyes/*-eye-bag-incr": .5, "cheek/*-cheek-volume-decr": .3, "neck/neck-scale-horiz-incr": .3}),
    "arak": dict(geschlecht="female", alter=54, muskel=-0.1, gewicht=-0.35, groesse=0.15, asiatisch=0.18,
        haut="skin_middleage_caucasian_female_bare", brauen="eyebrow002", haar="hair_toigo_blunt_bob",
        kleidung="huelle",
        ziele={"head/head-invertedtriangular": .5, "cheek/*-cheek-bones-incr": .7, "head/head-fat-decr": .5,
               "nose/nose-hump-incr": .45, "nose/nose-scale-vert-incr": .2, "nose/nose-point-down": .2,
               "chin/chin-width-decr": .3, "mouth/mouth-upperlip-volume-decr": .2, "eyes/*-eye-scale-incr": .15,
               "neck/neck-scale-vert-incr": .3}),
    "kael": dict(geschlecht="male", alter=41, muskel=0.3, gewicht=-0.45, groesse=0.0,
        haut="skin_middleage_caucasian_male_bare", brauen="eyebrow009", haar="hair_short02",
        kleidung="outfit_male_casualsuit05",
        ziele={"head/head-rectangular": .5, "cheek/*-cheek-bones-incr": .6, "cheek/*-cheek-volume-decr": .5,
               "chin/chin-jaw-drop-incr": .15, "nose/nose-scale-vert-incr": .2, "nose/nose-width2-incr": .2,
               "eyes/*-eye-bag-incr": .45, "mouth/mouth-scale-horiz-incr": .25}),
    "juno": dict(geschlecht="female", alter=22, muskel=0.0, gewicht=-0.4, groesse=-0.05, afrikanisch=0.3,
        haut="skin_young_caucasian_female_bare", brauen="eyebrow010", haar="hair_ponytail01",
        kleidung="huelle",
        ziele={"head/head-round": .25, "eyes/*-eye-scale-incr": .3, "nose/nose-point-up": .3, "nose/nose-scale-vert-decr": .2,
               "mouth/mouth-scale-horiz-incr": .3, "mouth/mouth-lowerlip-volume-incr": .3, "chin/chin-width-decr": .2}),
    # AXIOM traegt ein gemitteltes Gesicht, das Material macht daraus Zeichen
    "axiom": dict(geschlecht="female", alter=30, muskel=0, gewicht=0, groesse=0, neutral=True, nur_kopf=True,
        ziele={"head/head-oval": .5, "cheek/*-cheek-bones-incr": .4}),
}

# Mimik im Spiel -> Summe von Einheiten aus den Daten
MIMIK = {
    "blinzeln":     {"eye-left-closure": 1, "eye-right-closure": 1},
    "augen_weit":   {"eye-left-opened-up": 1, "eye-right-opened-up": 1},
    "augen_schmal": {"eye-left-slit": 1, "eye-right-slit": 1},
    "brauen_runter": {"eyebrows-left-down": 1, "eyebrows-right-down": 1},
    "brauen_hoch":  {"eyebrows-left-up": 1, "eyebrows-right-up": 1},
    "brauen_innen": {"eyebrows-left-inner-up": 1, "eyebrows-right-inner-up": 1},
    "mund_auf":     {"mouth-open": 1},
    "mund_rund":    {"mouth-pursing": 0.6, "mouth-protusion": 0.5},
    "mund_breit":   {"mouth-retraction": 1},
    "lippen_auf":   {"mouth-parling": 1},
    "lippen_zu":    {"mouth-compression": 1},
    "laecheln":     {"mouth-corner-puller": 1},
    "traurig":      {"mouth-depression": 1},
    "nase":         {"nose-left-elevation": 1, "nose-right-elevation": 1},
}

# Diese Knochen bleiben, alle anderen werden dem naechsten Vorfahren zugeschlagen
KNOCHEN = ["root", "spine05", "spine04", "spine03", "spine02", "spine01", "neck01", "neck02", "neck03", "head", "eye.L", "eye.R"]
for _s in "LR":
    KNOCHEN += [f"{b}.{_s}" for b in ("clavicle", "shoulder01", "upperarm01", "upperarm02", "lowerarm01", "lowerarm02", "wrist",
                                      "pelvis", "upperleg01", "upperleg02", "lowerleg01", "lowerleg02", "foot")]
    KNOCHEN += [f"finger{f}-{g}.{_s}" for f in range(1, 6) for g in range(1, 4)]


def lade(name):
    roh = open(os.path.join(QUELLE, name), "rb").read()
    d = zlib.decompress(roh, 47 if roh[:2] == b"\x1f\x8b" else -15 if roh[0] & 15 != 8 else 15)
    assert d[:4] == b"MHP1", name
    n = struct.unpack("<I", d[4:8])[0]
    kopf = json.loads(d[8:8 + n])
    typen = {"Uint32Array": "<u4", "Uint16Array": "<u2", "Uint8Array": "u1", "Float32Array": "<f4", "Int16Array": "<i2"}
    felder = {a["name"]: np.frombuffer(d, typen[a["type"]], a["length"], 8 + n + a["offset"]) for a in kopf["arrays"]}
    return kopf["meta"], felder


class Daten:
    def __init__(self):
        self.meta, self.f = lade("base.pack")
        self.basis = self.f["positions"].reshape(-1, 3).astype(np.float64)
        self.nv = len(self.basis)
        self.zmeta, z = lade("targets.pack")
        self.zidx = z["idx"].astype(int)   # Punkte und Werte sind als Unterschied zum Vorgaenger abgelegt
        # 16-Bit-Werte, in niedriges und hohes Byte getrennt
        self.zd = np.stack([(z[a + "lo"].astype(np.uint16) | (z[a + "hi"].astype(np.uint16) << 8)).astype(np.int16)
                            for a in "xyz"], 1).astype(np.float64)
        # Gewichte auf die behaltenen Knochen zusammenfassen
        namen = [b["name"] for b in self.meta["bones"]]
        eltern = {b["name"]: b["parent"] for b in self.meta["bones"]}
        def behalten(n):
            while n and n not in KNOCHEN:
                n = eltern[n]
            return n or "root"
        self.bones = [n for n in self._sortiert(namen, eltern) if n in KNOCHEN]
        self.eltern = {n: (behalten(eltern[n]) if eltern[n] else None) for n in self.bones}
        self.bmeta = {b["name"]: b for b in self.meta["bones"]}
        spalte = np.array([self.bones.index(behalten(n)) for n in namen])
        w = np.zeros((self.nv, len(self.bones)))
        zeile = np.repeat(np.arange(self.nv), np.diff(self.f["wOff"].astype(int)))
        np.add.at(w, (zeile, spalte[self.f["wBone"]]), self.f["wVal"])
        s = w.sum(1, keepdims=True)
        w[s[:, 0] < 1e-6, 0] = 1
        self.gewichte = w / w.sum(1, keepdims=True)

    @staticmethod
    def _sortiert(namen, eltern):
        fertig, rest = [], list(namen)
        while rest:
            for n in list(rest):
                if not eltern[n] or eltern[n] in fertig:
                    fertig.append(n)
                    rest.remove(n)
        return fertig

    def ziel(self, name):
        d = np.zeros((self.nv, 3))
        if name not in self.zmeta["targets"]:
            raise KeyError(name)
        a, n, s = self.zmeta["targets"][name]
        np.add.at(d, np.cumsum(self.zidx[a:a + n]), np.cumsum(self.zd[a:a + n], axis=0) * s)
        return d


def forme(D, c):
    """Grundform aus Alter, Geschlecht, Muskeln, Gewicht und Feinreglern."""
    p = D.basis.copy()
    alt = max(0.0, (c["alter"] - 25) / 65.0)
    jung = max(0.0, (25 - c["alter"]) / 13.0)
    alter = {"young": 1 - alt - jung, "old": alt, "child": jung}
    volk = {"african": c.get("afrikanisch", 0), "asian": c.get("asiatisch", 0)}
    volk["caucasian"] = 1 - sum(volk.values())
    if c.get("neutral"):
        volk = dict.fromkeys(volk, 1 / 3)
    geschlecht = {"female": .5, "male": .5} if c.get("neutral") else {c["geschlecht"]: 1}
    def stufen(v, art):
        return {f"max{art}": max(v, 0), f"min{art}": max(-v, 0), f"average{art}": 1 - abs(v)}
    for g, wg in geschlecht.items():
        for a, wa in alter.items():
            for v, wv in volk.items():
                if wg * wa * wv > 0:
                    p += D.ziel(f"macrodetails/{v}-{g}-{a}") * wg * wa * wv
            for m, wm in stufen(c["muskel"], "muscle").items():
                for k, wk in stufen(c["gewicht"], "weight").items():
                    w = wg * wa * wm * wk
                    if w <= 0:
                        continue
                    p += D.ziel(f"macrodetails/universal-{g}-{a}-{m}-{k}") * w
                    h = c["groesse"]
                    p += D.ziel(f"macrodetails/height/{g}-{a}-{m}-{k}-{'max' if h > 0 else 'min'}height") * w * abs(h)
                    p += D.ziel(f"macrodetails/proportions/{g}-{a}-{m}-{k}-idealproportions") * w * .5
    for n, w in c["ziele"].items():
        for s in ("l", "r") if "*" in n else ("",):
            p += D.ziel(n.replace("*", s)) * w
    return p


def anpassen(meta, f, p):
    """Kleidung, Haare, Augen usw. an den geformten Koerper legen."""
    refs = f["refs"].reshape(-1, 3).astype(int)
    w = f["weights"].reshape(-1, 3).astype(np.float64)
    skala = np.array([abs(p[a][i] - p[b][i]) / n for i, (a, b, n) in enumerate(meta["scale"])])
    return np.einsum("ij,ijk->ik", w, p[refs]) + f["offsets"].reshape(-1, 3) * skala, refs, w


def dreiecke(sizes, *spalten):
    sizes = sizes.astype(int)
    start = np.concatenate([[0], np.cumsum(sizes)[:-1]])
    vier = start[sizes == 4]
    drei = start[sizes == 3]
    i = np.concatenate([np.stack([vier, vier + 1, vier + 2], 1), np.stack([vier, vier + 2, vier + 3], 1),
                        np.stack([drei, drei + 1, drei + 2], 1)])
    return [s.astype(int)[i] for s in spalten]


def normalen(p, tri):
    n = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
    out = np.zeros_like(p)
    for k in range(3):
        np.add.at(out, tri[:, k], n)
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


def glaetten(p, tri, runden, fest=None):
    kanten = np.unique(np.sort(np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), axis=1), axis=0)
    for _ in range(runden):
        s, n = np.zeros_like(p), np.zeros(len(p))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(s, kanten[:, a], p[kanten[:, b]])
            np.add.at(n, kanten[:, a], 1)
        q = np.where(n[:, None] > 0, p * .5 + .5 * s / np.maximum(n, 1)[:, None], p)
        p = q if fest is None else np.where(fest[:, None], p, q)
    return p


class Glb:
    def __init__(self):
        self.bin = bytearray()
        self.j = {"asset": {"version": "2.0", "generator": "glyphenkrieg figuren_bauen.py"}, "scene": 0, "scenes": [{"nodes": []}],
                  "nodes": [], "meshes": [], "skins": [], "materials": [], "accessors": [], "bufferViews": [], "buffers": [{}]}

    def feld(self, a, typ, ziel=None, grenzen=False):
        a = np.ascontiguousarray(a)
        while len(self.bin) % 4:
            self.bin.append(0)
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": a.nbytes}
        if ziel:
            v["target"] = ziel
        self.bin += a.tobytes()
        self.j["bufferViews"].append(v)
        acc = {"bufferView": len(self.j["bufferViews"]) - 1, "count": len(a), "type": typ,
               "componentType": {"f": 5126, "I": 5125, "H": 5123, "B": 5121}[a.dtype.char if a.dtype.char != "L" else "I"]}
        if grenzen:
            acc["min"], acc["max"] = a.min(0).tolist(), a.max(0).tolist()
        self.j["accessors"].append(acc)
        return len(self.j["accessors"]) - 1

    def duenn(self, a, grenzen=False):
        """Feld, das fast nur aus Nullen besteht: nur die anderen Werte speichern."""
        i = np.flatnonzero(np.abs(a).max(1) > 1e-6)
        if len(i) == 0:
            i = np.array([0])
        views = []
        for b in (i.astype(np.uint32), np.ascontiguousarray(a[i])):
            while len(self.bin) % 4:
                self.bin.append(0)
            views.append(len(self.j["bufferViews"]))
            self.j["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": b.nbytes})
            self.bin += b.tobytes()
        acc = {"componentType": 5126, "count": len(a), "type": "VEC3",
               "sparse": {"count": len(i), "indices": {"bufferView": views[0], "componentType": 5125}, "values": {"bufferView": views[1]}}}
        if grenzen:
            acc["min"], acc["max"] = a.min(0).tolist(), a.max(0).tolist()
        self.j["accessors"].append(acc)
        return len(self.j["accessors"]) - 1

    def speichern(self, pfad):
        self.j["buffers"][0]["byteLength"] = len(self.bin)
        js = json.dumps(self.j, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        b = bytes(self.bin) + b"\0" * (-len(self.bin) % 4)
        with open(pfad, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 20 + len(js) + 8 + len(b)))
            f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(b), b"BIN\0") + b)


def bartmaske(D, p):
    """1 dort, wo Bart waechst: Oberlippe, Kinn, Kiefer bis zu den Ohren (in Metern, relativ zu Mund und Auge)."""
    j = D.meta["joints"]
    auge = (p[j["eye.L____head"]].mean(0) + p[j["eye.R____head"]].mean(0)) / 2
    kinn = p[j["jaw____tail"]].mean(0)
    h = auge[1] - kinn[1]                                # Abstand Auge-Kinn
    hoch = (p[:, 1] - kinn[1]) / h                       # 0 Kinn, 1 Auge
    vorn = p[:, 2] - auge[2]
    x = np.abs(p[:, 0]) / h
    def rampe(v, a, b):
        return np.clip((v - a) / (b - a), 0, 1)
    wange = rampe(.42 + np.clip(x - .35, 0, 1) * .9 - hoch, -.05, .06)
    hals = rampe(hoch, -.38, -.2)
    hinten = rampe(vorn, -.95, -.7)
    maske = wange * hals * hinten
    return maske


def netz(g, name, p, w, tri_v, tri_uv, uvs, morphs=None, m=0.1, farbe=None):
    """Schreibt ein Teilnetz. p/w/morphs pro Punkt, UV-Naehte werden aufgetrennt.
    UV2 ist eine Zylinder-Abwicklung in Metern (Abstand von der Vorderlinie, Hoehe):
    Der Shader legt damit Zeichen, Naehte und Linien auf die Figur."""
    n = normalen(p, tri_v)
    paare, inv = np.unique(np.stack([tri_v.ravel(), tri_uv.ravel()], 1), axis=0, return_inverse=True)
    v = paare[:, 0]
    uv = uvs[paare[:, 1]].copy()
    uv[:, 1] = 1 - uv[:, 1]
    top = np.argsort(-w[v], axis=1)[:, :4]
    tw = np.take_along_axis(w[v], top, 1)
    tw /= tw.sum(1, keepdims=True)
    F, V = np.float32, 34962
    uv2 = np.stack([np.arctan2(p[v, 0], p[v, 2] + .3) * .1, p[v, 1] * m], 1)
    prim = {"attributes": {
        "POSITION": g.feld((p[v] * m).astype(F), "VEC3", V, True), "NORMAL": g.feld(n[v].astype(F), "VEC3", V),
        "TEXCOORD_0": g.feld(uv.astype(F), "VEC2", V), "TEXCOORD_1": g.feld(uv2.astype(F), "VEC2", V), "JOINTS_0": g.feld(top.astype(np.uint8), "VEC4", V),
        "WEIGHTS_0": g.feld(tw.astype(F), "VEC4", V)},
        "indices": g.feld(inv.reshape(-1).astype(np.uint32), "SCALAR", 34963), "material": len(g.j["materials"])}
    if farbe is not None:
        prim["attributes"]["COLOR_0"] = g.feld(np.stack([farbe[v]] * 3 + [np.ones(len(v))], 1).astype(F), "VEC4", V)
    g.j["materials"].append({"name": name})
    mesh = {"name": name, "primitives": [prim]}
    if morphs:
        prim["targets"] = []
        for d in morphs.values():
            dn = normalen(p + d, tri_v) - n
            prim["targets"].append({"POSITION": g.duenn((d[v] * m).astype(F), True), "NORMAL": g.duenn(np.where(np.abs(dn[v]) < 1e-3, 0, dn[v]).astype(F))})
        mesh["extras"] = {"targetNames": list(morphs)}
        mesh["weights"] = [0.0] * len(morphs)
    g.j["meshes"].append(mesh)
    g.j["nodes"].append({"name": name, "mesh": len(g.j["meshes"]) - 1, "skin": 0})
    g.j["scenes"][0]["nodes"].append(len(g.j["nodes"]) - 1)


def baue(D, name, c):
    p = forme(D, c)
    koerper = D.f["faceVerts"].astype(int)
    p[:, 1] -= p[np.unique(koerper), 1].min()          # Fuesse auf den Boden
    morphs = {k: sum(D.ziel("expression/units/caucasian/" + z) * w for z, w in v.items()) for k, v in MIMIK.items()}
    g = Glb()

    # Skelett: jeder Knochen am Gelenk, ohne Drehung in Ruhelage
    kopf = np.array([p[D.meta["joints"][D.bmeta[b]["head"]]].mean(0) for b in D.bones]) * 0.1
    for i, b in enumerate(D.bones):
        e = D.eltern[b]
        t = kopf[i] - (kopf[D.bones.index(e)] if e else 0)
        g.j["nodes"].append({"name": b.replace(".", "_"), "translation": t.tolist()})
    for i, b in enumerate(D.bones):
        k = [j for j, x in enumerate(D.bones) if D.eltern[x] == b]
        if k:
            g.j["nodes"][i]["children"] = k
    g.j["scenes"][0]["nodes"].append(0)
    ibm = np.tile(np.eye(4), (len(D.bones), 1, 1))
    ibm[:, 3, :3] = -kopf                              # spaltenweise abgelegt
    g.j["skins"].append({"joints": list(range(len(D.bones))), "skeleton": 0,
                         "inverseBindMatrices": g.feld(ibm.astype(np.float32), "MAT4")})

    fv, fu = (D.f[k].reshape(-1, 4) for k in ("faceVerts", "faceUVs"))
    voll = np.full(len(fv), 4)
    uvs = D.f["uvs"].reshape(-1, 2).astype(np.float64)

    # Kleidung zuerst, sie blendet verdeckte Haut aus
    weg = np.zeros(D.nv, bool)
    kopfgewicht = D.gewichte[:, [D.bones.index(b) for b in ("neck02", "neck03", "head", "eye.L", "eye.R")]].sum(1)
    art = c.get("kleidung")
    teile = []
    if art == "huelle":
        # Anzug: Koerperhuelle nach aussen geschoben und geglaettet
        tri, triu = dreiecke(voll, fv.ravel(), fu.ravel())
        hand = D.gewichte[:, [i for i, b in enumerate(D.bones) if b.startswith(("wrist", "finger"))]].sum(1)
        drin = (kopfgewicht < .35) & (hand < .4)
        t = drin[tri].all(1)
        n = normalen(glaetten(p, tri, 6), tri)
        h = glaetten(p, tri, 14) + n * .16
        teile.append(("kleidung", h, D.gewichte, tri[t], triu[t]))
        rand = glaetten((~drin).astype(float)[:, None].repeat(3, 1), tri, 2)[:, 0]
        weg |= rand < .02
    elif art:
        meta, f = lade(f"proxies/{art}.pack")
        q, refs, w = anpassen(meta, f, p)
        gw = np.einsum("ij,ijk->ik", w, D.gewichte[refs])
        gw = np.maximum(gw, 0) / np.maximum(gw, 0).sum(1, keepdims=True)
        weg[f["deleteVerts"].astype(int)] = True
        netz(g, "kleidung", q, gw, *dreiecke(f["faceSizes"], f["faceVerts"], f["faceUVs"]), f["uvs"].reshape(-1, 2).astype(float))
    for (n, h, gw, tv, tu) in teile:
        netz(g, n, h, gw, tv, tu, uvs)

    sicht = ~weg[fv].all(1)
    if c.get("nur_kopf"):
        sicht &= (kopfgewicht > .02)[fv].all(1)
    netz(g, "haut", p, D.gewichte, *dreiecke(voll[sicht], fv[sicht].ravel(), fu[sicht].ravel()), uvs, morphs, farbe=bartmaske(D, p))

    def zusatz(name, datei, mimik):
        meta, f = lade(f"proxies/{datei}.pack")
        q, refs, w = anpassen(meta, f, p)
        if name == "haar":
            q[:, 0] *= c.get("haar_eng", 1.0)
        gw = np.maximum(np.einsum("ij,ijk->ik", w, D.gewichte[refs]), 0)
        gw /= gw.sum(1, keepdims=True)
        mo = {k: np.einsum("ij,ijk->ik", w, d[refs]) for k, d in morphs.items()} if mimik else None
        netz(g, name, q, gw, *dreiecke(f["faceSizes"], f["faceVerts"], f["faceUVs"]), f["uvs"].reshape(-1, 2).astype(float), mo)
    zusatz("augen", "eyes_high-poly", False)
    if not c.get("nur_kopf"):
        zusatz("brauen", "eyebrows_" + c["brauen"], True)
        zusatz("wimpern", "eyelashes_eyelashes0" + ("1" if c["geschlecht"] == "female" else "4"), True)
        zusatz("zaehne", "teeth_teeth_base", True)
        zusatz("zunge", "tongue_tongue01", True)
        zusatz("haar", c["haar"], False)
        if art != "huelle":
            zusatz("schuhe", "shoes_shoes05", False)
    g.speichern(os.path.join(ZIEL, name + ".glb"))
    print(f"{name}: {os.path.getsize(os.path.join(ZIEL, name + '.glb')) / 1e6:.1f} MB, Groesse {p[np.unique(koerper), 1].max() * .1:.2f} m")


if __name__ == "__main__":
    QUELLE, ZIEL = sys.argv[1], sys.argv[2]
    os.makedirs(ZIEL, exist_ok=True)
    D = Daten()
    for name, c in FIGUREN.items():
        if len(sys.argv) < 4 or name in sys.argv[3:]:
            baue(D, name, c)
    T = os.path.join(QUELLE, "textures")
    for c in FIGUREN.values():
        for k in ("haut", "brauen", "haar", "kleidung"):
            n = c.get(k, "huelle")
            if n == "huelle":
                continue
            n = "eyebrows_" + n if k == "brauen" else n
            # Haare und Stoff faerbt das Spiel selbst ein, deshalb nur die farblose Fassung (_dye)
            for zusatz in {"haar": ("_dye",), "kleidung": ("_dye", "_normal")}.get(k, ("",)):
                for e in (".jpg", ".png"):
                    if os.path.exists(os.path.join(T, n + zusatz + e)):
                        shutil.copy(os.path.join(T, n + zusatz + e), ZIEL)
    for n in ("eyes_grey.png", "eyes_ice.png", "eyes_darkbrown.png", "eyes_green.png", "eyes_brownlight.png",
              "outfit_shoes05.jpg", "eyelashes_eyelashes01.png", "eyelashes_eyelashes04.png", "teeth_teeth_base.png", "tongue_tongue01.jpg"):
        shutil.copy(os.path.join(T, n), ZIEL)
