extends Node
## Automatischer Test: laesst Computergegner gegeneinander spielen und prueft den Verlauf.
##
##   godot --headless --fixed-fps 30 -- --test=ki --a=0 --b=1 --map=krater --minutes=20
##   godot -- --shot=/tmp/bild.png --scene=basis          (Bild aus dem laufenden Spiel)

var args := {}
var game: Game
var _next := 60.0
var _frames := 0

func _ready() -> void:
	var a := int(args.get("a", "0"))
	var b := int(args.get("b", "1"))
	var level := int(args.get("level", "1"))
	var c := {"map": args.get("map", "lauterfurt"), "credits": int(args.get("credits", "6000")), "supers": true, "seed": int(args.get("seed", "1")),
		"players": [{"faction": a, "level": level, "team": 0, "start": 0}, {"faction": b, "level": level, "team": 1, "start": 1}]}
	if args.has("level2"): c.players[1].level = int(args.level2)
	for k in ["c", "d"]:          # weitere Parteien, jeder gegen jeden
		if args.has(k): c.players.append({"faction": int(args[k]), "level": level, "team": c.players.size(), "start": c.players.size()})
	if args.has("mission"): c = Mission.config(args.mission, level)
	if args.has("shot"): c.players[0].human = true
	if args.has("reveal"): c.reveal = true
	game = Game.new()
	game.config = c
	add_child(game)
	if args.has("shot") or args.has("bot"):
		# Der Mensch wird fuer das Bild von der KI gespielt
		var p := game.players[0]
		p.ai = AiPlayer.new()
		p.ai.setup(game, p)
		if args.get("mission", "") == "m02":
			p.ai.hold_at = Vector3(0, 0, 45)
			p.ai.passive = true

func _process(_d: float) -> void:
	if args.has("shot"):
		load("res://tests/shots.gd").call("frame", self)
		return
	if game == null:
		get_tree().quit(1)
		return
	if game.time < _next and not _done(): return
	_next += 60.0
	_report()
	if _done() or game.time > float(args.get("minutes", "20")) * 60.0:
		print("ENDE nach %d:%02d  Sieger: %s" % [int(game.time) / 60, int(game.time) % 60, _winner()])
		get_tree().quit()

func _done() -> bool:
	if game.over or game.mission: return game.over
	return game.players.filter(func(p): return not p.defeated).size() <= 1

func _winner() -> String:
	if game.mission: return "offen" if not game.over else ("verloren" if game.human.defeated or not game.mission.goals.all(func(g): return g.done or g.get("optional", false)) else "gewonnen")
	if not _done(): return "keiner"
	for p in game.players:
		if not p.defeated: return p.name
	return "keiner"

func _report() -> void:
	var s := "%2d min %4.1f ms" % [int(game.time / 60.0), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0]
	for p in game.players:
		var kinds := {}
		for u in p.units: kinds[u.key] = kinds.get(u.key, 0) + 1
		s += " | %s: G%d foerd%d Geb%d E%d/%d Abschuss%d Wellen%d %s" % [p.name.left(9), int(p.credits), int(p.stats.mined), p.buildings.size(), p.power_use, p.power_make,
			p.stats.killed + p.stats.razed, p.ai.waves if p.ai else 0, str(kinds)]
	if game.mission: s += " Ziele " + str(game.mission.goals.map(func(g): return g.done))
	print(s)
