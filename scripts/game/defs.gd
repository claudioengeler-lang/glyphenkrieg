class_name Defs
extends RefCounted
## Alle Spielwerte an einer Stelle: Fraktionen, Waffen, Einheiten, Gebaeude, Forschung.
## Wer das Spiel ausbalancieren will, aendert nur diese Datei.

enum Faction { EISENBUND, SPLITTER, NOVA }

const FACTIONS := {
	Faction.EISENBUND: {
		"name": "Eisenbund", "color": Color(1.0, 0.62, 0.15),
		"desc": "Schwere Panzer und starke Verteidigung. Langsam, aber kaum aufzuhalten.",
		"power": "trommelfeuer",
	},
	Faction.SPLITTER: {
		"name": "Splitter", "color": Color(0.35, 1.0, 0.3),
		"desc": "Schnell und billig, braucht keine Energie. Baut nur auf eigenem Wucherboden und verwertet Wracks.",
		"power": "wildwuchs",
	},
	Faction.NOVA: {
		"name": "Kollektiv Nova", "color": Color(0.25, 0.85, 1.0),
		"desc": "Teure Hightech-Truppen mit Strahlen, Schilden und einer Basis, die umziehen kann.",
		"power": "rasterspeer",
	},
}

## Farben fuer weitere Spieler mit derselben Fraktion.
const SPARE_COLORS := [Color(1.0, 0.25, 0.22), Color(0.95, 0.9, 0.85), Color(1.0, 0.45, 0.8)]

## Zahlungen pro Sekunde, die ein Bauplatz verbaut. Bauzeit = Preis / BUILD_RATE.
const BUILD_RATE := 45.0
## Tempo-Zuwachs je weiterem Gebaeude derselben Art.
const EXTRA_FACTORY := 0.35
const LOW_POWER_RATE := 0.45
const SELL_REFUND := 0.5
const REPAIR_COST := 0.35          # voller Neuwert * Faktor fuer eine Komplettreparatur
const UNIT_LIMIT := 90

# ------------------------------------------------------------ Schaden

## Schadensart gegen Panzerung. Hier steckt das Stein-Schere-Papier des Spiels.
const DAMAGE := {
	"kugel":   {"inf": 1.0, "leicht": 0.45, "schwer": 0.15, "bau": 0.12, "luft": 0.7},
	"kanone":  {"inf": 0.35, "leicht": 1.0, "schwer": 0.9, "bau": 0.65, "luft": 0.0},
	"rakete":  {"inf": 0.25, "leicht": 1.0, "schwer": 1.15, "bau": 0.55, "luft": 1.0},
	"energie": {"inf": 0.8, "leicht": 1.0, "schwer": 0.85, "bau": 0.6, "luft": 0.9},
	"spreng":  {"inf": 1.0, "leicht": 0.7, "schwer": 0.5, "bau": 1.2, "luft": 0.2},
	"saeure":  {"inf": 0.8, "leicht": 0.9, "schwer": 1.1, "bau": 0.9, "luft": 0.3},
	"flak":    {"inf": 0.7, "leicht": 0.35, "schwer": 0.15, "bau": 0.1, "luft": 1.5},
	"biss":    {"inf": 1.3, "leicht": 0.9, "schwer": 0.7, "bau": 1.0, "luft": 0.0},
}

const ARMOR_NAMES := {"inf": "Infanterie", "leicht": "leichte Fahrzeuge", "schwer": "Panzer",
	"bau": "Gebäude", "luft": "Lufteinheiten"}

# ------------------------------------------------------------ Einheiten
## cat: inf | veh   move: ground | hover | air
## w: Liste der Waffen. t = Ziele: g(round), a(ir), ga
## fx: bullet | shell | rocket | beam | arc | acid | mortar | melee | bell

