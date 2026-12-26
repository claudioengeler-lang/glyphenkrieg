class_name Fx
extends Node3D
## Alle Effekte: Strahlen, Geschosse, Explosionen, zerfallende Schriftzeichen und Toene.
## Netze werden wiederverwendet, damit in grossen Schlachten nichts ruckelt.

const MAX_PARTS := 420
const GLYPHS := "#@%&*+=/\\|<>[]{}$§01"

var game: Game
var beams: Array = []             # {n, t, life, w}
var shots: Array = []             # {n, a, b, t, dur, arc, done, target}
var booms: Array = []             # {n, t, life, r}
var glyphs: Array = []            # {p, v, t, ch, c} werden im Overlay gezeichnet
var texts: Array = []             # {p, t, s, c}
var _pool := {}
var _box := BoxMesh.new()
var _ball := SphereMesh.new()
var _torus := TorusMesh.new()
var _mats := {}
var _snd := {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _last_sound := {}
var volume := 0.6

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ball.radial_segments = 12
	_ball.rings = 6
	_torus.inner_radius = 0.86
	_torus.outer_radius = 1.0
	_torus.rings = 28
	_torus.ring_segments = 5
	for i in 20:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)
	_snd = Sounds.all()

func _mat(c: Color, e: float) -> StandardMaterial3D:
	var k := "%s%.1f" % [c.to_html(), e]
	if not _mats.has(k):
		var m := Models.mat(c, e)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c * minf(e, 1.6)
		_mats[k] = m
	return _mats[k]

func _take(mesh: Mesh, c: Color, e: float) -> MeshInstance3D:
	var free: Array = _pool.get(mesh, [])
	var n: MeshInstance3D
	if free.is_empty():
		n = MeshInstance3D.new()
		n.mesh = mesh
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	else:
		n = free.pop_back()
	n.material_override = _mat(c, e)
	n.visible = true
	n.scale = Vector3.ONE
	return n

func _give(n: MeshInstance3D) -> void:
	n.visible = false
	if not _pool.has(n.mesh): _pool[n.mesh] = []
	_pool[n.mesh].append(n)

func _sees(p: Vector3) -> bool:
	return game.fog_visible(p)

# ------------------------------------------------------------ Strahlen und Geschosse

func beam(a: Vector3, b: Vector3, c: Color, w := 0.22, life := 0.16) -> void:
	if beams.size() > 90 or not (_sees(a) or _sees(b)): return
	var n := _take(_box, c.lerp(Color.WHITE, 0.35), 3.0)
	var d := b - a
	var l := maxf(d.length(), 0.1)
	var up := Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT
	n.global_transform = Transform3D(Basis.looking_at(d / l, up), (a + b) * 0.5)
	n.scale = Vector3(w, w, l)
	beams.append({"n": n, "t": life, "life": life, "w": w, "l": l})

## Geschoss von a nach b. done wird beim Einschlag gerufen.
func shot(a: Vector3, b: Vector3, dur: float, arc: float, c: Color, sz: float, done: Callable, target: Entity = null) -> void:
	var n: MeshInstance3D = null
	if _sees(a) or _sees(b):
		n = _take(_box, c, 3.0)
		n.position = a
		n.scale = Vector3(sz, sz, sz * 2.6)
	shots.append({"n": n, "a": a, "b": b, "t": 0.0, "dur": maxf(dur, 0.05), "arc": arc, "done": done, "target": target, "sz": sz})

func lob(a: Vector3, b: Vector3, dur: float, c: Color, done: Callable) -> void:
	shot(a, b, dur, a.distance_to(b) * 0.3, c, 0.45, done)

func explosion(p: Vector3, r: float, c: Color) -> void:
	sound("bumm" if r > 2.0 else "puff", p, clampf(r / 5.0, 0.25, 1.0))
	if booms.size() > 70 or not _sees(p): return
	var n := _take(_ball, Color(1.0, 0.75, 0.35), 3.0)
	n.position = p
	booms.append({"n": n, "t": 0.0, "life": 0.42 + r * 0.03, "r": r, "k": 0})
	if r > 2.0:
		var m := _take(_torus, c.lerp(Color.WHITE, 0.4), 2.5)
		m.position = p
		booms.append({"n": m, "t": 0.0, "life": 0.5, "r": r * 1.9, "k": 1})

func ring(p: Vector3, r: float, c: Color) -> void:
	if booms.size() > 90 or not _sees(p): return
	var m := _take(_torus, c, 2.5)
	m.position = p + Vector3(0, 0.6, 0)
	booms.append({"n": m, "t": 0.0, "life": 0.55, "r": r, "k": 1})

