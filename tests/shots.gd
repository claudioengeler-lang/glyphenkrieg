extends RefCounted
## Bilder aus dem laufenden Spiel. Laeuft zuerst im Zeitraffer bis zur gewuenschten Minute.
## --shot=pfad.png --at=Sekunden [--look=x,z] [--zoom=n] [--tab=build] [--select=typ] [--raw]

static func frame(t: Node) -> void:
	var g: Game = t.game
	var a: Dictionary = t.args
	var at := float(a.get("at", "5"))
	if g.time < at and not a.has("_ok"):
		RenderingServer.render_loop_enabled = false      # Zeitraffer ohne Bild, viel schneller
		return
	RenderingServer.render_loop_enabled = true
	a["_ok"] = "1"
	t._frames += 1
	if t._frames == 1:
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