const UNITS := {
	# ---------------- Eisenbund
	"grenadier": {"f": 0, "name": "Grenadier", "cat": "inf", "tier": 0, "cost": 150, "hp": 130, "armor": "inf",
		"speed": 6.5, "sight": 30.0, "radius": 0.8, "move": "ground", "icon": "i",
		"w": [{"dmg": 14, "type": "kugel", "range": 20.0, "rate": 0.7, "t": "ga", "fx": "bullet"}],
		"ability": "granate",
		"desc": "Billige Infanterie. Stark gegen Infanterie, schwach gegen Panzer. C: Sprenggranate gegen Gebäude."},
	"panzerknacker": {"f": 0, "name": "Panzerknacker", "cat": "inf", "tier": 0, "cost": 300, "hp": 120, "armor": "inf",
		"speed": 5.5, "sight": 32.0, "radius": 0.8, "move": "ground", "icon": "r",
		"w": [{"dmg": 46, "type": "rakete", "range": 26.0, "rate": 2.2, "t": "ga", "fx": "rocket"}],
		"desc": "Raketenschütze. Stark gegen Panzer und Lufteinheiten, schwach gegen Infanterie."},
	"sappeur": {"f": 0, "name": "Sappeur", "cat": "inf", "tier": 0, "cost": 500, "hp": 100, "armor": "inf",
		"speed": 6.0, "sight": 24.0, "radius": 0.8, "move": "ground", "icon": "+", "engineer": true, "ability": "mine",
		"desc": "Erobert feindliche und neutrale Gebäude, repariert eigene. C: legt eine Mine (100)."},
	"schuerfer": {"f": 0, "name": "Schürfer", "cat": "veh", "tier": 0, "cost": 1200, "hp": 1100, "armor": "schwer",
		"speed": 7.0, "sight": 24.0, "radius": 2.6, "move": "ground", "harvest": 700, "gather": 70.0, "crush": true,
		"needs": "refinery",
		"w": [{"dmg": 10, "type": "kugel", "range": 16.0, "rate": 0.4, "t": "g", "fx": "bullet"}],
		"desc": "Gepanzerter Sammler mit Maschinengewehr. Lädt viel, fährt langsam."},
	"amboss": {"f": 0, "name": "Amboss-Panzer", "cat": "veh", "tier": 0, "cost": 850, "hp": 620, "armor": "schwer",
		"speed": 8.5, "sight": 32.0, "radius": 2.3, "move": "ground", "crush": true, "ability": "stellung",
		"w": [{"dmg": 62, "type": "kanone", "range": 27.0, "rate": 1.9, "t": "g", "fx": "shell"}],
		"desc": "Hauptkampfpanzer, überrollt Infanterie. C: Stellung (steht fest, nimmt 40 % weniger Schaden)."},
	"greif": {"f": 0, "name": "Greif-Flakwagen", "cat": "veh", "tier": 1, "cost": 650, "hp": 330, "armor": "leicht",
		"speed": 12.0, "sight": 38.0, "radius": 2.0, "move": "ground",
		"w": [{"dmg": 17, "type": "flak", "range": 36.0, "rate": 0.35, "t": "a", "fx": "bullet"},
			{"dmg": 13, "type": "flak", "range": 22.0, "rate": 0.4, "t": "g", "fx": "bullet"}],
		"desc": "Schnelle Flugabwehr, hilft auch gegen Infanterie. Schwach gegen Panzer."},
	"moerser": {"f": 0, "name": "Mörser-Raupe", "cat": "veh", "tier": 1, "cost": 1150, "hp": 300, "armor": "leicht",
		"speed": 6.5, "sight": 30.0, "radius": 2.3, "move": "ground",
		"w": [{"dmg": 105, "type": "spreng", "range": 58.0, "min": 16.0, "rate": 4.5, "t": "g", "fx": "mortar", "splash": 5.5}],
		"desc": "Artillerie mit großer Reichweite. Stark gegen Gebäude und Gruppen, wehrlos im Nahkampf."},
	"glocke": {"f": 0, "name": "Zeppelin „Glocke“", "cat": "veh", "tier": 2, "cost": 1900, "hp": 1500, "armor": "luft",
		"speed": 6.0, "sight": 34.0, "radius": 4.0, "move": "air", "alt": 17.0,
		"w": [{"dmg": 95, "type": "spreng", "range": 9.0, "rate": 2.4, "t": "g", "fx": "bell", "splash": 11.0}],
		"desc": "Schwere Klangwaffe in der Luft: Jeder Glockenschlag lässt Gebäude und Truppen darunter zerfallen."},
	"koloss": {"f": 0, "name": "Koloss", "cat": "veh", "tier": 3, "cost": 4200, "hp": 5200, "armor": "schwer",
		"speed": 5.0, "sight": 42.0, "radius": 4.6, "move": "ground", "crush": true, "super": true, "limit": 1,
		"w": [{"dmg": 190, "type": "kanone", "range": 38.0, "rate": 2.4, "t": "g", "fx": "shell", "splash": 4.0},
			{"dmg": 34, "type": "rakete", "range": 34.0, "rate": 0.9, "t": "a", "fx": "rocket"}],
		"desc": "Riesiger Schreitpanzer. Nur einer erlaubt, alle Spieler werden beim Bau gewarnt."},
	"kommandowagen": {"f": 0, "name": "Kommandowagen", "cat": "veh", "tier": 1, "cost": 2800, "hp": 1000, "armor": "schwer",
		"speed": 5.5, "sight": 28.0, "radius": 3.0, "move": "ground", "ability": "aufbau", "deploys": "e_hq",
		"desc": "C: baut sich zur Kommandozentrale auf und gründet so eine zweite Basis."},

	# ---------------- Splitter
	"streuner": {"f": 1, "name": "Streuner", "cat": "inf", "tier": 0, "cost": 100, "hp": 78, "armor": "inf",
		"speed": 8.5, "sight": 28.0, "radius": 0.7, "move": "ground", "icon": "s",
		"w": [{"dmg": 8, "type": "kugel", "range": 16.0, "rate": 0.55, "t": "g", "fx": "bullet"}],
		"desc": "Sehr billig und schnell, kommt in Gruppen. Schwach gegen Panzer und Flächenschaden."},
	"schrottschuetze": {"f": 1, "name": "Schrottschütze", "cat": "inf", "tier": 0, "cost": 240, "hp": 95, "armor": "inf",
		"speed": 7.0, "sight": 30.0, "radius": 0.8, "move": "ground", "icon": "r",
		"w": [{"dmg": 38, "type": "rakete", "range": 24.0, "rate": 2.0, "t": "ga", "fx": "rocket"}],
		"desc": "Schulterrohr aus Schrott. Stark gegen Panzer und Lufteinheiten."},
	"pluenderer": {"f": 1, "name": "Plünderer", "cat": "inf", "tier": 0, "cost": 420, "hp": 95, "armor": "inf",
		"speed": 8.0, "sight": 26.0, "radius": 0.8, "move": "ground", "icon": "+", "engineer": true,
		"desc": "Erobert feindliche und neutrale Gebäude, repariert eigene. Schneller als andere Pioniere."},
	"hexer": {"f": 1, "name": "Glyphenhexer", "cat": "inf", "tier": 1, "cost": 550, "hp": 150, "armor": "inf",
		"speed": 6.5, "sight": 34.0, "radius": 0.9, "move": "ground", "icon": "g", "ability": "bruecke",
		"w": [{"dmg": 40, "type": "saeure", "range": 25.0, "rate": 1.8, "t": "g", "fx": "acid", "splash": 3.0}],
		"desc": "Säurewürfe gegen Gruppen. C: verwandelt Wasser in begehbare Zeichen und baut so Brücken."},
	"fresser": {"f": 1, "name": "Fresser", "cat": "veh", "tier": 0, "cost": 850, "hp": 520, "armor": "leicht",
		"speed": 11.5, "sight": 24.0, "radius": 2.1, "move": "ground", "harvest": 360, "gather": 62.0, "scrap": true,
		"needs": "refinery",
		"desc": "Schneller, billiger Sammler. Verwertet auch die Wracks zerstörter Fahrzeuge."},
	"buggy": {"f": 1, "name": "Buggy", "cat": "veh", "tier": 0, "cost": 550, "hp": 290, "armor": "leicht",
		"speed": 15.0, "sight": 40.0, "radius": 1.9, "move": "ground",
		"w": [{"dmg": 30, "type": "rakete", "range": 25.0, "rate": 1.5, "t": "ga", "fx": "rocket"}],
		"desc": "Sehr schneller Raketenwagen. Jagt Panzer und Lufteinheiten, hält aber wenig aus."},
	"schleuder": {"f": 1, "name": "Säureschleuder", "cat": "veh", "tier": 1, "cost": 950, "hp": 260, "armor": "leicht",
		"speed": 8.5, "sight": 28.0, "radius": 2.2, "move": "ground",
		"w": [{"dmg": 75, "type": "saeure", "range": 50.0, "min": 12.0, "rate": 3.8, "t": "g", "fx": "acid", "splash": 5.0}],
		"desc": "Fahrendes Katapult mit Säurefässern. Stark gegen Panzer und Gebäude aus der Ferne."},
	"kriecher": {"f": 1, "name": "Kriecher", "cat": "veh", "tier": 1, "cost": 900, "hp": 480, "armor": "leicht",
		"speed": 10.0, "sight": 24.0, "radius": 2.2, "move": "ground", "ability": "graben",
		"w": [{"dmg": 95, "type": "biss", "range": 5.5, "rate": 1.1, "t": "g", "fx": "melee"}],
		"desc": "Nahkampf-Bohrer. C: gräbt sich ein, ist dann unsichtbar und taucht unter jedem Hindernis hindurch."},
	"schwarmtraeger": {"f": 1, "name": "Schwarmträger", "cat": "veh", "tier": 2, "cost": 1500, "hp": 850, "armor": "luft",
		"speed": 9.0, "sight": 34.0, "radius": 3.2, "move": "air", "alt": 13.0, "spawns": "streuner",
		"w": [{"dmg": 26, "type": "saeure", "range": 20.0, "rate": 1.0, "t": "g", "fx": "acid", "splash": 3.0}],
		"desc": "Fliegende Brutstätte: setzt im Kampf alle 14 Sekunden zwei Streuner ab."},
	"rasterbestie": {"f": 1, "name": "Rasterbestie", "cat": "veh", "tier": 3, "cost": 3800, "hp": 3600, "armor": "schwer",
		"speed": 7.5, "sight": 38.0, "radius": 3.8, "move": "ground", "crush": true, "super": true, "limit": 1, "grows": true,
		"w": [{"dmg": 150, "type": "biss", "range": 8.0, "rate": 1.1, "t": "g", "fx": "melee", "splash": 4.0},
			{"dmg": 45, "type": "saeure", "range": 30.0, "rate": 1.6, "t": "ga", "fx": "acid"}],
		"desc": "Wächst mit jedem besiegten Gegner und heilt sich dabei. Nur eine erlaubt."},
	"nestling": {"f": 1, "name": "Nestling", "cat": "veh", "tier": 1, "cost": 2300, "hp": 800, "armor": "schwer",
		"speed": 7.5, "sight": 28.0, "radius": 2.8, "move": "ground", "ability": "aufbau", "deploys": "s_hq",
		"desc": "C: verwurzelt sich und wächst zu einem neuen Nest."},

	# ---------------- Nova
	"drohnen": {"f": 2, "name": "Drohnenschwarm", "cat": "inf", "tier": 0, "cost": 200, "hp": 140, "armor": "inf",
		"speed": 11.0, "sight": 34.0, "radius": 1.0, "move": "hover", "icon": "d",
		"w": [{"dmg": 13, "type": "energie", "range": 18.0, "rate": 0.6, "t": "ga", "fx": "beam"}],
		"desc": "Schnelle Schwebedrohnen, fliegen über Wasser. Schwach, aber überall zur Stelle."},
	"phasenlaeufer": {"f": 2, "name": "Phasenläufer", "cat": "inf", "tier": 0, "cost": 480, "hp": 190, "armor": "inf",
		"speed": 7.0, "sight": 34.0, "radius": 0.9, "move": "ground", "icon": "p", "ability": "sprung",
		"w": [{"dmg": 50, "type": "energie", "range": 24.0, "rate": 1.7, "t": "ga", "fx": "beam"}],
		"desc": "Elite-Schütze gegen alles. C: springt bis zu 40 Meter weit, auch über Mauern und Wasser."},
	"programmierer": {"f": 2, "name": "Umschreiber", "cat": "inf", "tier": 0, "cost": 500, "hp": 100, "armor": "inf",
		"speed": 6.5, "sight": 26.0, "radius": 0.8, "move": "ground", "icon": "+", "engineer": true,
		"desc": "Schreibt den Code von Gebäuden um: erobert fremde und neutrale, repariert eigene."},
	"schwebsammler": {"f": 2, "name": "Schwebsammler", "cat": "veh", "tier": 0, "cost": 1300, "hp": 600, "armor": "leicht",
		"speed": 9.5, "sight": 26.0, "radius": 2.3, "move": "hover", "harvest": 420, "gather": 60.0, "beam_unload": 48.0,
		"needs": "refinery",
		"desc": "Schwebt über Wasser und strahlt seine Ladung schon aus der Ferne in den Kristallisator."},
	"gleiter": {"f": 2, "name": "Gleiter", "cat": "veh", "tier": 0, "cost": 750, "hp": 380, "armor": "leicht",
		"speed": 13.0, "sight": 38.0, "radius": 2.0, "move": "hover",
		"w": [{"dmg": 26, "type": "energie", "range": 24.0, "rate": 0.9, "t": "ga", "fx": "beam"}],
		"desc": "Wendiger Allrounder, schwebt über Wasser und trifft auch Lufteinheiten."},
	"lanze": {"f": 2, "name": "Lanzen-Tank", "cat": "veh", "tier": 1, "cost": 1300, "hp": 480, "armor": "schwer",
		"speed": 8.0, "sight": 38.0, "radius": 2.3, "move": "ground", "charge": true,
		"w": [{"dmg": 70, "type": "energie", "range": 40.0, "rate": 2.3, "t": "g", "fx": "beam"}],
		"desc": "Laser mit hoher Reichweite. Jeder weitere Treffer aufs gleiche Ziel macht mehr Schaden."},
	"taktgeber": {"f": 2, "name": "Taktgeber", "cat": "veh", "tier": 1, "cost": 900, "hp": 420, "armor": "leicht",
		"speed": 9.0, "sight": 34.0, "radius": 2.1, "move": "hover", "aura": 22.0,
		"w": [{"dmg": 24, "type": "flak", "range": 34.0, "rate": 0.6, "t": "a", "fx": "beam"}],
		"desc": "Bremst alle Feinde im Umkreis um 45 % und schießt Lufteinheiten ab."},
	"spiegelschiff": {"f": 2, "name": "Spiegel-Schiff", "cat": "veh", "tier": 2, "cost": 1700, "hp": 800, "armor": "luft",
		"speed": 10.0, "sight": 40.0, "radius": 3.0, "move": "air", "alt": 15.0,
		"w": [{"dmg": 42, "type": "energie", "range": 26.0, "rate": 1.4, "t": "ga", "fx": "beam", "multi": 3}],
		"desc": "Luftschiff aus Spiegeln, trifft drei Ziele gleichzeitig."},
	"axiom": {"f": 2, "name": "AXIOM-Fragment", "cat": "veh", "tier": 3, "cost": 4200, "hp": 3000, "armor": "schwer",
		"speed": 6.5, "sight": 42.0, "radius": 3.6, "move": "hover", "super": true, "limit": 1, "copies": true,
		"w": [{"dmg": 75, "type": "energie", "range": 34.0, "rate": 1.0, "t": "ga", "fx": "beam", "multi": 2}],
		"desc": "Bruchstück der KI. Zeichnet alle 8 Sekunden ein Abbild eines nahen Feindes, das 25 Sekunden für dich kämpft."},
	"kerntraeger": {"f": 2, "name": "Kernträger", "cat": "veh", "tier": 1, "cost": 3000, "hp": 900, "armor": "schwer",
		"speed": 7.0, "sight": 30.0, "radius": 3.0, "move": "hover", "ability": "aufbau", "deploys": "n_hq",
		"desc": "C: verankert sich als neuer Kern. Ein Kern kann sich jederzeit wieder lösen und umziehen."},
}

