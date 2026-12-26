extends Node
## Spielt mit simulierter Maus und Tastatur ein Gefecht an und prueft jede Bedienfunktion.
##   godot --headless --fixed-fps 30 -- --test=bedienung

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
	while game.time < end: await get_tree().physics_frame

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func mouse(p: Vector2, button := MOUSE_BUTTON_LEFT, down := true, shift := false) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.button_index = button
	e.pressed = down
	e.shift_pressed = shift
	get_viewport().push_input(e, true)

func move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	get_viewport().push_input(e, true)

func click(p: Vector2, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	move(p)
	mouse(p, button, true, shift)
	mouse(p, button, false, shift)
	await frames(2)

func drag(a: Vector2, b: Vector2) -> void:
	move(a)
	mouse(a)
	move(b)
	mouse(b, MOUSE_BUTTON_LEFT, false)
	await frames(2)

func key(k: Key, ctrl := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		e.ctrl_pressed = ctrl
		get_viewport().push_input(e, true)
	await frames(2)

func at(p: Vector3) -> Vector2:
	return game.rig.camera.unproject_position(Vector3(p.x, game.world.hover_height(p.x, p.z), p.z))

func look(p: Vector3) -> void:
	game.controls.jump_to(p)
	game.rig.position.y = maxf(game.world.height_at(p.x, p.z), 0.0)
	await frames(3)

func button(text: String, root: Node) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(text): return b
	return null

func press(text: String, root: Node) -> void:
	var b := button(text, root)
	check(b != null, "Knopf fehlt: " + text)
	if b: await click(b.get_global_rect().get_center())

func tile(k: String) -> BuildButton:
	for c in game.hud._grid.get_children():
		if c is BuildButton and c.key == k: return c
	return null

func build(tab: String, k: String) -> Building:
	await press(Hud.TAB_NAMES[tab], game.hud)
	await frames(3)
	var t := tile(k)
	check(t != null, "Bauknopf fehlt: " + k)
	if t == null: return null
	await click(t.get_global_rect().get_center())
	check(game.human.queued(k) > 0, "nicht in Auftrag: " + k)
	var guard := game.time + 240.0
	while game.human.ready.get(tab, "") != k and game.time < guard: await get_tree().physics_frame
	await click(t.get_global_rect().get_center())
	check(game.controls.mode == Controls.Mode.PLACE, "kein Platzieren: " + k)
	var hq := game.human.base_pos()
	await look(hq)
	var n := game.human.buildings.size()
	for r in range(5, 14):
		for i in 16:
			var g := hq + Vector3(cos(i * TAU / 16), 0, sin(i * TAU / 16)) * r * 3.0
			var s := at(g)
			if s.x < 20 or s.x > 1280 or s.y < 20 or s.y > 780: continue
			var h = game.controls.ground_at(s)
			if h != null and game.can_place(k, game.controls._cell_for(k, h), game.human):
				await click(s)
				check(game.human.buildings.size() == n + 1, "nicht gesetzt: " + k)
				await wait(2.5)          # Bauanimation abwarten, erst dann zaehlt es als Voraussetzung
				return game.human.buildings[-1]
	check(false, "kein Platz gefunden: " + k)
	await key(KEY_ESCAPE)
	return null

func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	main = get_parent()
	await main.ready
	main.show_menu()
	await frames(3)
	for page in ["Kampagne", "Einheiten-Lexikon", "Steuerung", "Gefecht"]:
		await press(page, main.menu)
		await frames(3)
		if page == "Einheiten-Lexikon":
			for f in Defs.FACTIONS: await press(Defs.FACTIONS[f].name, main.menu)
		if page != "Gefecht": await press("Zurück", main.menu)
	await press("Gefecht starten", main.menu)
	await frames(4)
	game = main.game
	check(game != null, "Gefecht startet nicht")
	if game == null: return _end()
	for p in game.players: if p.ai: p.ai.frozen = true
	await _skirmish()
	await _abilities()
	check(_through, "Fähigkeiten nicht vollständig geprüft")
	await _powers()
	await _finish()
	_end()

func _skirmish() -> void:
	var c := game.controls
	var me := game.human
	me.credits = 60000
	Engine.time_scale = 4.0
	await press("INF", game.hud)
	check(tile("e_power") == null, "Leerer Reiter zeigt alte Knöpfe")
	for b in [["build", "e_power"], ["build", "e_ref"], ["build", "e_bar"], ["build", "e_power"], ["build", "e_fac"], ["build", "e_rad"], ["def", "e_mg"]]:
		await build(b[0], b[1])
	await wait(2)
	check(me.count_role("factory") == 1, "Werk steht nicht")
	# Produktion mit Umschalt = 5 Stueck, Rechtsklick nimmt einen zurueck
	await press("INF", game.hud)
	await frames(3)
	var t := tile("grenadier").get_global_rect().get_center()
	await click(t, MOUSE_BUTTON_LEFT, true)
	check(me.queued("grenadier") == 5, "Umschalt-Klick stellt nicht 5 ein")
	await click(t, MOUSE_BUTTON_RIGHT)
	check(me.queued("grenadier") == 4, "Rechtsklick nimmt nicht zurück")
	# Sammelpunkt
	var bar := me.nearest_building("barracks", Vector3.ZERO)
	await look(bar.position)
	await click(at(bar.position))
	check(c.my_building() == bar, "Kaserne nicht ausgewählt")
	await click(at(bar.position + Vector3(0, 0, 14)), MOUSE_BUTTON_RIGHT)
	check(bar.rally != Vector3.INF, "Sammelpunkt nicht gesetzt")
	await wait(60)
	check(me.count_units("grenadier") >= 8, "Grenadiere fehlen")
	check(me.stats.mined > 0, "Schürfer fördert nicht")
	# Rahmen ziehen, bewegen, Gruppen
	var pos := bar.rally
	await look(pos)
	await drag(Vector2(60, 60), Vector2(1200, 800))
	check(c.my_units().size() >= 3, "Rahmen wählt nichts aus")
	await key(KEY_1, true)
	var n := c.my_units().size()
	var goal := pos + Vector3(-10, 0, 8)
	await click(at(goal), MOUSE_BUTTON_RIGHT)
	check(c.my_units().all(func(u): return u.order.t == "move"), "Bewegungsbefehl fehlt")
	await key(KEY_X)
	check(c.my_units().all(func(u): return u.order.t == "idle"), "Halt fehlt")
	await key(KEY_H)
	check(c.my_units().all(func(u): return u.order.t == "hold"), "Stellung halten fehlt")
	await key(KEY_F)
	check(c.mode == Controls.Mode.ATTACK, "Angriffsmodus fehlt")
	await click(at(goal))
	check(c.my_units().all(func(u): return u.order.t == "amove") and c.mode == Controls.Mode.NORMAL, "Angriffsmarsch fehlt")
	c.select([])
	await key(KEY_1)
	check(c.my_units().size() == n, "Gruppe 1 kommt nicht zurück")
	await key(KEY_G)
	check(not c.my_units().is_empty(), "Armee-Taste")
	await key(KEY_T)
	# Gegner angreifen
	var foe := game.spawn_unit("streuner", 1, pos + Vector3(6, 0, 6))
	foe.hp = 4000.0
	foe.max_hp = 4000.0
	foe.command({"t": "hold"})
	await wait(1)
	await look(foe.position)
	c.select(me.units.filter(func(u): return u.key == "grenadier"))
	await click(at(foe.position), MOUSE_BUTTON_RIGHT)
	check(c.my_units().any(func(u): return u.order.t == "attack"), "Angriffsbefehl fehlt")
	await wait(3)
	check(foe.hp < 4000.0, "Gegner nimmt keinen Schaden")
	foe.hurt(99999.0, null, -1)
	# Wall ziehen
	await press("WEHR", game.hud)
	await frames(3)
	await click(tile("e_wall").get_global_rect().get_center())
	check(c.mode == Controls.Mode.WALL, "Wallmodus fehlt")
	await look(me.base_pos())
	var before := me.buildings.size()
	for i in 12:
		var a := me.base_pos() + Vector3(-15, 0, 12 + i * 2)
		if game.can_place("e_wall", game.world.cell_of(a.x, a.z), me):
			await drag(at(a), at(a + Vector3(15, 0, 0)))
			break
	check(me.buildings.size() > before, "Wall nicht gebaut")
	await key(KEY_ESCAPE)
	# Reparieren und Verkaufen
	var pw := me.nearest_building("power", Vector3.ZERO)
	pw.hp *= 0.5
	await look(pw.position)
	await key(KEY_R)
	await click(at(pw.position))
	check(pw.repairing, "Reparatur startet nicht")
	await wait(3)
	check(pw.hp > pw.max_hp * 0.55, "Reparatur wirkt nicht")
	await key(KEY_V)
	var mg: Building = me.buildings.filter(func(b): return b.key == "e_mg")[0]
	await look(mg.position)
	before = me.buildings.size()
	await click(at(mg.position))
	check(me.buildings.size() == before - 1, "Verkauf wirkt nicht")
	await key(KEY_ESCAPE)
	# Pause und Tempo
	await key(KEY_ESCAPE)
	check(get_tree().paused and game.hud._pause.visible, "Pause fehlt")
	await key(KEY_ESCAPE)
	check(not get_tree().paused, "Pause endet nicht")
	await key(KEY_MINUS)
	check(Engine.time_scale < 1.0, "Tempo ändert sich nicht")
	Engine.time_scale = 4.0
	# Minikarte
	var old := game.rig.position
	await click(game.hud.minimap.get_global_rect().get_center())
	check(old.distance_to(game.rig.position) > 5.0, "Minikarte springt nicht")
	await key(KEY_BACKSPACE)
	# Erobern und Besetzen
	for b in game.buildings.duplicate():
		if b.key == "x_well" or b.key == "x_ruin":
			var u := game.spawn_unit("sappeur" if b.key == "x_well" else "grenadier", 0, b.dock() + Vector3(0, 0, 5))
			await look(b.position)
			await wait(1)
			c.select([u])
			await click(at(b.position), MOUSE_BUTTON_RIGHT)
			check(u.order.t == "enter", "Betreten-Befehl fehlt: " + b.key)
			await wait(8)
			check(b.owner_id == 0, "nicht übernommen: " + b.key)
			if b.key == "x_ruin" and b.owner_id == 0:
				c.select([b])
				await key(KEY_C)
				await wait(1)
				check(b.inside.is_empty() and b.owner_id == -1, "Besatzung verlässt Ruine nicht")

var _through := false

func _abilities() -> void:
	var c := game.controls
	var base := game.human.base_pos()
	for r in range(8, 40):          # freier Platz fuer eine zweite Basis
		var cell := game.world.cell_of(base.x, base.z) + Vector2i(randi_range(-r, r), randi_range(-r, r))
		if game.can_place("s_hq", cell, null, true) and game.fog_visible(game.world.cell_center(cell)):
			base = game.world.cell_center(cell + Vector2i(3, 2))
			break
	await look(base)
	for k in Defs.UNITS:
		var d: Dictionary = Defs.UNITS[k]
		if not d.has("ability"): continue
		var free := game.world.cell_center(game.world.nearest_free(game.world.cell_of(base.x, base.z), "ground"))
		var u := game.spawn_unit(k, 0, free)
		await wait(0.5)
		await look(u.position)
		c.select([u])
		var n := game.buildings.size()
		await key(KEY_C)
		if is_instance_valid(u) and c.mode == Controls.Mode.ABILITY:
			await click(at(u.position + Vector3(9, 0, 4)))
			check(c.mode == Controls.Mode.NORMAL, "Zielwahl endet nicht: " + k)
			if c.mode != Controls.Mode.NORMAL: await key(KEY_ESCAPE)
		await wait(4)
		match d.ability:
			"aufbau":
				check(not is_instance_valid(u) and game.buildings.size() == n + 1, "Aufbau: " + k)
				if d.deploys == "n_hq":
					var kern: Building = game.human.buildings[-1]
					await wait(2)
					c.select([kern])
					await key(KEY_C)
					await wait(1)
					check(game.human.count_units("kerntraeger") == 1, "Kern löst sich nicht")
			"stellung": check(u.stance, "Stellung")
			"graben": check(u.burrowed, "Eingraben")
			"mine": check(game.buildings.size() == n + 1, "Mine")
			"bruecke": pass
			_: check(is_instance_valid(u) and u.ability_cd > 0.0, "Fähigkeit: " + k)
		if is_instance_valid(u) and not u.dead: u.hurt(99999.0, null, -1)
	# Alle Einheiten und Gebaeude einmal in Aktion
	for k in Defs.UNITS:
		var a := game.spawn_unit(k, 0, Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)))
		var p := a.position
		game.spawn_unit(k, 1, p + Vector3(8, 0, 0)).command({"t": "amove", "p": p})
	game.controls.select(game.human.units.duplicate())
	await wait(25)
	_through = true

