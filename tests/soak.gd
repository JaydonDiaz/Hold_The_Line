extends SceneTree
## A long battle, to find what grows until a phone gives up (not a regression test:
## run_all.sh skips it). Plays an endless scenario on the phone's layout from a late wave,
## with a big army and an objective that can't fall, and prints a line a wave: foes on the
## field and still to come, nodes, objects, memory, effects, frame times; at the end, every
## list and table the game keeps that grew. Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/soak.gd -- [scenario] [from wave] [to wave] [army: strong, weak]
## A weak army lets the waves pile up on one another (a forced pace sends the next whether
## or not the last is beaten).

var main
var scenario := "hill_fort"
var from_wave := 20
var to_wave := 60
var army := "strong"
const ROUND := ["swordsman", "archer", "mage", "frost", "martial", "healer", "bard", "alchemist", "pikeman", "assassin", "archer", "mage"]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: scenario = a[0]
	if a.size() > 1: from_wave = int(a[1])
	if a.size() > 2: to_wave = int(a[2])
	if a.size() > 3: army = a[3]
	root.get_node("Campaign").save_path = "user://soak.cfg"
	root.get_node("Campaign").started_once = true
	seed(11)
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	main.missions.pretend_phone = true
	root.add_child(main)
	_run.call_deferred()


func _hire() -> void:
	var c: Vector2 = main.rules.objectives()[0].position if not main.rules.objectives().is_empty() else Vector2(main.FIELD_W / 2.0, 500)
	var have: int = main.battlefield.get_warriors().size()
	for i in range(have, 36 if army == "strong" else 8):
		var kind: String = ROUND[i % ROUND.size()]
		var spot: Vector2 = main.hiring._clamp_post(c + Vector2.from_angle(i * 0.9) * (70.0 + 4.5 * i))
		main.placing_type = kind
		main.hiring.hire_at(spot)
		main.placing_type = ""
	if army == "strong":
		var n := 0
		for w in main.battlefield.get_warriors():
			main.selected = w
			for k in 3:
				main.groups.upgrade_selected(n % 4)
				main.groups.upgrade_selected((n + 1) % 4)
			n += 1
		main.selected = null


## The size of every list and table held by the game's own parts, by name.
func _census() -> Dictionary:
	var out := {}
	var seen := {}
	var parts := {"main": main}
	for p in main.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v = main.get(p["name"])
			if v is Object and is_instance_valid(v) and v.get_script() != null:
				parts[p["name"]] = v
	for part in parts:
		var o: Object = parts[part]
		if seen.has(o.get_instance_id()):
			continue
		seen[o.get_instance_id()] = true
		for p in o.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var v = o.get(p["name"])
				if v is Array or v is Dictionary:
					out["%s.%s" % [part, p["name"]]] = v.size()
	for s in [["sprites", "res://scripts/art/sprites.gd", ["_cache", "_blinks", "_generated"]], ["audio", "res://scripts/audio/audio.gd", ["_cache"]]]:
		for k in s[2]:
			out["%s.%s" % [s[0], k]] = load(s[1]).get(k).size()
	return out


func _run() -> void:
	for i in 3:
		await process_frame
	main.hud.hide_mode_select()
	main.missions._on_mode_chosen("battle:%s:normal" % scenario)
	for i in 5:
		await process_frame
	main.wave = from_wave - 1
	main.gold = 9999999
	_hire()
	main.waves.start_wave(true)
	var first := {}
	var last_wave := from_wave
	var t := Time.get_ticks_usec()
	var ms := []
	var peak := 0
	var fx := 0
	var frames := 0
	while main.wave <= to_wave and not main.game_over:
		await process_frame
		frames += 1
		var now := Time.get_ticks_usec()
		ms.append((now - t) / 1000.0)
		t = now
		peak = maxi(peak, main.battlefield.get_enemies().size())
		fx = maxi(fx, main.fx_layer.get_child_count())
		for o in main.rules.objectives():
			o.hp = o.max_hp
		main.castle_hp = main.castle_max
		if frames % 120 == 0:
			main.gold = 9999999
			_hire()
			if main.rules.action_label() != "" and army == "strong":
				main.rules.action()
		if not main.wave_active and not main.forced_auto:
			main.waves.start_wave()
		if main.wave != last_wave:
			ms.sort()
			print("wave %2d  foes peak %3d now %3d queue %3d  troops %3d  fx %3d  nodes %5d objects %6d orphans %d  mem %6.1f MB  frame avg %5.1f p95 %5.1f max %6.1f ms  sprites %d" % [
				last_wave, peak, main.battlefield.get_enemies().size(), main.spawn_queue.size(), main.battlefield.get_warriors().size(), fx,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
				OS.get_static_memory_usage() / 1048576.0, ms.reduce(func(x, y): return x + y, 0.0) / ms.size(), ms[int(ms.size() * 0.95)], ms[-1],
				load("res://scripts/art/sprites.gd")._cache.size()])
			if first.is_empty():
				first = _census()
			ms.clear()
			peak = 0
			fx = 0
			last_wave = main.wave
	var end := _census()
	print("grew:")
	for k in end:
		if int(end[k]) > int(first.get(k, 0)) + 5:
			print("  %-40s %6d -> %6d" % [k, int(first.get(k, 0)), int(end[k])])
	print("over: ", main.game_over)
	quit()