# ------------------------------------------------------------ Gebaeude
## role: hq power refinery barracks factory radar lab super | def | wall | growth | mine | neutral
## size in Zellen (1 Zelle = 3 Einheiten). power: positiv = Erzeugung, negativ = Verbrauch.

const BUILDINGS := {
	"e_hq": {"f": 0, "name": "Kommandozentrale", "role": "hq", "cost": 3000, "hp": 3200, "size": Vector2i(6, 5), "power": 20, "sight": 40.0,
		"desc": "Herz der Basis. Ohne sie kannst du nichts Neues bauen."},
	"e_power": {"f": 0, "name": "Reaktor", "role": "power", "cost": 500, "hp": 800, "size": Vector2i(4, 3), "power": 120, "sight": 22.0,
		"desc": "Liefert 120 Energie."},
	"e_ref": {"f": 0, "name": "Raffinerie", "role": "refinery", "cost": 1800, "hp": 1500, "size": Vector2i(4, 3), "power": -40, "sight": 26.0,
		"req": ["power"], "desc": "Verarbeitet Glyphit zu Guthaben. Ein Schürfer ist dabei."},
	"e_bar": {"f": 0, "name": "Kaserne", "role": "barracks", "cost": 500, "hp": 900, "size": Vector2i(3, 3), "power": -15, "sight": 26.0,
		"req": ["power"], "desc": "Bildet Infanterie aus."},
	"e_fac": {"f": 0, "name": "Panzerwerk", "role": "factory", "cost": 1800, "hp": 1700, "size": Vector2i(4, 4), "power": -35, "sight": 26.0,
		"req": ["refinery", "barracks"], "desc": "Baut Fahrzeuge und Luftschiffe."},
	"e_rad": {"f": 0, "name": "Funkturm", "role": "radar", "cost": 1000, "hp": 900, "size": Vector2i(3, 3), "power": -40, "sight": 60.0,
		"req": ["refinery"], "desc": "Schaltet Minikarte und Stufe 2 frei, sieht sehr weit."},
	"e_lab": {"f": 0, "name": "Rüstkammer", "role": "lab", "cost": 2000, "hp": 1200, "size": Vector2i(4, 3), "power": -80, "sight": 26.0,
		"req": ["factory", "radar"], "desc": "Schaltet Stufe 3 und Forschung frei."},
	"e_sup": {"f": 0, "name": "Koloss-Hangar", "role": "super", "cost": 4500, "hp": 2200, "size": Vector2i(5, 5), "power": -150, "sight": 30.0,
		"req": ["lab"], "limit": 1, "desc": "Erlaubt den Koloss und lädt das Trommelfeuer auf."},
	"e_mg": {"f": 0, "name": "MG-Nest", "role": "def", "cost": 450, "hp": 700, "size": Vector2i(1, 1), "power": 0, "sight": 32.0,
		"req": ["barracks"], "w": [{"dmg": 13, "type": "kugel", "range": 28.0, "rate": 0.22, "t": "g", "fx": "bullet"}],
		"desc": "Hält Infanterie auf. Braucht keine Energie."},
	"e_tow": {"f": 0, "name": "Bollwerk-Turm", "role": "def", "cost": 1000, "hp": 1300, "size": Vector2i(2, 2), "power": -30, "sight": 36.0,
		"req": ["factory"], "w": [{"dmg": 78, "type": "kanone", "range": 36.0, "rate": 1.6, "t": "g", "fx": "shell"}],
		"desc": "Doppelkanone gegen Fahrzeuge."},
	"e_aa": {"f": 0, "name": "Flak-Stellung", "role": "def", "cost": 750, "hp": 800, "size": Vector2i(2, 2), "power": -20, "sight": 40.0,
		"req": ["barracks"], "w": [{"dmg": 24, "type": "flak", "range": 44.0, "rate": 0.35, "t": "a", "fx": "bullet"}],
		"desc": "Flugabwehr. Trifft nur Lufteinheiten."},
	"e_wall": {"f": 0, "name": "Wall", "role": "wall", "cost": 80, "hp": 900, "size": Vector2i(1, 1), "power": 0, "sight": 6.0,
		"req": ["barracks"], "desc": "Betonwall. Hält Bodentruppen auf."},

	"s_hq": {"f": 1, "name": "Nest", "role": "hq", "cost": 2600, "hp": 2800, "size": Vector2i(6, 5), "power": 0, "sight": 40.0, "growth": 42.0,
		"desc": "Herz der Basis. Breitet Wucherboden aus, auf dem du bauen kannst."},
	"s_gro": {"f": 1, "name": "Wucherung", "role": "growth", "cost": 250, "hp": 600, "size": Vector2i(2, 2), "power": 0, "sight": 24.0, "growth": 28.0,
		"req": ["hq"], "desc": "Vergrößert den Wucherboden. Eigene Einheiten heilen darauf."},
	"s_ref": {"f": 1, "name": "Schrottgrube", "role": "refinery", "cost": 1500, "hp": 1200, "size": Vector2i(4, 3), "power": 0, "sight": 26.0,
		"req": ["hq"], "desc": "Verwertet Glyphit und Wracks. Ein Fresser ist dabei."},
	"s_bar": {"f": 1, "name": "Brutgrube", "role": "barracks", "cost": 400, "hp": 750, "size": Vector2i(3, 3), "power": 0, "sight": 26.0,
		"req": ["hq"], "desc": "Brütet Infanterie aus."},
	"s_fac": {"f": 1, "name": "Bastelhof", "role": "factory", "cost": 1500, "hp": 1300, "size": Vector2i(4, 4), "power": 0, "sight": 26.0,
		"req": ["refinery", "barracks"], "desc": "Schweißt Fahrzeuge aus Schrott zusammen."},
	"s_rad": {"f": 1, "name": "Lauscher", "role": "radar", "cost": 850, "hp": 700, "size": Vector2i(3, 3), "power": 0, "sight": 60.0,
		"req": ["refinery"], "desc": "Horcht ins Raster: Minikarte und Stufe 2."},
	"s_lab": {"f": 1, "name": "Mutationsbecken", "role": "lab", "cost": 1800, "hp": 1000, "size": Vector2i(4, 3), "power": 0, "sight": 26.0,
		"req": ["factory", "radar"], "desc": "Schaltet Stufe 3 und Forschung frei."},
	"s_sup": {"f": 1, "name": "Bestiengrube", "role": "super", "cost": 4000, "hp": 1900, "size": Vector2i(5, 5), "power": 0, "sight": 30.0,
		"req": ["lab"], "limit": 1, "desc": "Erlaubt die Rasterbestie und lädt den Wildwuchs auf."},
	"s_spike": {"f": 1, "name": "Stachelturm", "role": "def", "cost": 550, "hp": 750, "size": Vector2i(1, 1), "power": 0, "sight": 32.0,
		"req": ["barracks"], "w": [{"dmg": 26, "type": "kugel", "range": 28.0, "rate": 0.5, "t": "g", "fx": "bullet"}],
		"desc": "Schießt Knochenstacheln auf Infanterie und leichte Fahrzeuge."},
	"s_tow": {"f": 1, "name": "Säureschlund", "role": "def", "cost": 850, "hp": 950, "size": Vector2i(2, 2), "power": 0, "sight": 34.0,
		"req": ["factory"], "w": [{"dmg": 62, "type": "saeure", "range": 32.0, "rate": 1.8, "t": "g", "fx": "acid", "splash": 3.0}],
		"desc": "Speit Säure auf Fahrzeuge."},
	"s_aa": {"f": 1, "name": "Himmelsdorn", "role": "def", "cost": 650, "hp": 650, "size": Vector2i(2, 2), "power": 0, "sight": 40.0,
		"req": ["barracks"], "w": [{"dmg": 40, "type": "flak", "range": 42.0, "rate": 0.7, "t": "a", "fx": "rocket"}],
		"desc": "Flugabwehr. Schleudert Dornen in den Himmel."},
	"s_mine": {"f": 1, "name": "Stachelfeld", "role": "mine", "cost": 150, "hp": 80, "size": Vector2i(1, 1), "power": 0, "sight": 6.0,
		"req": ["barracks"], "desc": "Für Feinde unsichtbar. Explodiert, wenn sie darüber fahren."},

	"n_hq": {"f": 2, "name": "Kern", "role": "hq", "cost": 3200, "hp": 2800, "size": Vector2i(6, 5), "power": 20, "sight": 44.0, "packs": "kerntraeger",
		"desc": "Schwebendes Herz der Basis. Taste C: löst sich und zieht als Kernträger um."},
	"n_power": {"f": 2, "name": "Fusionsprisma", "role": "power", "cost": 600, "hp": 650, "size": Vector2i(3, 3), "power": 130, "sight": 22.0, "shield": 26.0,
		"desc": "Liefert 130 Energie und lädt die Schilde naher Einheiten auf."},
	"n_ref": {"f": 2, "name": "Kristallisator", "role": "refinery", "cost": 2000, "hp": 1200, "size": Vector2i(4, 3), "power": -45, "sight": 26.0,
		"req": ["power"], "desc": "Löst Glyphit in Guthaben auf. Ein Schwebsammler ist dabei."},
	"n_bar": {"f": 2, "name": "Drohnenwiege", "role": "barracks", "cost": 550, "hp": 750, "size": Vector2i(3, 3), "power": -20, "sight": 26.0,
		"req": ["power"], "desc": "Erzeugt Drohnen und Phasenläufer."},
	"n_fac": {"f": 2, "name": "Gleiterwerk", "role": "factory", "cost": 2000, "hp": 1400, "size": Vector2i(4, 4), "power": -40, "sight": 26.0,
		"req": ["refinery", "barracks"], "desc": "Baut Schwebefahrzeuge und Luftschiffe."},
	"n_rad": {"f": 2, "name": "Observatorium", "role": "radar", "cost": 1000, "hp": 750, "size": Vector2i(3, 3), "power": -45, "sight": 68.0,
		"req": ["refinery"], "desc": "Schaltet Minikarte und Stufe 2 frei."},
	"n_lab": {"f": 2, "name": "Labor", "role": "lab", "cost": 2200, "hp": 1000, "size": Vector2i(4, 3), "power": -90, "sight": 26.0,
		"req": ["factory", "radar"], "desc": "Schaltet Stufe 3 und Forschung frei."},
	"n_sup": {"f": 2, "name": "AXIOM-Kammer", "role": "super", "cost": 4800, "hp": 1900, "size": Vector2i(5, 5), "power": -160, "sight": 30.0,
		"req": ["lab"], "limit": 1, "desc": "Erlaubt das AXIOM-Fragment und lädt den Rasterspeer auf."},
	"n_need": {"f": 2, "name": "Nadelturm", "role": "def", "cost": 550, "hp": 600, "size": Vector2i(1, 1), "power": -10, "sight": 34.0,
		"req": ["barracks"], "w": [{"dmg": 24, "type": "energie", "range": 30.0, "rate": 0.55, "t": "g", "fx": "beam"}],
		"desc": "Schneller Laser gegen Infanterie und leichte Fahrzeuge."},
	"n_tow": {"f": 2, "name": "Puls-Turm", "role": "def", "cost": 1300, "hp": 950, "size": Vector2i(2, 2), "power": -45, "sight": 36.0,
		"req": ["factory"], "w": [{"dmg": 85, "type": "energie", "range": 34.0, "rate": 1.9, "t": "g", "fx": "arc", "chain": 3}],
		"desc": "Sein Strahl springt auf bis zu drei weitere Gegner über."},
	"n_aa": {"f": 2, "name": "Lichtfänger", "role": "def", "cost": 800, "hp": 650, "size": Vector2i(2, 2), "power": -25, "sight": 42.0,
		"req": ["barracks"], "w": [{"dmg": 42, "type": "flak", "range": 46.0, "rate": 0.65, "t": "a", "fx": "beam"}],
		"desc": "Flugabwehr-Laser."},
	"n_wall": {"f": 2, "name": "Hartlichtwand", "role": "wall", "cost": 100, "hp": 700, "size": Vector2i(1, 1), "power": 0, "sight": 6.0,
		"req": ["barracks"], "desc": "Leuchtende Wand aus festem Licht."},

	# ---------------- Neutral
	"x_well": {"f": -1, "name": "Glyphenquelle", "role": "neutral", "cost": 1000, "hp": 1200, "size": Vector2i(3, 3), "power": 0, "sight": 24.0,
		"income": 6.0, "capture": true, "desc": "Mit einem Pionier erobern: bringt dauerhaft 6 Guthaben pro Sekunde."},
	"x_shop": {"f": -1, "name": "Alte Werkstatt", "role": "neutral", "cost": 1000, "hp": 1200, "size": Vector2i(4, 3), "power": 0, "sight": 28.0,
		"capture": true, "heals": 30.0, "desc": "Mit einem Pionier erobern: repariert alle eigenen Fahrzeuge in der Nähe."},
	"x_ruin": {"f": -1, "name": "Hochhaus-Ruine", "role": "neutral", "cost": 600, "hp": 1300, "size": Vector2i(3, 3), "power": 0, "sight": 10.0,
		"garrison": 6, "desc": "Bis zu 6 Infanteristen können hier Stellung beziehen und aus der Deckung schießen."},
	"x_rubble": {"f": -1, "name": "Rasterblock", "role": "neutral", "cost": 200, "hp": 700, "size": Vector2i(2, 2), "power": 0, "sight": 0.0,
		"desc": "Versperrt den Weg. Zerstöre ihn, um eine Abkürzung zu öffnen."},
}

