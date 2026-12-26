class_name Controls
extends Control
## Maus und Tastatur im Gefecht sowie alles, was ueber die 3D-Welt gezeichnet wird:
## Auswahl, Lebensbalken, Raenge, fallende Schriftzeichen, Bauplatz-Vorschau.

enum Mode { NORMAL, PLACE, WALL, ATTACK, ABILITY, POWER, REPAIR, SELL }

var game: Game
var mode := Mode.NORMAL
var place_key := ""
var selection: Array[Entity] = []
var groups := {}
var event_pos := Vector3.INF
var _drag := false
var _from := Vector2.ZERO
var _mouse := Vector2.ZERO
var _wall_from := Vector2i(-1, -1)
var _last_click := 0
var _last_group := [-1, 0]
var _ghost: Node3D
var _font: Font
var _marks: Array = []             # Befehlsmarken am Boden {p, t, c}

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_NONE
	process_mode = PROCESS_MODE_ALWAYS          # Esc muss die Pause auch wieder beenden
	texture_filter = TEXTURE_FILTER_LINEAR
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Courier New", "monospace"])
	f.font_weight = 700
	_font = f
	if game.human == null:          # Zuschauer-Modus fuer Tests
		visible = false
		set_process(false)
		set_process_unhandled_key_input(false)

func me() -> PlayerState:
	return game.human

# ------------------------------------------------------------ Auswahl

func forget(e: Entity) -> void:
	selection.erase(e)
	if e is Unit:
		for g in groups: groups[g].erase(e)

func select(list: Array, add := false) -> void:
	if not add:
		for e in selection:
			if is_instance_valid(e): e.selected = false
		selection.clear()
	for e in list:
		if not selection.has(e):
			selection.append(e)
			e.selected = true
	game.hud.selection_changed()
	if not list.is_empty(): game.fx.sound("auswahl", Vector3.INF, 0.25)

func my_units() -> Array[Unit]:
	var out: Array[Unit] = []
	for e in selection:
		if is_instance_valid(e) and e is Unit and not e.dead and e.owner_id == me().id: out.append(e)
	return out

func my_building() -> Building:
	if selection.size() == 1 and is_instance_valid(selection[0]) and selection[0] is Building and selection[0].owner_id == me().id:
		return selection[0]
	return null

func entity_at(p: Vector2) -> Entity:
	var cam := game.rig.camera
	var best: Entity = null
	var bd := INF
	for u in game.units:
		if not u.visible or u.inside or cam.is_position_behind(u.position): continue
		var s := cam.unproject_position(u.position + Vector3(0, 1.2, 0))
		var edge := cam.unproject_position(u.position + Vector3(0, 1.2, 0) + cam.global_basis.x * (u.radius + 0.7))
		var r := maxf(s.distance_to(edge), 12.0)
		var d := s.distance_to(p)
		if d < r and d < bd:
			bd = d
			best = u
	if best: return best
	var g = ground_at(p)
	if g != null:
		var c := game.world.cell_of(g.x, g.z)
		for b in game.buildings:
			if b.visible and Rect2i(b.origin, b.size).has_point(c): return b
	# Hohe Gebaeude auch ueber ihre Mitte treffen
	for b in game.buildings:
		if not b.visible or cam.is_position_behind(b.position): continue
		var s := cam.unproject_position(b.position + Vector3(0, 3, 0))
		var e := cam.unproject_position(b.position + Vector3(0, 3, 0) + cam.global_basis.x * b.radius * 0.8)
		if s.distance_to(p) < s.distance_to(e): return b
	return null

func ground_at(screen: Vector2):
	var cam := game.rig.camera
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	if dir.y > -0.05: return null
	var t := maxf((from.y - 16.0) / -dir.y, 0.0)
	while t < 420.0:
		t += 1.0
		var p := from + dir * t
		if p.y <= game.world.hover_height(p.x, p.z):
			var lo := t - 1.0
			var hi := t
			for i in 8:
				var mid := (lo + hi) * 0.5
				var q := from + dir * mid
				if q.y <= game.world.hover_height(q.x, q.z): hi = mid
				else: lo = mid
			return from + dir * hi
	return null

# ------------------------------------------------------------ Maus

