extends Node
## Einstieg: Hauptmenue, Kampagne, Gefecht und der Wechsel zwischen Film und Spiel.

const SAVE := "user://fortschritt.cfg"
const CUTSCENE := "res://scenes/cutscene.tscn"
const LEVELS := ["Leicht", "Mittel", "Schwer"]

var game: Game
var menu: Menu
var _config := {}
var _shot := {}

func _ready() -> void:
	randomize()
	var args := _args()
	if args.has("menue"):
		show_menu(args.menue)
		load("res://tests/shots.gd").call("menu", self, args)
		return
	if args.has("test") or args.has("shot"):
		var t: Node = load("res://tests/%s.gd" % (args.test if args.get("test", "") in ["bedienung", "missionen"] else "autoplay")).new()
		t.args = args
		add_child(t)
		return
	show_menu()

func _args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		out[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return out

func show_menu(page := "main") -> void:
	_close()
	menu = Menu.new()
	menu.skirmish.connect(start)
	menu.mission.connect(start_mission)
	menu.unlocked = progress()
	add_child(menu)
	menu.open(page)

func _close() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	if game:
		game.queue_free()
		game = null
	if menu:
		menu.queue_free()
		menu = null

func start(config: Dictionary) -> void:
	_close()
	_config = config
	game = Game.new()
	game.config = config.duplicate(true)
	game.finished.connect(_on_finished)
	add_child(game)
	game.hud.leave.connect(_on_leave)
	game.hud.restart.connect(func(): start(_config))

func start_mission(id: String, level: int) -> void:
	_close()
	if id == "m01": await play_film("akt1_intro")
	await play_film(Mission.info(id).get("film", ""))
	start(Mission.config(id, level))

## Spielt eine Zwischensequenz, falls es sie gibt. Sonst geht es sofort weiter.
func play_film(id: String) -> void:
	if id == "" or not ResourceLoader.exists(CUTSCENE): return
	var film: Node = load(CUTSCENE).instantiate()
	film.set("sequence_id", id)
	var state := {"done": false}
	film.connect("finished", func(): state.done = true)
	add_child(film)
	while not state.done: await get_tree().process_frame
	film.queue_free()

func _on_finished(won: bool) -> void:
	var id: String = _config.get("mission", "")
	if won and id != "":
		for i in Mission.LIST.size():
			if Mission.LIST[i].id == id: save_progress(i + 1)

func _on_leave() -> void:
	var id: String = _config.get("mission", "")
	var won := game.over and id != "" and not game.human.defeated and game.mission.goals.all(func(g): return g.done or g.get("optional", false))
	_close()
	if won: await play_film(Mission.info(id).get("outro", ""))
	show_menu("campaign" if id != "" else "main")

func progress() -> int:
	var c := ConfigFile.new()
	return c.get_value("kampagne", "frei", 0) if c.load(SAVE) == OK else 0

func save_progress(n: int) -> void:
	if n <= progress(): return
	var c := ConfigFile.new()
	c.load(SAVE)
	c.set_value("kampagne", "frei", n)
	c.save(SAVE)

func _exit_tree() -> void:
	ModelFactory.clear_cache()
