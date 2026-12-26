extends RefCounted
## Bilder aus dem laufenden Spiel. Laeuft zuerst im Zeitraffer bis zur gewuenschten Minute.
## --shot=pfad.png --at=Sekunden [--look=x,z] [--zoom=n] [--tab=build] [--select=typ] [--raw]

## Stellt zwei Armeen gegenueber auf: --schlacht=x,z
static func _battle(g: Game, where: String) -> void:
	var l := where.split(",")
	var mid := Vector3(float(l[0]), 0, float(l[1]))
	for p in g.players:
		p.ai.frozen = true
		var list: Array = [["amboss", "amboss", "amboss", "amboss", "koloss", "greif", "moerser", "moerser", "glocke", "grenadier", "grenadier", "grenadier", "panzerknacker", "panzerknacker"],
			["rasterbestie", "kriecher", "kriecher", "buggy", "buggy", "buggy", "schleuder", "schleuder", "schwarmtraeger", "hexer", "streuner", "streuner", "streuner", "streuner", "streuner"],
			["axiom", "lanze", "lanze", "lanze", "gleiter", "gleiter", "gleiter", "taktgeber", "spiegelschiff", "drohnen", "drohnen", "phasenlaeufer", "phasenlaeufer"]][p.faction]
		var side := 1.0 if p.id == 0 else -1.0
		for i in list.size():
			var u := g.spawn_unit(list[i], p.id, mid + Vector3((i % 5 - 2) * 8.5, 0, side * (17 + (i / 5) * 8)))
			u.max_hp *= 3.0
			u.hp = u.max_hp
			u.command({"t": "amove", "p": mid + Vector3((i % 5 - 2) * 7.0, 0, 0)})

static func frame(t: Node) -> void:
	var g: Game = t.game
	var a: Dictionary = t.args
	var at := float(a.get("at", "5"))
	if a.has("schlacht") and not a.has("_sch"):
		a["_sch"] = "1"
		_battle(g, a.schlacht)
	if g.time < at and not a.has("_ok"):
		RenderingServer.render_loop_enabled = false      # Zeitraffer ohne Bild, viel schneller
		return
	RenderingServer.render_loop_enabled = true
	a["_ok"] = "1"
	t._frames += 1
	if t._frames == 1:
		g.hud.icons.textures.clear()          # im Zeitraffer entstandene Bilder sind leer
		g.hud.set_tab(a.get("tab", "build"))
		if a.has("look"):
			var l: PackedStringArray = a.look.split(",")
			if l[0] == "kampf":
				g.controls.jump_to(g.players[0].last_attack.pos)
			elif l[0] == "basis":
				g.controls.jump_to(g.players[int(l[1])].base_pos() + Vector3(0, 0, 10))
			else: g.controls.jump_to(Vector3(float(l[0]), 0, float(l[1])))
		g.rig._target_zoom = float(a.get("zoom", "55"))
		g.rig.zoom = g.rig._target_zoom
		if a.has("raw"): g.ascii_mat.set_shader_parameter("enabled", 0.0)
		if a.has("select"): g.controls.select(g.human.units.filter(func(u): return u.key == a.select or a.select == "alle"))
		if a.has("place"): g.controls.set_mode(Controls.Mode.PLACE, a.place)
	if t._frames == int(a.get("frames", "70")):
		t.get_viewport().get_texture().get_image().save_png(a.shot)
		print("TEST Bild gespeichert bei ", int(g.time), " s")
		t.get_tree().quit()

## Bild einer Menueseite: --menue=main|campaign|skirmish|lexikon|help --shot=pfad.png
static func menu(m: Node, a: Dictionary) -> void:
	for i in 90: await m.get_tree().process_frame
	m.get_viewport().get_texture().get_image().save_png(a.shot)
	print("TEST Menuebild gespeichert")
	m.get_tree().quit()