func smoke(p: Vector3) -> void:
	if booms.size() > 60 or not _sees(p): return
	var n := _take(_ball, Color(0.3, 0.3, 0.32), 0.8)
	n.position = p
	booms.append({"n": n, "t": 0.0, "life": 1.6, "r": 1.5, "k": 2})

func dust(p: Vector3, r: float) -> void:
	for i in 5:
		smoke(p + Vector3(randf_range(-r, r), 0.5, randf_range(-r, r)))

## Zerstoertes zerfaellt in fallende Schriftzeichen.
func shatter(p: Vector3, count: int, c: Color) -> void:
	if not _sees(p): return
	for i in count:
		if glyphs.size() >= MAX_PARTS: return
		glyphs.append({"p": p + Vector3(randf_range(-1.5, 1.5), randf_range(-1, 1.5), randf_range(-1.5, 1.5)),
			"v": Vector3(randf_range(-6, 6), randf_range(4, 13), randf_range(-6, 6)), "t": randf_range(0.7, 1.7),
			"ch": GLYPHS[randi() % GLYPHS.length()], "c": c.lerp(Color.WHITE, randf() * 0.5)})

func float_text(p: Vector3, s: String, c: Color) -> void:
	if texts.size() < 40: texts.append({"p": p, "t": 1.6, "s": s, "c": c})

# ------------------------------------------------------------ Takt

## Spielrelevanter Teil (Einschlaege), laeuft im festen Takt.
func tick(delta: float) -> void:
	var i := 0
	while i < shots.size():
		var s: Dictionary = shots[i]
		s.t += delta
		if s.target != null and is_instance_valid(s.target) and not s.target.dead:
			s.b = s.target.position + Vector3(0, 1.2 if not s.target.is_building else 3.0, 0)
		if s.t >= s.dur:
			if s.n: _give(s.n)
			shots[i] = shots[shots.size() - 1]
			shots.pop_back()
			s.done.call()
			continue
		i += 1

func _process(delta: float) -> void:
	if game == null or game.halted: return
	for s in shots:
		if s.n:
			var f: float = clampf(s.t / s.dur, 0.0, 1.0)
			var p: Vector3 = s.a.lerp(s.b, f) + Vector3(0, sin(f * PI) * s.arc, 0)
			var d: Vector3 = p - s.n.position
			if d.length_squared() > 0.001 and absf(d.normalized().y) < 0.98:
				s.n.basis = Basis.looking_at(d.normalized())
				s.n.scale = Vector3(s.sz, s.sz, s.sz * 2.6)
			s.n.position = p
	for i in range(beams.size() - 1, -1, -1):
		var b: Dictionary = beams[i]
		b.t -= delta
		if b.t <= 0.0:
			_give(b.n)
			beams.remove_at(i)
		else:
			var w: float = b.w * (b.t / b.life)
			b.n.scale = Vector3(w, w, b.l)
	for i in range(booms.size() - 1, -1, -1):
		var b: Dictionary = booms[i]
		b.t += delta
		var f: float = b.t / b.life
		if f >= 1.0:
			_give(b.n)
			booms.remove_at(i)
			continue
		match b.k:
			0: b.n.scale = Vector3.ONE * b.r * sin(f * PI) * 1.6
			1: b.n.scale = Vector3(b.r * f, 1.2, b.r * f)
			2:
				b.n.scale = Vector3.ONE * b.r * (0.4 + f) * (1.0 - f)
				b.n.position.y += delta * 3.0
	for i in range(glyphs.size() - 1, -1, -1):
		var g: Dictionary = glyphs[i]
		g.t -= delta
		g.v.y -= 20.0 * delta
		g.p += g.v * delta
		if g.t <= 0.0: glyphs.remove_at(i)
	for i in range(texts.size() - 1, -1, -1):
		texts[i].t -= delta
		texts[i].p.y += delta * 2.5
		if texts[i].t <= 0.0: texts.remove_at(i)

# ------------------------------------------------------------ Ton

func sound(id: String, p := Vector3.INF, gain := 1.0) -> void:
	if not _snd.has(id) or volume <= 0.0: return
	var now := Time.get_ticks_msec()
	if now - _last_sound.get(id, -1000) < 45: return
	if p != Vector3.INF:
		if not _sees(p): return
		var d := p.distance_to(game.rig.position)
		gain *= clampf(1.15 - d / 110.0, 0.0, 1.0)
		if gain < 0.04: return
	_last_sound[id] = now
	var v := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	v.stream = _snd[id]
	v.volume_db = linear_to_db(clampf(gain * volume, 0.001, 1.0))
	v.pitch_scale = randf_range(0.92, 1.08) if p != Vector3.INF else 1.0
	v.play()
