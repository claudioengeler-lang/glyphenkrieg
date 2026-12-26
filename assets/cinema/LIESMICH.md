# Filmsequenzen

18 Sequenzen für die Kampagne. Godot rendert sie live in der Auflösung des Fensters, auf einem 4K-Bildschirm also in 4K.

**Ansehen:** `scenes/kino.tscn` öffnen und F6 drücken. Esc oder Leertaste überspringt eine Sequenz.

## Im Spiel abspielen

```gdscript
var film := preload("res://scenes/cutscene.tscn").instantiate()
film.sequence_id = "m01_start"          # vor add_child setzen
film.finished.connect(film.queue_free)
add_child(film)
```

`finished` kommt am Ende, beim Überspringen und sofort bei einer unbekannten Kennung. Die Sequenz läuft auch, wenn das Spiel pausiert ist.

| Kennung | Zeitpunkt |
| --- | --- |
| `akt1_intro` | Beginn der Kampagne |
| `m01_start` bis `m12_start` | vor der jeweiligen Mission |
| `akt1_ende`, `akt2_ende` | nach Mission 4 und nach Mission 8 |
| `ende_reset`, `ende_raster`, `ende_geteilt` | nach Mission 12, je nach Entscheidung des Spielers |

Die Entscheidung selbst trifft der Spieler im Spiel, nicht im Film.

## Durch echte Aufnahmen ersetzen

- **Ganze Sequenz:** Video als Ogg Theora unter `assets/cinema/film/<kennung>.ogv` ablegen. Es läuft dann anstelle der gerenderten Szene.
  `ffmpeg -i aufnahme.mp4 -c:v libtheora -q:v 9 -c:a libvorbis -q:a 6 m01_start.ogv`
- **Nur eine Stimme:** `ton/stimmen/<kennung>_<nr>.ogg` ersetzen (die Nummer zählt alle Zeilen der Sequenz durch, auch die von AXIOM).
  Danach mit `stimmen_bauen.py … --nur-pegel` Länge und Lippenbewegung neu berechnen.

## Drehbuch ändern

`drehbuch.json` ist die einzige Quelle für Bild, Untertitel und Stimmen.

| Feld | Bedeutung |
| --- | --- |
| `ort` | `bunker`, `bruecke[:stadt]`, `zelle`, `labor[:zerstoert\|:kiesel]`, `wildnis[:feuer\|:geteilt]`, `nest`, `spiegelstadt`, `kern` |
| `musik` | Datei aus `ton/` |
| `besetzung` | je Figur `pos` [x, z], `pose` (`ruhig`, `stramm`, `ruecken`, `sitzen`), wahlweise `blick` in Grad, `holo`, `raster` (0 bis 1), `ohne_rang` |
| `kamera` | `nah:figur`, `halb:figur`, `schulter:figur:von`, `zwei:a:b`, `total:n`, `detail:n` |
| `fahrt` | `still`, `rein`, `raus`, `links`, `rechts`, `hoch`, `hand` |
| `fx` | `zeichenregen`, `beben`, `blitz`, `riss` |
| `zeilen` | `wer`, `text`, `gefuehl` (`ruhig`, `froh`, `traurig`, `wut`, `streng`, `angst`), `off` für eine Stimme aus dem Hintergrund |

`ort` und `besetzung` einer Einstellung gelten weiter, bis eine spätere sie ändert. Die Dauer ergibt sich aus den Stimmen, `dauer` ist die Mindestlänge.

## Neu erzeugen

Die Skripte liegen in `tools/cinema/`, der Aufruf steht jeweils im Kopf der Datei: `figuren_bauen.py`, `stimmen_bauen.py`, `musik_bauen.py`.

## Herkunft und Lizenzen

- **Figuren:** Körper, Kleidung, Haare und Texturen aus den MakeHuman-Daten (CC0), bezogen über das npm-Paket `ara3d-data` 1.4.0. Gesichter, Mimik und Uniformteile sind eigene Zusammenstellungen.
- **Stimmen:** Platzhalter vom Computer (Piper, Stimmen v0.0.2): thorsten und kerstin (CC0), karlsson, ramona und eva_k (M-AILABS-Datensatz). Vor einer Veröffentlichung die Lizenzhinweise der M-AILABS-Stimmen prüfen oder diese Stimmen ersetzen.
- **Musik und Geräusche:** selbst berechnet, keine fremden Aufnahmen.
