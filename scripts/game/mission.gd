class_name Mission
extends RefCounted
## Grundlage aller Kampagnen-Missionen und die vier Missionen von Akt 1 (Eisenbund).
## Eine Mission stellt Truppen auf, prueft ihre Ziele und meldet Sieg oder Niederlage.

const LIST := [
	{"id": "m01", "name": "Erste Glyphen", "map": "krater", "film": "m01_start",
		"brief": "Drei Tage nach dem Rasterfall. Baue eine Basis auf und beschaffe Glyphit. Splitter-Banden haben es auf deine Schürfer abgesehen."},
	{"id": "m02", "name": "Die Brücke von Lauterfurt", "map": "lauterfurt", "film": "m02_start",
		"brief": "Über Lauterfurt fliehen Tausende. Halte den mittleren Übergang 15 Minuten lang, egal, was kommt."},
	{"id": "m03", "name": "Rauschen", "map": "krater", "film": "m03_start",
		"brief": "Aus dem Krater dringt ein Rauschen auf allen Kanälen. Finde das Splitter-Nest und brenne es aus."},
	{"id": "m04", "name": "Der Befehl", "map": "scherbensee", "film": "m04_start", "outro": "akt1_ende",
		"brief": "Marschall Brandt will das Nova-Labor unversehrt. Bringe einen Sappeur hinein. Zerstörst du das Labor, ist die Mission verloren."},
]

var game: Game
var neutrals := true
var goals: Array = []              # {text, done, optional}
var timer := -1.0                  # Countdown fuer die Anzeige
var _said := {}

static func info(id: String) -> Dictionary:
	for m in LIST:
		if m.id == id: return m
	return {}

static func create(id: String) -> Mission:
	match id:
		"m01": return M01.new()
		"m02": return M02.new()
		"m03": return M03.new()
		"m04": return M04.new()
	return Mission.new()

## Spieler-Aufstellung fuer Game.config
static func config(id: String, level: int) -> Dictionary:
	var c := {"map": info(id).map, "mission": id, "credits": 6000, "supers": false,
		"players": [{"faction": Defs.Faction.EISENBUND, "human": true, "team": 0, "start": 0},
			{"faction": Defs.Faction.SPLITTER, "level": level, "team": 1, "start": 1, "name": "Splitter"}]}
	match id:
		"m02":
			c.credits = 8000
			c.players[1].start = 3
		"m03": c.credits = 7000
		"m04":
			c.credits = 9000
			c.players[1].faction = Defs.Faction.NOVA
			c.players[1].name = "Kollektiv Nova"
	return c

func setup() -> void: pass
func tick(_d: float) -> void: pass
func on_capture(_b: Building) -> void: pass
func on_destroyed(_b: Building) -> void: pass
## true, wenn dieser Spieler ohne Gebaeude nicht als besiegt gilt
func keep_alive(_p: PlayerState) -> bool: return false

func enemy() -> PlayerState:
	return game.players[1]

func goal(i: int) -> void:
	if not goals[i].done:
		goals[i].done = true
		game.announce(game.human, "Ziel erreicht: " + goals[i].text, "gut")
	for g in goals:
		if not g.done and not g.get("optional", false): return
	game.end(true)

func say(id: String, who: String, text: String) -> void:
	if _said.has(id): return
	_said[id] = true
	game.hud.radio(who, text)

func raid(keys: Array, from: Vector2, to: Vector3) -> void:
	# Leicht laesst jeden dritten Angreifer weg, Schwer verdoppelt jeden dritten
	var level: int = game.config.players[1].get("level", 1)
	var list := []
	for i in keys.size():
		if level == 0 and i % 3 == 2: continue
		list.append(keys[i])
		if level == 2 and i % 3 == 0: list.append(keys[i])
	for k in list:
		var u := game.spawn_unit(k, 1, Vector3(from.x + randf_range(-9, 9), 0, from.y + randf_range(-9, 9)))
		u.scripted = true
		u.command({"t": "amove", "p": to})

# ------------------------------------------------------------ Mission 1

class M01 extends Mission:
	var _raids := 0

	func setup() -> void:
		goals = [{"text": "Raffinerie bauen", "done": false}, {"text": "8.000 Glyphit fördern", "done": false},
			{"text": "Zwei Überfälle abwehren", "done": false}]
		game.human.tech_limit = 0
		game.human.banned = ["kommandowagen"]
		enemy().ai.frozen = true
		say("a", "Mira Halvorsen", "Hier Halvorsen. Zuerst Strom, dann die Raffinerie. Der Schürfer findet das Glyphit allein.")

	func tick(_d: float) -> void:
		var h := game.human
		if h.count_role("refinery") > 0 and not goals[0].done: goal(0)
		if h.stats.mined >= 8000.0 and not goals[1].done: goal(1)
		if h.count_role("refinery") > 0:
			say("b", "Marschall Brandt", "Gut. Eine Kaserne und ein MG-Nest, Halvorsen. Die Splitter lassen Sie nicht in Ruhe sammeln.")
		if game.time > 240.0 and _raids == 0:
			_raids = 1
			say("c", "Funkspruch", "Bewegung aus Osten! Streuner auf dem Weg zu den Kristallfeldern!")
			raid(["streuner", "streuner", "streuner", "streuner", "streuner", "buggy"], Vector2(-40, 60), h.base_pos())
		if game.time > 420.0 and _raids == 1:
			_raids = 2
			say("d", "Funkspruch", "Die zweite Welle ist größer. Sie haben Raketenwagen dabei!")
			raid(["streuner", "streuner", "streuner", "schrottschuetze", "schrottschuetze", "buggy", "buggy", "buggy"], Vector2(-40, 40), h.base_pos())
		if _raids == 2 and game.time > 430.0 and not goals[2].done:
			var near := 0
			for u in enemy().units:
				if u.position.distance_to(h.base_pos()) < 150.0: near += 1
			if near == 0: goal(2)