func set_mode(m: Mode, key := "") -> void:
	mode = m
	place_key = key
	_wall_from = Vector2i(-1, -1)
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	if m == Mode.PLACE:
		_ghost = ModelFactory.build(key, me().color)
		_ghost.rotation.y = PI
		_ghost.visible = false
		game.add_child(_ghost)
	game.hud.mode_changed()

func _gui_input(ev: InputEvent) -> void:
	if game.over or game.halted: return
	if ev is InputEventMouseMotion:
		_mouse = ev.position
		if _drag: queue_redraw()
		if game.rig._dragging_rotate: game.rig._unhandled_input(ev)
	elif ev is InputEventMouseButton:
		_mouse = ev.position
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed: _left_down(ev)
			else: _left_up(ev)
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			_right(ev)
		else:
			game.rig._unhandled_input(ev)

func _left_down(ev: InputEventMouseButton) -> void:
	var g = ground_at(ev.position)
	match mode:
		Mode.PLACE:
			if g != null: _try_place(g)
		Mode.WALL:
			if g != null: _wall_from = game.world.cell_of(g.x, g.z)
		Mode.ATTACK:
			var e := entity_at(ev.position)
			if e and e.owner_id != me().id: _order_attack(e, ev.shift_pressed)
			elif g != null: order_move(g, "amove", ev.shift_pressed)
			set_mode(Mode.NORMAL)
		Mode.ABILITY:
			if g != null:
				for u in my_units():
					if u.ability_ready() and u.ability_needs_point(): u.use_ability(g)
				_mark(g, Color(0.6, 0.9, 1))
			if not ev.shift_pressed: set_mode(Mode.NORMAL)
		Mode.POWER:
			if g != null:
				game.use_power(me(), g)
				set_mode(Mode.NORMAL)
		Mode.REPAIR, Mode.SELL:
			var e := entity_at(ev.position)
			if e is Building and e.owner_id == me().id:
				if mode == Mode.SELL: game.sell(e)
				else:
					e.repairing = not e.repairing
					game.fx.sound("befehl", Vector3.INF, 0.4)
			else:
				game.fx.sound("nein", Vector3.INF, 0.3)
		_:
			_drag = true
			_from = ev.position

func _left_up(ev: InputEventMouseButton) -> void:
	if mode == Mode.WALL and _wall_from.x >= 0:
		_build_wall(ev.position)
		return
	if not _drag: return
	_drag = false
	var rect := Rect2(_from, ev.position - _from).abs()
	if rect.size.length() < 8.0:
		var e := entity_at(ev.position)
		var now := Time.get_ticks_msec()
		if e and e is Unit and e.owner_id == me().id and now - _last_click < 320:
			select_type(e.key)
		elif e:
			if ev.shift_pressed and e.owner_id == me().id and e is Unit: select([e], true)
			else: select([e])
		elif not ev.shift_pressed: select([])
		_last_click = now
		return
	var cam := game.rig.camera
	var hits := []
	for u in me().units:
		if not u.inside and not cam.is_position_behind(u.position) and rect.has_point(cam.unproject_position(u.position + Vector3.UP)):
			hits.append(u)
	# Kampftruppen haben Vorrang vor Sammlern im selben Rahmen
	var fighters := hits.filter(func(u): return not u.def.has("harvest"))
	select(fighters if not fighters.is_empty() else hits, ev.shift_pressed)

func select_type(key: String) -> void:
	var cam := game.rig.camera
	var r := get_viewport_rect()
	select(me().units.filter(func(u): return u.key == key and not u.inside and not cam.is_position_behind(u.position) and r.has_point(cam.unproject_position(u.position))))

func _right(ev: InputEventMouseButton) -> void:
	if mode != Mode.NORMAL:
		set_mode(Mode.NORMAL)
		return
	smart_order(ground_at(ev.position), entity_at(ev.position), ev.shift_pressed, ev.ctrl_pressed)

