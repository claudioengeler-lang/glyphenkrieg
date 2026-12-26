class_name PlayerState
extends RefCounted
## Ein Spieler (Mensch oder KI): Guthaben, Energie, Bauschlangen, Forschung, Superkraft.

const TABS := ["build", "def", "inf", "veh", "tech"]

var game: Game
var id := 0
var team := 0
var faction := 0
var color := Color.WHITE
var name := ""
var human := false
var ai: AiPlayer = null
var defeated := false

var credits := 5000.0
var power_make := 0
var power_use := 0
var buildings: Array[Building] = []
var units: Array[Unit] = []
var queues := {"build": [], "def": [], "inf": [], "veh": [], "tech": []}   # Eintraege: {key, paid}
var ready := {"build": "", "def": ""}                                      # fertig, wartet auf Bauplatz
var upgrades := {}
var mods := {"dmg": 0.0, "armor": 0.0, "build": 0.0, "regen": 0.0, "speed": 0.0, "range": 0.0, "shield": 0.0, "income": 0.0}
var charge := 0.0                                                          # Superkraft in Sekunden
var charge_warned := false
var income_factor := 1.0
var allow_super := true
var tech_limit := 3                                                        # von Missionen begrenzt
var banned := []                                                           # von Missionen gesperrt
var stats := {"built": 0, "lost": 0, "killed": 0, "razed": 0, "mined": 0.0}
var last_attack := {"pos": Vector3.ZERO, "time": -99.0}

func low_power() -> bool:
	return power_use > power_make

func recount() -> void:
	power_make = 0
	power_use = 0
	for b in buildings:
		if b.dead or b.rising > 0.0: continue
		var p: int = b.def.power
		if p > 0:
			power_make += int(p * clampf(b.hp / b.max_hp + 0.25, 0.0, 1.0))
		else:
			power_use -= p

func count_role(role: String) -> int:
	var n := 0
	for b in buildings:
		if not b.dead and b.def.role == role and b.rising <= 0.0:
			n += 1
	return n

func count_units(key: String) -> int:
	var n := 0
	for u in units:
		if not u.dead and u.key == key and u.temp <= 0.0: n += 1
	return n

func queued(key: String) -> int:
	var n := 0
	for q in queues[Defs.tab_of(key)]:
		if q.key == key: n += 1
	if ready.values().has(key): n += 1
	return n

func army_size() -> int:
	var n := 0
	for u in units:
		if u.temp <= 0.0: n += 1
	return n

## Fraktionen, deren Technik der Spieler nutzen darf (auch durch eroberte Gebaeude).
func factions_with(role: String) -> Array:
	var out := []
	for b in buildings:
		if not b.dead and b.def.role == role and b.rising <= 0.0 and b.def.f >= 0 and not out.has(b.def.f):
			out.append(b.def.f)
	out.sort_custom(func(a, _b): return a == faction)
	return out

## Was in einem Reiter der Bauleiste erscheint.
func options(tab: String) -> Array:
	var out := []
	match tab:
		"build", "def":
			for f in factions_with("hq"):
				out.append_array(Defs.buildings_in_tab(f, tab))
		"inf", "veh":
			for f in factions_with("barracks" if tab == "inf" else "factory"):
				out.append_array(Defs.unit_keys(f, tab))
		"tech":
			if count_role("lab") > 0:
				out = Defs.upgrade_keys(faction)
	return out.filter(func(k): return not banned.has(k) and _tier(k) <= tech_limit and not (Defs.get_def(k).get("role", "") == "super" and not allow_super))

func _tier(key: String) -> int:
	if Defs.UNITS.has(key): return Defs.UNITS[key].tier
	if Defs.BUILDINGS.has(key):
		return {"radar": 1, "lab": 2, "super": 3}.get(Defs.BUILDINGS[key].role, 0)
	return 2

const ROLE_NAMES := {"hq": "Hauptgebäude", "power": "Kraftwerk", "refinery": "Raffinerie", "barracks": "Kaserne",
	"factory": "Fahrzeugwerk", "radar": "Radar", "lab": "Labor", "super": "Superbau"}