## Bau-Reiter der Seitenleiste
const TAB_ROLES := {
	"build": ["power", "growth", "refinery", "barracks", "factory", "radar", "lab", "super"],
	"def": ["def", "wall", "mine"],
}

# ------------------------------------------------------------ Forschung

const UPGRADES := {
	"u0_a": {"f": 0, "name": "Wolframgeschosse", "cost": 1500, "icon": "W", "desc": "Alle Waffen: +15 % Schaden", "fx": {"dmg": 0.15}},
	"u0_b": {"f": 0, "name": "Verbundpanzerung", "cost": 1800, "icon": "P", "desc": "Alle Einheiten nehmen 15 % weniger Schaden", "fx": {"armor": 0.15}},
	"u0_c": {"f": 0, "name": "Akkordarbeit", "cost": 1600, "icon": "A", "desc": "Produktion 25 % schneller", "fx": {"build": 0.25}},
	"u1_a": {"f": 1, "name": "Ätzende Drüsen", "cost": 1300, "icon": "D", "desc": "Alle Waffen: +15 % Schaden", "fx": {"dmg": 0.15}},
	"u1_b": {"f": 1, "name": "Wuchernde Haut", "cost": 1500, "icon": "H", "desc": "Alle Einheiten heilen ständig langsam", "fx": {"regen": 0.006}},
	"u1_c": {"f": 1, "name": "Adrenalin-Glyphen", "cost": 1400, "icon": "G", "desc": "Alle Einheiten 20 % schneller", "fx": {"speed": 0.2}},
	"u2_a": {"f": 2, "name": "Überladene Linsen", "cost": 1700, "icon": "L", "desc": "Alle Waffen: +12 % Reichweite", "fx": {"range": 0.12}},
	"u2_b": {"f": 2, "name": "Persönliche Schilde", "cost": 2000, "icon": "S", "desc": "Alle Einheiten erhalten einen Schild (25 % der Lebenspunkte)", "fx": {"shield": 0.25}},
	"u2_c": {"f": 2, "name": "Kristalloptimierung", "cost": 1600, "icon": "K", "desc": "Sammler liefern 20 % mehr", "fx": {"income": 0.2}},
}