func smart_order(g, e: Entity, add: bool, force := false) -> void:
	var b := my_building()
	if b and b.def.role in ["barracks", "factory"] and g != null:
		b.rally = g
		_mark(g, Color(1, 1, 1))
		return
	var list := my_units()
	if list.is_empty(): return
	if e and e.owner_id != me().id:
		if game.hostile(e) or force or e.key == "x_rubble":
			_order_attack(e, add)
			return
		if e is Building:
			var done := false
			for u in list:
				if (u.def.get("engineer", false) and e.can_be_captured()) or (e.def.has("garrison") and e.can_enter(u)):
					u.command({"t": "enter", "e": e}, add)
					done = true
			if done:
				_mark(e.position, Color(0.5, 1, 0.6))
				return
	if e is Building and e.owner_id == me().id:
		var used := false
		for u in list:
			if u.def.get("engineer", false) and e.hp < e.max_hp and e.def.role != "neutral":
				u.command({"t": "enter", "e": e}, add)
				used = true
			elif e.def.has("garrison") and e.can_enter(u):
				u.command({"t": "enter", "e": e}, add)
				used = true
			elif u.def.has("harvest") and e.def.role == "refinery":
				u.command({"t": "harvest"})
				u._unloading = u.cargo > 0.0
				used = true
		if used: return
	if g == null: return
	var ci := game.world.nearest_crystal(g, true, null, 5.0)
	if ci >= 0:
		var diggers := list.filter(func(u): return u.def.has("harvest"))
		if not diggers.is_empty():
			for u in diggers: u.command({"t": "harvest", "c": ci}, add)
			_mark(g, Color(0.9, 0.4, 1))
			if diggers.size() == list.size(): return
	order_move(g, "move", add)

func _order_attack(e: Entity, add: bool) -> void:
	for u in my_units():
		if u.def.get("engineer", false) and e is Building and e.can_be_captured(): u.command({"t": "enter", "e": e}, add)
		elif u.can_hit(e): u.command({"t": "attack", "e": e}, add)
		else: u.command({"t": "move", "p": e.position}, add)
	_mark(e.position, Color(1, 0.3, 0.2))
	game.fx.sound("befehl", Vector3.INF, 0.35)

## Bewegt die Auswahl in lockerer Formation; Schnelle und Starke stehen vorn.
func order_move(p: Vector3, t: String, add: bool) -> void:
	var list := my_units()
	if list.is_empty(): return
	var r := 0.0
	var mid := Vector3.ZERO
	for u in list:
		r = maxf(r, u.radius)
		mid += u.position / list.size()
	var gap := r * 2.0 + 0.8
	var cols := ceili(sqrt(list.size() * 1.6))
	var dir := p - mid
	dir.y = 0
	dir = dir.normalized() if dir.length() > 2.0 else Vector3(0, 0, -1)
	var side := Vector3(-dir.z, 0, dir.x)
	list.sort_custom(func(a, b): return a.max_hp > b.max_hp)
	for i in list.size():
		var row := i / cols
		var in_row := mini(cols, list.size() - row * cols)
		var o := side * ((i % cols) - (in_row - 1) * 0.5) * gap - dir * row * gap
		list[i].command({"t": t, "p": p + (o if list.size() > 1 else Vector3.ZERO)}, add)
	_mark(p, Color(1, 0.4, 0.25) if t == "amove" else Color(0.5, 1, 0.6))
	game.fx.sound("befehl", Vector3.INF, 0.35)

func _mark(p: Vector3, c: Color) -> void:
	_marks.append({"p": p, "t": 0.6, "c": c})

# ------------------------------------------------------------ Bauen

func _cell_for(key: String, g: Vector3) -> Vector2i:
	var s: Vector2i = Defs.BUILDINGS[key].size
	return game.world.cell_of(g.x - (s.x - 1) * 1.5, g.z - (s.y - 1) * 1.5)

func _try_place(g: Vector3) -> void:
	var c := _cell_for(place_key, g)
	if not game.can_place(place_key, c, me()):
		game.fx.sound("nein", Vector3.INF, 0.5)
		game.hud.message("Hier kann nicht gebaut werden" + (" (Wucherboden nötig)" if me().faction == Defs.Faction.SPLITTER else ""), "nein")
		return
	me().ready[Defs.tab_of(place_key)] = ""
	game.place_building(place_key, me().id, c, false)
	set_mode(Mode.NORMAL)

func _wall_cells(to: Vector2i) -> Array:
	var out := []
	var d := to - _wall_from
	var along_x := absi(d.x) >= absi(d.y)
	var n := mini(absi(d.x) if along_x else absi(d.y), 24)
	for i in n + 1:
		out.append(_wall_from + (Vector2i(signi(d.x) * i, 0) if along_x else Vector2i(0, signi(d.y) * i)))
	return out