## Leerer Text = darf gebaut werden, sonst der Grund.
func why_not(key: String) -> String:
	var d := Defs.get_def(key)
	if banned.has(key) or _tier(key) > tech_limit:
		return "In dieser Mission nicht verfügbar"
	if Defs.UPGRADES.has(key):
		if upgrades.has(key): return "Bereits erforscht"
		if queued(key) > 0: return "Wird erforscht"
		return "" if count_role("lab") > 0 else "Benötigt: Labor"
	if Defs.BUILDINGS.has(key):
		if not factions_with("hq").has(d.f): return "Benötigt: Hauptgebäude"
		for r in d.get("req", []):
			if count_role(r) == 0: return "Benötigt: " + ROLE_NAMES.get(r, r)
		if d.role == "super" and not allow_super: return "Superwaffen sind ausgeschaltet"
		if d.has("limit"):
			var have := queued(key)
			for b in buildings:
				if b.key == key: have += 1
			if have >= d.limit: return "Nur einmal erlaubt"
		return ""
	var producer := "barracks" if d.cat == "inf" else "factory"
	if not factions_with(producer).has(d.f): return "Benötigt: " + ROLE_NAMES[producer]
	var need: String = ["", "radar", "lab", "super"][d.tier]
	if need != "" and count_role(need) == 0: return "Benötigt: " + ROLE_NAMES[need]
	if d.has("needs") and count_role(d.needs) == 0: return "Benötigt: " + ROLE_NAMES[d.needs]
	if d.has("limit") and count_units(key) + queued(key) >= d.limit: return "Nur eine erlaubt"
	if army_size() + queues.inf.size() + queues.veh.size() >= Defs.UNIT_LIMIT: return "Einheitenlimit erreicht"
	return ""

func enqueue(key: String) -> bool:
	if why_not(key) != "":
		return false
	var tab := Defs.tab_of(key)
	if ready.get(tab, "") != "" and (tab == "build" or tab == "def"):
		return false
	if queues[tab].size() >= 20:
		return false
	queues[tab].append({"key": key, "paid": 0.0})
	return true

## Nimmt den letzten Auftrag dieser Art zurueck und erstattet das bezahlte Geld.
func cancel(key: String) -> bool:
	var tab := Defs.tab_of(key)
	if ready.get(tab, "") == key:
		ready[tab] = ""
		credits += Defs.get_def(key).cost
		return true
	var q: Array = queues[tab]
	for i in range(q.size() - 1, -1, -1):
		if q[i].key == key:
			credits += q[i].paid
			q.remove_at(i)
			return true
	return false

func progress(tab: String) -> float:
	if queues[tab].is_empty(): return 0.0
	return queues[tab][0].paid / Defs.get_def(queues[tab][0].key).cost

func build_speed(tab: String) -> float:
	var role: String = {"build": "hq", "def": "hq", "inf": "barracks", "veh": "factory", "tech": "lab"}[tab]
	var n := count_role(role)
	if n == 0: return 0.0
	var s := 1.0 + (n - 1) * Defs.EXTRA_FACTORY
	s *= 1.0 + mods.build
	if low_power(): s *= Defs.LOW_POWER_RATE
	return s

func tick(delta: float) -> void:
	if defeated: return
	recount()
	for tab in TABS:
		_tick_queue(tab, delta)
	if allow_super and count_role("super") > 0:
		var full: float = power_def().charge
		if charge < full and not low_power():
			charge = minf(charge + delta, full)
			if charge >= full:
				game.on_power_ready(self)
	else:
		charge = 0.0

func power_def() -> Dictionary:
	return Defs.POWERS[Defs.FACTIONS[faction].power]

func power_ready() -> bool:
	return allow_super and count_role("super") > 0 and charge >= power_def().charge and not low_power()

func _tick_queue(tab: String, delta: float) -> void:
	var q: Array = queues[tab]
	if q.is_empty() or ready.get(tab, "") != "":
		return
	var item: Dictionary = q[0]
	var cost: float = Defs.get_def(item.key).cost
	var want := minf(Defs.BUILD_RATE * build_speed(tab) * delta, cost - item.paid)
	var pay := minf(want, credits)              # leere Kasse: der Bau pausiert
	credits -= pay
	item.paid += pay
	if item.paid < cost - 0.01:
		return
	if tab == "build" or tab == "def":
		q.pop_front()
		ready[tab] = item.key
		game.on_building_ready(self, item.key)
	elif tab == "tech":
		q.pop_front()
		_apply_upgrade(item.key)
	elif game.spawn_from_factory(self, item.key):
		q.pop_front()

func _apply_upgrade(key: String) -> void:
	upgrades[key] = true
	for m in Defs.UPGRADES[key].fx:
		mods[m] += Defs.UPGRADES[key].fx[m]
	for u in units:
		u.apply_mods()
	game.announce(self, "Forschung abgeschlossen: " + Defs.UPGRADES[key].name, "gut")

func nearest_building(role: String, p: Vector3) -> Building:
	var best: Building = null
	var bd := INF
	for b in buildings:
		if b.dead or b.def.role != role or b.rising > 0.0: continue
		var d := b.position.distance_squared_to(p)
		if d < bd:
			bd = d
			best = b
	return best

func base_pos() -> Vector3:
	for b in buildings:
		if b.def.role == "hq": return b.position
	return buildings[0].position if not buildings.is_empty() else (units[0].position if not units.is_empty() else Vector3.ZERO)