# ------------------------------------------------------------ Superkraefte

const POWERS := {
	"trommelfeuer": {"name": "Trommelfeuer", "charge": 270.0, "radius": 20.0,
		"desc": "Schwere Artillerie außerhalb der Karte beschießt 6 Sekunden lang ein Gebiet."},
	"wildwuchs": {"name": "Wildwuchs", "charge": 240.0, "radius": 18.0,
		"desc": "Ranken brechen aus dem Boden, zerfressen Gebäude und bringen 8 Streuner hervor."},
	"rasterspeer": {"name": "Rasterspeer", "charge": 285.0, "radius": 12.0,
		"desc": "Ein Lichtstrahl aus dem Orbit brennt sich durch alles, was er trifft."},
}

# ------------------------------------------------------------ Hilfen

static func unit_keys(faction: int, cat := "") -> Array:
	var out := []
	for k in UNITS:
		if UNITS[k].f == faction and (cat == "" or UNITS[k].cat == cat):
			out.append(k)
	return out

static func building_for(faction: int, role: String) -> String:
	for k in BUILDINGS:
		if BUILDINGS[k].f == faction and BUILDINGS[k].role == role:
			return k
	return ""

static func buildings_in_tab(faction: int, tab: String) -> Array:
	var out := []
	for role in TAB_ROLES[tab]:
		for k in BUILDINGS:
			if BUILDINGS[k].f == faction and BUILDINGS[k].role == role:
				out.append(k)
	return out