func _build_wall(p: Vector2) -> void:
	var g = ground_at(p)
	if g != null:
		var cost: float = Defs.BUILDINGS[place_key].cost
		for c in _wall_cells(game.world.cell_of(g.x, g.z)):
			if me().credits >= cost and game.can_place(place_key, c, me()):
				me().credits -= cost
				game.place_building(place_key, me().id, c, false)
	_wall_from = Vector2i(-1, -1)

# ------------------------------------------------------------ Tastatur

func use_ability() -> void:
	var b := my_building()
	if b:
		if b.def.has("packs"): game.pack(b)
		elif not b.inside.is_empty(): b.evacuate()
		return
	var point := false
	for u in my_units():
		if not u.def.has("ability"): continue
		if u.ability_needs_point(): point = true
		else: u.use_ability()
	if point: set_mode(Mode.ABILITY)

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo: return
	var k: int = ev.keycode
	if k == KEY_ESCAPE or k == KEY_P:
		if mode != Mode.NORMAL and k == KEY_ESCAPE: set_mode(Mode.NORMAL)
		else: game.hud.toggle_pause()
		return
	if k == KEY_F1:
		var on: float = game.ascii_mat.get_shader_parameter("enabled") if game.ascii_mat.get_shader_parameter("enabled") != null else 1.0
		game.ascii_mat.set_shader_parameter("enabled", 0.0 if on > 0.5 else 1.0)
	if game.over or game.halted: return
	if k >= KEY_0 and k <= KEY_9:
		_group_key(k - KEY_0, ev.ctrl_pressed)
		return
	match k:
		KEY_F:
			if not my_units().is_empty(): set_mode(Mode.ATTACK)
		KEY_X:
			for u in my_units(): u.command({"t": "idle"})
		KEY_H:
			for u in my_units(): u.command({"t": "hold"})
		KEY_C: use_ability()
		KEY_R: set_mode(Mode.REPAIR)
		KEY_V: set_mode(Mode.SELL)
		KEY_T:
			if not my_units().is_empty(): select_type(my_units()[0].key)
		KEY_G:
			select(me().units.filter(func(u): return u.is_combat() and u.inside == null))
		KEY_SPACE:
			if event_pos != Vector3.INF: jump_to(event_pos)
		KEY_BACKSPACE: jump_to(me().base_pos())
		KEY_PLUS, KEY_KP_ADD, KEY_EQUAL: game.hud.change_speed(1)
		KEY_MINUS, KEY_KP_SUBTRACT: game.hud.change_speed(-1)

func _group_key(n: int, assign: bool) -> void:
	if assign:
		groups[n] = my_units()
		for u in groups[n]: u.group = n
		game.hud.message("Gruppe %d: %d Einheiten" % [n, groups[n].size()], "info")
		return
	if not groups.has(n) or groups[n].is_empty(): return
	var now := Time.get_ticks_msec()
	if _last_group[0] == n and now - _last_group[1] < 400: jump_to(groups[n][0].position)
	else: select(groups[n])
	_last_group = [n, now]

func jump_to(p: Vector3) -> void:
	game.rig.position.x = p.x
	game.rig.position.z = p.z

# ------------------------------------------------------------ Zeichnen

func _process(delta: float) -> void:
	for i in range(_marks.size() - 1, -1, -1):
		_marks[i].t -= delta
		if _marks[i].t <= 0.0: _marks.remove_at(i)
	if _ghost:
		var g = ground_at(_mouse)
		_ghost.visible = g != null
		if g != null:
			var c := _cell_for(place_key, g)
			var s: Vector2i = Defs.BUILDINGS[place_key].size
			var x := -World.HALF + (c.x + s.x * 0.5) * World.CELL
			var z := -World.HALF + (c.y + s.y * 0.5) * World.CELL
			_ghost.position = Vector3(x, game.world.height_at(x, z), z)
			_ghost.reset_physics_interpolation()
	queue_redraw()

func _screen(p: Vector3) -> Vector2:
	return game.rig.camera.unproject_position(p)

