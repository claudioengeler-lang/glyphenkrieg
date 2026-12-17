# GLYPHENKRIEG

Echtzeit-Strategiespiel für PC in echter 3D-Grafik, die komplett aus Schriftzeichen besteht.
Gebaut mit [Godot 4.6](https://godotengine.org/download).

## Stand: Grafik-Test (Schritt 2)

- Gelände mit Fluss, Bergen, Glyphit-Feldern und schwebenden Rasterfall-Trümmern
- Basen von Eisenbund (Bernstein) und Splittern (Grün)
- 9 Panzer, die man auswählen und fahren lassen kann
- ASCII-Shader: Helligkeit wählt das Zeichen (` .:-=+*#%@`), Objektkanten werden zu `| / - \`

## Starten

1. Godot 4.6 (Standard-Version, nicht .NET) herunterladen und entpacken.
2. Godot starten, **Importieren** klicken und die Datei `project.godot` aus diesem Ordner wählen.
3. Mit **F5** starten.

## Steuerung

| Taste | Aktion |
| --- | --- |
| Linksklick / Rahmen ziehen | Einheiten auswählen (Shift = hinzufügen) |
| Rechtsklick | ausgewählte Einheiten fahren lassen |
| WASD / Pfeiltasten / Bildschirmrand | Kamera verschieben |
| Q / E oder mittlere Maustaste | Kamera drehen |
| Mausrad | zoomen |
| F1 | ASCII-Effekt an/aus (zeigt das 3D-Bild darunter) |

## Aufbau

| Datei | Inhalt |
| --- | --- |
| `scripts/main.gd` | baut Karte, Basen, Einheiten, Kamera und Bedienung |
| `scripts/unit.gd` | Einheiten: Auswahl, Fahren |
| `scripts/models.gd` | alle Modelle: Panzer, Buggy, Gebäude beider Fraktionen |
| `scripts/rts_camera.gd` | Strategie-Kamera |
| `scripts/glyph_atlas.gd` | zeichnet die Zeichen in eine Textur |
| `shaders/ascii_post.gdshader` | wandelt das 3D-Bild in Zeichen um |

Die Werte im Shader (Zellgröße, Helligkeit, Sättigung, Kanten-Empfindlichkeit) lassen sich in `ascii_post.gdshader` oben anpassen.

## Bilder

![ASCII](docs/ascii.png)

Ohne ASCII-Effekt (F1):

![3D](docs/raw.png)