static func upgrade_keys(faction: int) -> Array:
	return UPGRADES.keys().filter(func(k): return UPGRADES[k].f == faction)

static func harvester(faction: int) -> String:
	return ["schuerfer", "fresser", "schwebsammler"][faction]

static func mcv(faction: int) -> String:
	return ["kommandowagen", "nestling", "kerntraeger"][faction]

static func get_def(key: String) -> Dictionary:
	if UNITS.has(key): return UNITS[key]
	if BUILDINGS.has(key): return BUILDINGS[key]
	return UPGRADES.get(key, {})

static func tab_of(key: String) -> String:
	if UNITS.has(key):
		return UNITS[key].cat
	if UPGRADES.has(key):
		return "tech"
	return "def" if BUILDINGS[key].role in TAB_ROLES["def"] else "build"

## Kurztext "stark gegen / schwach gegen" aus den Waffenwerten.
static func strengths(def: Dictionary) -> String:
	if not def.has("w"):
		return ""
	var best := {}
	for w in def.w:
		for a in DAMAGE[w.type]:
			if (a == "luft") != ("a" in w.t) and not (w.t == "ga"):
				continue
			best[a] = maxf(best.get(a, 0.0), DAMAGE[w.type][a])
	var good := []
	for a in best:
		if best[a] >= 0.9:
			good.append(ARMOR_NAMES[a])
	return "" if good.is_empty() else "Stark gegen: " + ", ".join(good)
