extends SceneTree
## Phase 5's new battle types (docs/expansion_roadmap.md, spec section 19): Siege Defense,
## Relief Force, Counteroffensive, Last Stand and Encirclement. Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/encounters_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## B  The five are registered: their rules, their Battle Modes scenarios, sound data
## S  Siege Defense: rings of gates, the outermost first; a breached ring isn't defeat; the
##    Fall back order; the keep last; the masons rebuild (endless)
## E  Encirclement: the fort in the middle, enemies from every side with a heaviest one
##    each wave; the reserve; the fort falling loses
## L  Last Stand: a set army, no hiring (walls still), thin gold, longer to save the
##    downed, reinforcements now and then
## R  Relief Force: the town's own defenders fight on their own until it's relieved; raiders
##    on the road; relieving it brings them over; it can't be won before
## C  Counteroffensive: defend, an opening, take the position (garrison and all), it's the
##    new line, pushed back if they retake it, the last one held wins
## P  Each one played for real a while, with a small army: waves come and go, nothing breaks

const Data = preload("res://scripts/data/data.gd")
const Scenarios = preload("res://scripts/mission/scenarios.gd")
const Rules = preload("res://scripts/mission/rules.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
const SAVE := "user://encounters_test.cfg"
const NEW := {"siege": "rules_siege.gd", "relief": "rules_relief.gd", "counter": "rules_counter.gd",
	"laststand": "rules_laststand.gd", "encircle": "rules_encircle.gd"}
var main
var fails := 0
var checks := 0
var only := ""


func check(ok: bool, what: String) -> void:
	checks += 1
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	root.get_node("Campaign").save_path = SAVE
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		only = args[0]
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _on(s: String) -> bool:
	return only == "" or s in only


func _run() -> void:
	seed(3)
	for s in ["B", "S", "E", "L", "R", "C", "P"]:
		if _on(s):
			await call("_" + s.to_lower())
	if main != null:
		main.free()
	for f in [SAVE, "user://encounters_test_records.cfg"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## Battle Modes scenario `id`, on Normal.
func _battle(id: String) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = "user://encounters_test_records.cfg"
	root.add_child(main)
	await _frames(3)
	main.missions._on_mode_chosen("battle:%s:normal" % id)
	await _frames(3)
	if main.hud.story != null:
		main.hud.story.skip()
	await _frames(2)


func _of(t: String) -> String:
	for id in Scenarios.SCENARIOS:
		if Scenarios.SCENARIOS[id]["type"] == t:
			return id
	return ""


func _troop(kind: String, at: Vector2):
	var w = Warrior.new()
	w.setup(kind, Data.WARRIORS[kind], main, at)
	w.position = at
	main.warrior_layer.add_child(w)
	return w


func _kill_all() -> void:
	for e in main.battlefield.get_enemies():
		e.take_damage(1e9, false)
	main.spawn_queue.clear()


# --- B ---

func _b() -> void:
	for t in NEW:
		check(Scenarios.TYPES.has(t), "%s is a Battle Modes type" % t)
		var r = Rules.make({"type": t})
		check(r.get_script().resource_path.ends_with(NEW[t]), "%s battles use %s" % [t, NEW[t]])
		var id := _of(t)
		check(id != "", "%s has a scenario of its own" % t)
		if id == "":
			continue
		var m: Dictionary = Scenarios.SCENARIOS[id]
		var kinds := []
		for key in ["pool", "extra"]:
			for w in m.get(key, {}):
				kinds += m[key][w]
		check(kinds.all(func(k): return Data.ENEMIES.has(k)) and (m["pool"] as Dictionary).has(1), "%s sends known foes from wave 1" % id)
		for a in m.get("allies", []):
			check(Data.WARRIORS.has(a["kind"]), "%s's army is of real troops" % id)


# --- S ---

func _s() -> void:
	await _battle(_of("siege"))
	var r = main.rules
	check(main.castle.visible and r.layers.size() >= 3, "Siege Defense: the keep, behind %d rings of walls" % r.layers.size())
	var outer: Array = r.standing(0)
	main.waves.start_wave(true)
	await _frames(90)
	var foes: Array = main.battlefield.get_enemies()
	check(not foes.is_empty() and foes.all(func(e): return e.goal == null or outer.has(e.goal) or e.flying), "the enemy goes for the outer ring's gates")
	for g in outer:
		g.take_damage(1e9)
	await _frames(2)
	check(r.ring == 1 and not main.game_over, "the outer ring breached: not the end")
	check(r.action_label() != "", "the Fall back order is offered")
	var w = _troop("swordsman", Vector2(main.FIELD_W / 2.0, 250))
	r.action()
	await _frames(1)
	check(w.post.y > float(r.layers[1]["y"]), "Fall back: the troop's new post is behind the next ring (%d)" % w.post.y)
	check(r.enemy_goal(foes[0] if not foes.is_empty() else w) in r.standing(1), "the enemy turns on the next ring")
	for i in range(1, r.layers.size()):
		for g in r.standing(i):
			g.take_damage(1e9)
	await _frames(2)
	check(r.ring == r.layers.size() and r.enemy_goal(w) == null and not main.game_over, "every ring down: the keep is what's left")
	check(r.status().contains("keep"), "and the status line says so")
	# Endless: the masons rebuild.
	for i in int(r._s().get("mend", 4)):
		r.wave_cleared(main.wave)
	check(r.ring == r.layers.size() - 1 and not r.standing(r.ring).is_empty(), "the masons rebuild the outermost fallen ring")


# --- E ---

func _e() -> void:
	await _battle(_of("encircle"))
	var r = main.rules
	check(not main.castle.visible and r.fort != null and r.objective_only(), "Encirclement: no castle, the fort in the middle")
	r.mission = r.mission.duplicate(true)   # (the scenario's own data is read-only)
	r.mission["encircle"]["heavy"] = 1.0
	r.heavy_side = "east"
	var p: Vector2 = r.spawn_point(12.0)
	check(p.x > main.FIELD_W * 0.8, "from the east: they come in on the right (%d)" % p.x)
	r.heavy_side = "west"
	check(r.spawn_point(12.0).x < main.FIELD_W * 0.2, "from the west: on the left")
	r.heavy_side = "south"
	check(r.spawn_point(12.0).y > main.CASTLE_Y - 100, "from behind: up from the bottom")
	r.mission["encircle"]["heavy"] = 0.5
	main.waves.start_wave(true)
	await _frames(5)
	var first: String = r.heavy_side
	check(r.status().contains("heaviest"), "each wave says where it's heaviest")
	main.wave_active = true
	main.wave = 4
	r.process(0.1)
	check(r.heavy_side != first, "the weight shifts the next wave")
	check(r.reserve_ready and r.action_label() != "", "a reserve is ready every few waves")
	var before: int = main.battlefield.get_warriors().size()
	r.action()
	await _frames(2)
	check(main.battlefield.get_warriors().size() > before and not r.reserve_ready, "calling it in brings fresh troops to the fort")
	r.fort.take_damage(1e9)
	await _frames(3)
	check(main.game_over and not main.victory, "the fort falling loses")


# --- L ---

func _l() -> void:
	await _battle(_of("laststand"))
	var r = main.rules
	var army: Array = r.army()
	check(army.size() >= 8, "Last Stand: a set army on the field (%d)" % army.size())
	check(not main.missions.allowed("swordsman") and not main.missions.allowed("archer"), "no troops can be hired")
	check(main.missions.allowed("barricade") and main.missions.allowed("repair"), "walls and repairs still can")
	check(is_equal_approx(main.down_time, 20.0 * float(r._l().get("down_time", 1.6))), "the downed hold on longer")
	main.waves.start_wave(true)
	await _frames(120)
	var e = main.battlefield.get_enemies()[0] if not main.battlefield.get_enemies().is_empty() else null
	if e != null:
		var g0: int = main.gold
		var bounty: int = e.bounty
		e.take_damage(1e9, false)
		await _frames(1)
		check(main.gold - g0 <= ceili(bounty * 0.5) + 1, "thin gold: half a kill's bounty (%d of %d)" % [main.gold - g0, bounty])
	main.wave = 4
	main.wave_active = true
	var n: int = r.army().size()
	r.process(0.1)
	await _frames(2)
	check(r.army().size() > n, "reinforcements fight their way through every few waves")
	check(r.status().contains("no recruits"), "the status line says there are no recruits")


# --- R ---

func _r() -> void:
	await _battle(_of("relief"))
	var r = main.rules
	check(not main.castle.visible and r.town != null and not r.defenders.is_empty(), "Relief Force: no castle, a town up the field with its defenders")
	var d = r.defenders[0]
	check(d.independent and main.formation_ctl._warrior_at(d.position) == null and not main.groups._groupable(d), "the defenders fight on their own: not yours to pick")
	check(main.battlefield.get_enemies().size() >= r._r().get("besiegers", []).size(), "the besiegers are at its walls from the start")
	check(r.wave_cleared(99) == false, "it can't be won before the town is relieved")
	var goals := []
	for i in 4:
		goals.append(r.enemy_goal(null))
	check(goals.has(null) and goals.has(r.town), "some of each wave come down the road for your army")
	main.deploying = false   # (past the deploy phase)
	var w = _troop("swordsman", r.town.position + Vector2(0, 80))
	for i in 3:
		_kill_all()
		await _frames(1)
	_kill_all()
	r.process(0.1)
	check(r.relieved, "a troop at the walls with the besiegers beaten: relieved")
	check(not d.independent, "its defenders are yours now")
	check(r.enemy_goal(null) == r.town, "and every enemy goes for the town")
	r.town.take_damage(1e9)
	await _frames(3)
	check(main.game_over and not main.victory, "the town falling loses")


# --- C ---

func _c() -> void:
	await _battle(_of("counter"))
	var r = main.rules
	check(r.zones.size() >= 3 and r.held == -1 and r.enemy_goal(null) == null, "Counteroffensive: positions up the field; the camp to hold first")
	main.waves.start_wave(true)
	await _frames(30)
	_kill_all()
	r.wave_cleared(1)
	check(r.phase == "opening" and r.holds_waves(), "the wave beaten: an opening, and no new wave meanwhile")
	await _frames(2)
	var z = r.zones[0]
	var garrison: Array = main.battlefield.enemies_near(z.position, z.zone_r + 40.0)
	check(not garrison.is_empty(), "the position has a garrison")
	_kill_all()
	var w = _troop("swordsman", z.position)
	w.post = z.position
	await _frames(2)
	for i in 30:
		_kill_all()   # (stragglers of the wave)
		r.process(0.5)
	check(r.held == 0 and r.phase == "defend", "held unopposed long enough: taken, the new line")
	check(r.enemy_goal(null) == z, "the counterattack comes for it")
	# Pushed back: only they on it.
	w.queue_free()
	await _frames(2)
	main.waves._spawn_enemy("orc", 1, z.position)
	await _frames(2)
	for i in 60:
		r.process(0.5)
	check(r.held == -1 and r.pushed_back == 1, "they took it back: pushed back to the camp")
	# The last one taken and held through a counterattack: the push is done.
	r.held = r.zones.size() - 1
	r.phase = "defend"
	check(r.wave_cleared(5) == false or r.endless(), "endless: the push starts again rather than ending")


# --- P ---

## Each scenario played for real: a small army where it's needed, three waves' worth.
func _p() -> void:
	for t in NEW:
		var id := _of(t)
		await _battle(id)
		var r = main.rules
		var at := Vector2(main.FIELD_W / 2.0, 520)
		match t:
			"siege":
				at = Vector2(main.FIELD_W / 2.0, float(r.layers[0]["y"]) + 50.0)
			"encircle":
				at = r.fort.position + Vector2(0, 70)
			"relief":
				at = Vector2(main.FIELD_W / 2.0, 560)
		if t != "laststand":
			for i in 8:
				var kind: String = ["swordsman", "archer", "pikeman", "archer"][i % 4]
				var spot: Vector2 = main.paths.open_spot(main.hiring._clamp_post(at + Vector2((i - 3.5) * 36.0, (i % 2) * 40.0)))
				_troop(kind, spot)
		main.waves.start_wave(true)
		Engine.time_scale = 3.0
		var frames := 0
		while frames < 60 * 70 and not main.game_over and main.wave < 3:
			await process_frame
			frames += 1
			if not main.wave_active and not main.game_over and not r.holds_waves():
				main.waves.start_wave(true)
			if t == "relief" and frames % 120 == 0:
				for w in main.battlefield.get_warriors():
					if not w.independent and not r.relieved:
						w.order_to(main.paths.open_spot(r.town.position + Vector2(randf_range(-60, 60), 90)))   # (marching on the town)
		Engine.time_scale = 1.0
		check(main.wave >= 2, "%s: the waves come (wave %d)" % [id, main.wave])
		check(r.status() != "", "%s: the status line says how it stands (%s)" % [id, r.status()])
		print("     %s after %ds: wave %d, %s%s" % [id, frames / 60, main.wave, r.status(), ", over" if main.game_over else ""])