func _draw() -> void:
	if game.rig == null: return
	var cam := game.rig.camera
	var view := get_viewport_rect().grow(40)
	for b in game.buildings:
		if b.visible and not cam.is_position_behind(b.position): _draw_building(b, view)
	for u in game.units:
		if u.visible and not u.inside and not cam.is_position_behind(u.position): _draw_unit(u, view)
	for g in game.fx.glyphs:
		if cam.is_position_behind(g.p): continue
		var s := _screen(g.p)
		if view.has_point(s):
			var c: Color = g.c
			c.a = clampf(g.t * 2.0, 0.0, 1.0)
			draw_string(_font, s, g.ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c)
	for t in game.fx.texts:
		if cam.is_position_behind(t.p): continue
		var c: Color = t.c
		c.a = clampf(t.t, 0.0, 1.0)
		draw_string(_font, _screen(t.p) - Vector2(t.s.length() * 4.5, 0), t.s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c)
	for m in _marks:
		if cam.is_position_behind(m.p): continue
		var s := _screen(m.p)
		var r: float = 8.0 + m.t * 34.0
		for a in 4:
			var d := Vector2.from_angle(a * PI * 0.5 + PI * 0.25)
			draw_line(s + d * r, s + d * (r + 9.0), m.c, 3.0)
	match mode:
		Mode.PLACE, Mode.WALL: _draw_place()
		Mode.POWER: _draw_ring(me().power_def().radius, Color(1, 0.3, 0.2))
		Mode.ABILITY: _draw_ring(3.5, Color(0.5, 0.9, 1))
		Mode.ATTACK: _cursor_text("ANGRIFF", Color(1, 0.4, 0.25))
		Mode.REPAIR: _cursor_text("REPARIEREN", Color(0.5, 1, 0.6))
		Mode.SELL: _cursor_text("VERKAUFEN", Color(1, 0.85, 0.3))
	if _drag:
		var r := Rect2(_from, _mouse - _from).abs()
		if r.size.length() > 8.0:
			draw_rect(r, Color(1, 1, 1, 0.07))
			draw_rect(r, Color(1, 1, 1, 0.8), false, 1.5)

func _cursor_text(s: String, c: Color) -> void:
	draw_string(_font, _mouse + Vector2(16, 24), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c)
	draw_arc(_mouse, 13.0, 0, TAU, 24, c, 2.0)

func _draw_ring(r: float, c: Color) -> void:
	var g = ground_at(_mouse)
	if g == null: return
	var pts := PackedVector2Array()
	for i in 41:
		var a := i * TAU / 40.0
		var p := Vector3(g.x + cos(a) * r, 0, g.z + sin(a) * r)
		p.y = game.world.hover_height(p.x, p.z) + 0.3
		pts.append(_screen(p))
	draw_polyline(pts, c, 2.5)

func _draw_cell(c: Vector2i, ok: bool) -> void:
	var x := -World.HALF + c.x * World.CELL
	var z := -World.HALF + c.y * World.CELL
	var pts := PackedVector2Array()
	for o in [Vector2(0.1, 0.1), Vector2(2.9, 0.1), Vector2(2.9, 2.9), Vector2(0.1, 2.9)]:
		pts.append(_screen(Vector3(x + o.x, game.world.hover_height(x + o.x, z + o.y) + 0.2, z + o.y)))
	draw_primitive(pts, [Color(0.3, 1, 0.4, 0.32) if ok else Color(1, 0.2, 0.15, 0.42)], [])

func _draw_place() -> void:
	var g = ground_at(_mouse)
	if g == null: return
	if mode == Mode.WALL:
		var here := game.world.cell_of(g.x, g.z)
		for c in (_wall_cells(here) if _wall_from.x >= 0 else [here]):
			_draw_cell(c, game.can_place(place_key, c, me()))
		return
	var c := _cell_for(place_key, g)
	var ok := game.can_place(place_key, c, me())
	var s: Vector2i = Defs.BUILDINGS[place_key].size
	for z in s.y:
		for x in s.x: _draw_cell(c + Vector2i(x, z), ok)
	var d: Dictionary = Defs.BUILDINGS[place_key]
	if d.has("w"): _draw_ring(d.w[0].range, Color(1, 1, 1, 0.5))

func _bar(p: Vector2, w: float, e: Entity) -> void:
	var f := clampf(e.hp / e.max_hp, 0.0, 1.0)
	var c := Color(0.3, 1, 0.35) if f > 0.6 else (Color(1, 0.85, 0.25) if f > 0.3 else Color(1, 0.25, 0.2))
	draw_rect(Rect2(p.x - w * 0.5 - 1, p.y - 1, w + 2, 6), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(p.x - w * 0.5, p.y, w * f, 4), c)
	if e.max_shield > 0.0 and e.shield > 0.0:
		draw_rect(Rect2(p.x - w * 0.5, p.y - 4, w * clampf(e.shield / e.max_shield, 0, 1), 2.5), Color(0.45, 0.85, 1))

