# GLYPHENKRIEG

Echtzeit-Strategiespiel für PC in echter 3D-Grafik, die komplett aus Schriftzeichen besteht.
Gebaut mit [Godot 4.6](https://godotengine.org/download). Alle Modelle, Karten, Bilder und Geräusche entstehen im Code.

![Schlacht](docs/schlacht.png)

## Was drin ist

- **Drei Fraktionen**, die sich verschieden spielen, mit zusammen 30 Einheiten:
  - **Eisenbund**: schwere Panzer, Artillerie, starke Verteidigung, braucht Strom.
  - **Splitter**: billig, schnell und viele. Bauen nur auf Wucherboden, brauchen keinen Strom, verwerten Wracks.
  - **Kollektiv Nova**: teuer und stark, schwebt über Wasser, hat Schilde. Das Hauptgebäude kann umziehen.
- **Basisbau** mit Energie, Voraussetzungen und drei Technikstufen, dazu Türme, Flak, Wälle und Minen
- **Wirtschaft**: Glyphit sammeln, Glyphenquellen erobern, Schrott bergen
- **Kampf** mit Schadensarten gegen Panzerungen, Erfahrungsrängen, Fähigkeiten, Lufteinheiten und besetzbaren Ruinen
- **Forschung, je eine Supereinheit und eine Superkraft** pro Fraktion
- **Kampagne Akt 1** mit vier Missionen
- **Gefecht** gegen bis zu drei Computergegner auf drei Karten, in drei Schwierigkeitsgraden, mit Bündnissen
- Nebel des Krieges, Minikarte, Einheiten-Lexikon

Noch nicht dabei: Speichern mitten im Gefecht, Musik im Gefecht, Schiffe sowie die Akte 2 und 3.

## Starten

1. Godot 4.6 (Standard-Version, nicht .NET) herunterladen und entpacken.
2. Godot starten, **Importieren** klicken und die Datei `project.godot` aus diesem Ordner wählen.
3. Mit **F5** starten.

Eine fertige Windows-Datei entsteht mit `godot --headless --export-release Windows` (Ordner `export/windows` vorher anlegen).

## Erste Schritte

Reaktor bauen, dann Raffinerie, Kaserne und Fahrzeugwerk. In der Seitenleiste ein Gebäude anklicken, warten,
bis `FERTIG` darauf steht, noch einmal anklicken und den Bauplatz wählen. Splitter lassen den Reaktor weg.

## Steuerung

| Taste | Aktion |
| --- | --- |
| Linksklick / Rahmen ziehen | auswählen (Umschalt = hinzufügen, Doppelklick = gleiche Einheiten) |
| Rechtsklick | bewegen, angreifen, sammeln, erobern, betreten, Sammelpunkt setzen |
| Umschalt + Rechtsklick | Befehl anhängen |
| Strg + Rechtsklick | Beschuss erzwingen |
| F / X / H | Angriffsmarsch / Halt / Stellung halten |
| C | Fähigkeit der Einheit, Besatzung abziehen, Nova-Kern lösen |
| G / T | ganze Armee / alle vom gleichen Typ |
| Strg + 1 bis 9, dann 1 bis 9 | Gruppe bilden und rufen (doppelt = hinspringen) |
| R / V | reparieren / verkaufen |
| Leertaste / Rücktaste | zur letzten Meldung / zur Basis |
| WASD, Pfeile, Bildschirmrand | Kamera verschieben |
| Q / E oder mittlere Maustaste, Mausrad | drehen, zoomen |
| + / - | Spieltempo |
| Esc oder P | Pause |
| F1 | ASCII-Effekt an/aus |

In der Bauleiste: Umschalt + Klick stellt fünf Stück ein, Rechtsklick nimmt einen Auftrag zurück und erstattet das Geld.

## Aufbau

| Datei | Inhalt |
| --- | --- |
| `scripts/main.gd` | Einstieg: Menü, Filme, Missionen, Fortschritt |
| `scripts/game/defs.gd` | **alle Spielwerte**: Einheiten, Gebäude, Forschung, Superkräfte |
| `scripts/game/game.gd` | Spielleitung: Takt, Schaden, Sicht, Sieg |
| `scripts/game/entity.gd`, `unit.gd`, `building.gd` | Verhalten von Einheiten und Gebäuden |
| `scripts/game/player_state.gd` | Guthaben, Energie, Bauschlangen, Forschung |
| `scripts/game/ai_player.gd` | Computergegner |
| `scripts/game/mission.gd` | Missionen |
| `scripts/game/world.gd` | Karten, Wegfindung, Glyphit |
| `scripts/game/model_factory.gd`, `scripts/models.gd` | 3D-Modelle |
| `scripts/game/hud.gd`, `controls.gd`, `minimap.gd`, `menu.gd` | Bedienung |
| `scripts/game/fx.gd`, `sounds.gd` | Effekte und Geräusche |
| `scripts/rts_camera.gd`, `scripts/glyph_atlas.gd`, `shaders/ascii_post.gdshader` | Kamera und ASCII-Bild |

Zwischensequenzen spielt das Spiel aus `scenes/cutscene.tscn` ab, sofern die Datei vorhanden ist.

## Tests

```
godot --headless --fixed-fps 30 -- --test=bedienung     # spielt mit simulierter Maus und Tastatur
godot --headless --fixed-fps 30 -- --test=missionen     # Sieg und Niederlage der Missionen
godot --headless --fixed-fps 30 -- --test=ki --a=0 --b=1 --map=krater --minutes=20     # KI gegen KI
```

Fraktionen: 0 Eisenbund, 1 Splitter, 2 Kollektiv Nova. Karten: `lauterfurt`, `krater`, `scherbensee`.

## Bilder

![Basis des Eisenbunds](docs/eisenbund.png)

![Basis des Kollektivs Nova](docs/nova.png)