func _powers() -> void:
	var me := game.human
	for f in Defs.FACTIONS:
		me.faction = f
		for k in ["power", "super"]:
			if f == 1 and k == "power": continue
			for r in range(8, 40):
				var cell := game.world.cell_of(me.base_pos().x, me.base_pos().z) + Vector2i(randi_range(-r, r), randi_range(-r, r))
				if game.can_place(Defs.building_for(f, k), cell, null, true):
					game.place_building(Defs.building_for(f, k), 0, cell, true)
					break
		for i in 3: me.power_make += 500
		await wait(1)
		for b in me.buildings.duplicate(): if b.def.power < 0 and b.def.role != "super": b.hurt(99999.0, null, -1)
		await wait(1)
		me.charge = me.power_def().charge
		await frames(15)
		check(me.power_ready(), "Superkraft nicht bereit: %d (Energie %d/%d)" % [f, me.power_use, me.power_make])
		var foe := game.players[1].base_pos()
		for b in game.players[1].buildings:
			b.max_hp = 90000.0
			b.hp = 90000.0
		var hp := 0.0
		for b in game.players[1].buildings: hp += b.hp
		await look(foe)
		await press(me.power_def().name, game.hud)
		check(game.controls.mode == Controls.Mode.POWER, "Zielmodus der Superkraft fehlt")
		await click(at(foe))
		await wait(10)
		var now := 0.0
		for b in game.players[1].buildings: now += b.hp
		check(now < hp or game.over, "Superkraft wirkt nicht: %d" % f)
	me.faction = 0

func _finish() -> void:
	for b in game.players[1].buildings.duplicate(): b.hurt(99999.0, null, -1)
	for u in game.players[1].units.duplicate(): u.hurt(99999.0, null, -1)
	await wait(3)
	check(game.over and game.hud._result.visible, "Sieg wird nicht erkannt")
	await press("Weiter", game.hud._result)
	await frames(4)
	check(main.menu != null and main.game == null, "Rückkehr ins Menü")

func _end() -> void:
	print("TEST Bedienung: %d richtig, %d falsch" % [good, bad])
	get_tree().quit(1 if bad else 0)
