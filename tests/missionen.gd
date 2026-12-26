extends Node
## Prueft Sieg und Niederlage der Missionen, ohne sie ganz zu spielen.
##   godot --headless --fixed-fps 30 -- --test=missionen

var args := {}
var main: Node
var game: Game
var bad := 0
var good := 0

func check(ok: bool, what: String) -> void:
	if ok: good += 1
	else:
		bad += 1
		print("TEST FEHLER: ", what)

func wait(sec: float) -> void:
	var end := game.time + sec
	while game.time < end and not game.over: await get_tree().physics_frame

func begin(id: String) -> void:
	main.start(Mission.config(id, 1))
	game = main.game
	game.finished.disconnect(main._on_finished)      # den Spielstand nicht anfassen
	await wait(1)

func won() -> bool:
	return game.over and game.mission.goals.all(func(g): return g.done or g.get("optional", false))

func _ready() -> void:
	main = get_parent()
	await main.ready
	Engine.time_scale = 4.0

	# Film vor der Mission: Leertaste ueberspringt, danach laeuft das Spiel
	main.start_mission("m01", 1)
	for i in 400:
		await get_tree().process_frame
		if main.game: break
		if i % 20 == 10:
			for down in [true, false]:
				var e := InputEventKey.new()
				e.keycode = KEY_SPACE
				e.physical_keycode = KEY_SPACE
				e.pressed = down
				Input.parse_input_event(e)
	check(main.game != null, "Nach dem Film startet die Mission nicht")

	await begin("m01")
	check(game.human.options("build").has("e_ref") and not game.human.options("build").has("e_rad"), "M01: falsche Technikstufe")
	for b in game.human.buildings.duplicate(): b.hurt(99999.0, null, -1)
	await wait(4)
	check(game.over and not won(), "M01: Verlust der Basis beendet die Mission nicht")

	await begin("m02")
	Engine.time_scale = 4.0
	for u in game.human.units.duplicate(): u.hurt(99999.0, null, -1)
	await wait(420)
	check(game.over and not won(), "M02: verlorener Damm beendet die Mission nicht (Zeit %d)" % game.time)

	await begin("m02")
	Engine.time_scale = 4.0
	game.mission.timer = 2.0
	await wait(5)
	check(won(), "M02: Ablauf der Zeit bringt keinen Sieg")

	await begin("m03")
	game.time = 70.0
	for b in game.players[1].buildings.filter(func(b): return b.def.role == "hq"):
		b.hurt(99999.0, null, 0)
	await wait(3)
	check(won(), "M03: zerstörtes Nest bringt keinen Sieg")

	for destroy in [false, true]:
		await begin("m04")
		var lab: Building = game.mission.lab
		check(lab != null, "M04: Labor fehlt")
		if lab == null: continue
		if destroy: lab.hurt(99999.0, null, 0)
		else:
			var u := game.spawn_unit("sappeur", 0, lab.dock())
			u.command({"t": "enter", "e": lab})
		await wait(15)
		check(won() != destroy and game.over, "M04: falsches Ende (zerstört: %s)" % destroy)
	print("TEST Missionen: %d richtig, %d falsch" % [good, bad])
	get_tree().quit(1 if bad else 0)