# ------------------------------------------------------------ Mission 2

class M02 extends Mission:
	const HOLD := 900.0
	var _wave := 0
	var _lost_t := 0.0

	func setup() -> void:
		goals = [{"text": "Übergang in der Mitte 15 Minuten halten", "done": false},
			{"text": "Glyphenquelle erobern", "done": false, "optional": true}]
		game.human.tech_limit = 1
		enemy().ai.passive = true
		timer = HOLD
		for i in 3: game.spawn_unit("amboss", 0, Vector3(-6 + i * 6, 0, 44))
		for i in 4: game.spawn_unit("panzerknacker", 0, Vector3(-6 + i * 4, 0, 52))
		say("a", "Mira Halvorsen", "Der Damm ist der einzige Weg für die Flüchtlinge. Türme an das Südufer, schnell!")

	func tick(d: float) -> void:
		timer = maxf(timer - d, 0.0)
		if game.time > 120.0 + _wave * 60.0 and timer > 20.0:
			_wave += 1
			var list := ["streuner", "streuner", "streuner", "buggy"]
			for i in _wave / 3: list.append("buggy" if i % 2 else "schrottschuetze")
			if _wave > 4: list.append_array(["schleuder", "streuner", "streuner"])
			if _wave > 7: list.append_array(["kriecher", "schleuder"])
			if _wave > 10: list.append_array(["schwarmtraeger", "kriecher"])
			raid(list, Vector2(0, -88), Vector3(0, 0, 40))
			if _wave == 5: say("b", "Juno (abgehört)", "Warum schießen die auf uns? Wir wollen doch nur auf die andere Seite …")
			if _wave == 11: say("c", "Funkspruch", "Fliegende Brutträger! Flak nach vorn!")
		# Verloren, wenn Feinde den Uebergang laenger als 45 Sekunden allein besetzen
		var own := 0
		var foe := 0
		for u in game.units_near(Vector3(0, 0, 30), 34.0):
			if u.is_combat():
				if u.owner_id == 0: own += 1
				else: foe += 1
		for b in game.human.buildings:
			if b.def.has("w") and b.position.distance_to(Vector3(0, 0, 30)) < 45.0: own += 1
		_lost_t = _lost_t + d if foe > 0 and own == 0 else maxf(_lost_t - d, 0.0)
		if _lost_t > 10.0: say("lost", "Marschall Brandt", "Sie verlieren den Damm, Halvorsen! Zurückerobern, sofort!")
		if _lost_t > 60.0: game.end(false)
		if timer <= 0.0 and not goals[0].done: goal(0)

	func on_capture(b: Building) -> void:
		if b.key == "x_well" and b.owner_id == 0: goal(1)

# ------------------------------------------------------------ Mission 3

class M03 extends Mission:
	func setup() -> void:
		goals = [{"text": "Splitter-Nest zerstören", "done": false},
			{"text": "Alle Brutgruben zerstören", "done": false, "optional": true}]
		game.human.tech_limit = 2
		say("a", "Mira Halvorsen", "Dieses Rauschen … das sind Stimmen. Marschall, da unten leben Menschen.")

	func tick(_d: float) -> void:
		if game.time > 30.0: say("b", "Marschall Brandt", "Das waren Menschen, Halvorsen. Mörser vor, und lassen Sie nichts stehen.")
		if game.time > 60.0 and enemy().count_role("hq") == 0 and not goals[0].done: goal(0)

	func on_destroyed(b: Building) -> void:
		if b.def.role == "hq" and b.owner_id == 1:
			if enemy().count_role("barracks") == 0: goals[1].done = true
			goal(0)

	func keep_alive(p: PlayerState) -> bool: return p.id == 1

# ------------------------------------------------------------ Mission 4

class M04 extends Mission:
	var lab: Building

	func setup() -> void:
		goals = [{"text": "Nova-Labor mit einem Sappeur erobern", "done": false}]
		game.human.tech_limit = 2
		var hq := enemy().base_pos()
		var ai := enemy().ai
		for r in 6:
			var c := game.world.cell_of(hq.x - 4 - r * 3, hq.z + 24)
			if game.can_place("n_lab", c, enemy(), true):
				lab = game.place_building("n_lab", 1, c, true)
				break
		for k in ["n_power", "n_power", "n_tow", "n_need", "n_need"]:
			var s := ai.find_spot(k)
			if s.x >= 0: game.place_building(k, 1, s, true)
		game.human.last_attack.time = -99.0
		say("a", "Marschall Brandt", "Das Labor von Dr. Arak. Unversehrt, verstanden? Was darin liegt, geht nur mich etwas an.")

	func tick(_d: float) -> void:
		if game.time > 25.0: say("b", "Mira Halvorsen", "Ein Sappeur im Schutz der Panzer sollte reichen. Vorsicht mit den Mörsern.")

	func on_capture(b: Building) -> void:
		if b == lab and b.owner_id == 0:
			say("c", "Mira Halvorsen", "Diese Akten … Brandt und Arak. Sie haben den Rasterfall gemeinsam ausgelöst.")
			goal(0)

	func on_destroyed(b: Building) -> void:
		if b == lab: game.end(false)

	func keep_alive(p: PlayerState) -> bool: return p.id == 1