func _draw_unit(u: Unit, view: Rect2) -> void:
	var s := _screen(u.position + Vector3(0, 1.2, 0))
	if not view.has_point(s): return
	var r := maxf(s.distance_to(_screen(u.position + Vector3(0, 1.2, 0) + game.rig.camera.global_basis.x * u.radius)), 7.0)
	var mine := u.owner_id == me().id
	var col: Color = game.players[u.owner_id].color
	var foe := game.hostile(u)
	if u.selected:
		var b := r + 5.0
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var o: Vector2 = s + q * b
			draw_line(o, o - Vector2(q.x * b * 0.45, 0), Color.WHITE, 2.0)
			draw_line(o, o - Vector2(0, q.y * b * 0.45), Color.WHITE, 2.0)
	var top := s - Vector2(0, r + 13.0)
	if u.selected or u.hp < u.max_hp * 0.995:
		_bar(top, clampf(r * 1.7, 20.0, 76.0), u)
	# Feinde bekommen eine rote Marke, Infanterie ein Buchstabenschild: im Zeichenraster sonst schwer zu sehen
	if u.def.has("icon"):
		var p := s - Vector2(0, r + 20.0)
		var bg := Color(0.75, 0.1, 0.08, 0.9) if foe else Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 0.9)
		draw_rect(Rect2(p.x - 6, p.y - 11, 12, 14), bg)
		draw_string(_font, p + Vector2(-4, 0), u.def.icon, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE if foe else col.lightened(0.4))
	elif foe:
		var p := s - Vector2(0, r + 18.0)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -8), p + Vector2(6, -8), p]), Color(1, 0.22, 0.15))
	for i in u.rank:
		draw_string(_font, s + Vector2(r - 2, r - i * 7.0), "^", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.9, 0.3))
	if mine:
		if u.burrowed: draw_arc(s, r + 3.0, 0, TAU, 18, Color(0.5, 1, 0.4, 0.8), 2.0)
		if u.stance: draw_string(_font, s + Vector2(-r - 10, r), "=", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.3))
		if u.def.has("harvest") and u.cargo > 0.0 and u.selected:
			draw_rect(Rect2(s.x - 20, top.y + 6, 40.0 * u.cargo / u.def.harvest, 3), Color(0.9, 0.4, 1))
		if u.group >= 0 and u.selected: draw_string(_font, s + Vector2(-r - 8, -r), str(u.group), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	if u.temp > 0.0: draw_string(_font, s + Vector2(-8, r + 10), "0101", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)

func _draw_building(b: Building, view: Rect2) -> void:
	var s := _screen(b.position + Vector3(0, 1, 0))
	if not view.has_point(s): return
	var r := s.distance_to(_screen(b.position + Vector3(0, 1, 0) + game.rig.camera.global_basis.x * b.radius))
	if b.selected:
		var pts := PackedVector2Array()
		var h := Vector2(b.size) * World.CELL * 0.5
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
			pts.append(_screen(b.position + Vector3(h.x * q.x, 0.4, h.y * q.y)))
		draw_polyline(pts, Color.WHITE, 2.0)
		if b.rally != Vector3.INF and b.owner_id == me().id:
			draw_dashed_line(s, _screen(b.rally), Color(1, 1, 1, 0.7), 2.0, 8.0)
			draw_arc(_screen(b.rally), 7.0, 0, TAU, 16, Color.WHITE, 2.0)
	if b.selected or b.hp < b.max_hp * 0.98:
		_bar(s - Vector2(0, r * 0.9 + 14.0), clampf(r * 1.6, 30.0, 150.0), b)
	if b.owner_id == me().id:
		if b.repairing: draw_string(_font, s + Vector2(-5, 5), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.4, 1, 0.5))
		if not b.powered() and int(game.time * 2.0) % 2 == 0:
			draw_string(_font, s + Vector2(-34, 5), "KEIN STROM", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.4, 0.2))
	if not b.inside.is_empty():
		draw_string(_font, s + Vector2(-16, 0), "%d/%d" % [b.inside.size(), b.def.garrison], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, game.players[b.owner_id].color)
