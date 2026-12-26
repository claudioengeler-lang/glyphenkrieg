class_name Entity
extends Node3D
## Gemeinsame Basis von Einheiten und Gebaeuden: Leben, Schild, Rang, Waffen.

var game: Game
var owner_id := -1                 # -1 = neutral
var key := ""
var def := {}
var hp := 100.0
var max_hp := 100.0
var shield := 0.0
var max_shield := 0.0
var radius := 2.0
var sight := 20.0
var selected := false
var dead := false
var is_building := false
var seen := true                   # fuer den menschlichen Spieler sichtbar
var hidden := false                # eingegraben oder Falle: fuer Feinde unsichtbar
var rank := 0                      # 0 Rekrut, 1 Veteran, 2 Elite
var xp := 0.0
var model: Node3D
var turret: Node3D
var target: Entity = null
var last_hit := -99.0
var _cool := []
var _streak_target: Entity = null  # Lanzen-Tank: laenger auf ein Ziel = mehr Schaden
var _streak := 0
var _spin: Array[Node3D] = []

func player() -> PlayerState:
	return game.players[owner_id] if owner_id >= 0 else null

func is_enemy(o: Entity) -> bool:
	if owner_id < 0 or o.owner_id < 0:
		return false
	return game.players[owner_id].team != game.players[o.owner_id].team

func _build_model() -> void:
	if model:
		model.queue_free()
	_spin.clear()
	turret = null
	var c: Color = player().color if owner_id >= 0 else Color(0.8, 0.85, 0.9)
	model = ModelFactory.build(key, c)
	add_child(model)
	for n in model.get_children():
		if n.name.begins_with("Turm"): turret = n
		elif n.name.begins_with("Radar"): _spin.append(n)

func spin_parts(delta: float) -> void:
	for r in _spin:
		r.rotate_y(delta * float(r.get_meta("spin", 0.5)))

func layer() -> String:
	return "a" if def.get("move", "") == "air" else "g"

func armor_type() -> String:
	return "bau" if is_building else def.armor

func edge_dist(o: Entity) -> float:
	return maxf(Vector2(position.x - o.position.x, position.z - o.position.z).length() - o.radius, 0.0)

# ------------------------------------------------------------ Waffen

func weapons() -> Array:
	return def.get("w", [])

func weapon_range(w: Dictionary) -> float:
	var r: float = w.range
	if owner_id >= 0:
		r *= 1.0 + player().mods.range
	return r

func max_range() -> float:
	var r := 0.0
	for w in weapons():
		r = maxf(r, weapon_range(w))
	return r

## Beste Waffe gegen dieses Ziel, leer wenn keine trifft.
func weapon_for(o: Entity) -> Dictionary:
	var best := {}
	var bv := 0.0
	for w in weapons():
		if not o.layer() in w.t: continue
		var v: float = w.dmg / w.rate * Defs.DAMAGE[w.type][o.armor_type()]
		if v > bv:
			bv = v
			best = w
	return best

func can_hit(o: Entity) -> bool:
	return not weapon_for(o).is_empty()

func valid_target(o) -> bool:
	return o != null and is_instance_valid(o) and not o.dead and (is_enemy(o) or (o.owner_id < 0 and o.is_building)) and not o.hidden and o.visible_in_world()

func visible_in_world() -> bool:
	return true

func cool_weapons(delta: float) -> void:
	if _cool.size() != weapons().size():
		_cool.resize(weapons().size())
		_cool.fill(randf() * 0.4)
	for i in _cool.size():
		_cool[i] = maxf(_cool[i] - delta, 0.0)

func damage_factor() -> float:
	var f := 1.0 + 0.25 * rank
	if owner_id >= 0:
		f *= 1.0 + player().mods.dmg
	return f

func muzzle(o: Entity) -> Vector3:
	var h := 1.6
	if turret:
		var t := turret.global_position
		var d := (o.position - t)
		d.y = 0
		return t + d.normalized() * minf(3.0, d.length()) + Vector3(0, 0.4, 0)
	if is_building: h = 4.0
	elif def.cat == "veh": h = 1.8
	return global_position + Vector3(0, h, 0)

## Feuert, wenn die Waffe geladen ist und das Ziel in Reichweite liegt.
func try_fire(o: Entity, extra_range := 0.0) -> bool:
	var w := weapon_for(o)
	if w.is_empty(): return false
	var i := weapons().find(w)
	if i >= _cool.size() or _cool[i] > 0.0: return false
	var d := edge_dist(o)
	if d > weapon_range(w) + extra_range or d < w.get("min", 0.0): return false
	_cool[i] = w.rate * randf_range(0.93, 1.07)
	var dmg: float = w.dmg * damage_factor()
	if def.get("charge", false):
		_streak = mini(_streak + 1, 4) if _streak_target == o else 0
		_streak_target = o
		dmg *= 1.0 + 0.3 * _streak
	if def.get("grows", false):
		dmg *= 1.0 + get("growth")
	game.shoot(self, o, w, dmg, muzzle(o))
	if w.has("multi"):
		var more := game.enemies_near(self, position, weapon_range(w), w.t)
		var n := 1
		for e in more:
			if n >= w.multi: break
			if e != o:
				game.shoot(self, e, w, dmg, muzzle(e))
				n += 1
	return true

func aim_turret(delta: float) -> void:
	if not turret: return
	var want := 0.0
	if valid_target(target):
		var d := target.position - position
		want = wrapf(atan2(-d.x, -d.z) - rotation.y, -PI, PI)
	turret.rotation.y = lerp_angle(turret.rotation.y, want, clampf(delta * 6.0, 0.0, 1.0))

# ------------------------------------------------------------ Schaden

func incoming_factor() -> float:
	var f := 1.0 - 0.12 * rank
	if owner_id >= 0 and not is_building:
		f *= 1.0 - player().mods.armor
	return f

func hurt(amount: float, from: Entity, from_owner: int) -> void:
	if dead: return
	amount *= incoming_factor()
	last_hit = game.time
	if shield > 0.0:
		var s := minf(shield, amount)
		shield -= s
		amount -= s
	hp -= amount
	if owner_id >= 0 and from_owner >= 0 and from_owner != owner_id:
		game.on_hurt(self)
	if hp <= 0.0:
		dead = true
		if from_owner >= 0 and from_owner != owner_id:
			var st = game.players[from_owner].stats
			if is_building: st.razed += 1
			else: st.killed += 1
		if from and is_instance_valid(from) and not from.dead:
			from.gain_xp(def.get("cost", 100) * (0.6 if is_building else 1.0))
		die(from_owner)

func gain_xp(v: float) -> void:
	xp += v
	var base: float = maxf(def.get("cost", 500), 200)
	var r := 2 if xp >= base * 4.5 else (1 if xp >= base * 1.6 else 0)
	if r > rank:
		rank = r
		if owner_id >= 0 and game.players[owner_id].human:
			game.fx.float_text(position + Vector3(0, 4, 0), "VETERAN" if r == 1 else "ELITE", Color(1, 0.95, 0.5))

func heal(v: float) -> void:
	hp = minf(hp + v, max_hp)

func die(_by: int) -> void:
	pass
