extends SceneTree
## Performance stress test. A late-game field: ~40 units with six upgrades each (tier-3
## powers everywhere), every emplacement, walls, the castle maxed (7 wall guards, all
## abilities, cast every few seconds), and ~150 enemies kept topped up, at 3x speed.
## Vsync is off and the sim steps a fixed 1/60 s a frame, so every run does the same
## work and the frame times are what the machine can do. Prints a 2-second running
## log, every frame over 55 ms (with what happened that frame), and a summary:
## frame time avg / p50 / p95 / p99 / max, frames over 33 ms, draw calls, objects.
##
## Run from the project folder:
##   Godot --path . --fixed-fps 60 --always-on-top -s tests/perf_stress.gd -- <seconds> <label> [mode]
## (Keep the window in view: macOS stops drawing a covered window, and then the frame
## times mean nothing. The summary warns if that happened.)
## label "typical..." runs a lighter, normal-speed game (16 units, ~50 enemies);
## label "shot" also saves two screenshots to user://.
## "expansion" in the label adds Beacon Towers and Runic Gateways to the emplacements
## (heavy_expansion, typical_expansion...).
## "formed" in the label makes each row of troops a formation (held); "overlays" switches
## every battlefield overlay on; "veterans" ranks every soldier, Seasoned to Legendary
## (heavy_formed_overlays, heavy_veterans...).
## A label with "phone" in it (typical_phone, heavy_phone) plays it as on a phone held
## upright (give it a phone-shaped window: --resolution 400x866): the phone's layout and its drawing shortcuts (the game
## drawn at its own size and scaled up, the ground painted at 1x). For phone-like CPU
## speed, run it on the Mac's efficiency cores: `taskpolicy -c background Godot ...`.
## mode:
##   profile          times each system's _process (units, enemies, effects...)
##   hide=<layer>     hides a layer (enemies, warriors, castle, fx, hud, ambience,
##                    powers, ground, all) to see what drawing it costs
##   hide=freeze,<layer>  freezes the sim (drawing only), optionally hiding a layer
##   drawprof         times each kind of thing's _draw (by script), and how often it redraws
## Every run also splits the frame into its phases: the scripts' _process, the _draw
## callbacks, and rendering (with the renderer's own CPU time).

const Data = preload("res://scripts/data/data.gd")
const EnemyScript = preload("res://scripts/enemies/enemy.gd")
const ENEMY_KINDS := ["goblin", "orc", "wolf", "bat", "sapper", "troll", "warlord", "wyvern"]
var TARGET_ENEMIES := 150

var main
var frames := 0
var start_frame := 90
var sim_frames := 60 * 40
var last_us := 0
var times := []          # ms per frame
var draws := []
var objs := []
var proc := []
var rcpu := []           # ms the renderer spent on the CPU (submitting the frame)
var rgpu := []           # ...and on the GPU
var ph_proc := []        # ms per frame in each phase: every node's _process...
var ph_draw := []        # ...the _draw callbacks (redrawing what changed)...
var t_proc_end := 0      # (when the last node's _process finished)
var t_pre_draw := 0      # (when the renderer started on the frame)
var t_frame_start := 0
var undrawn := 0         # frames the renderer skipped (a hidden or covered window): the numbers don't count then
var drawprof := false
var dprof := {}          # script -> [total usec in _draw, redraws]
var t_last_draw := 0


## Runs after every other node's _process (the last in the frame), to time the phases.
class PhaseProbe extends Node:
	var on_done: Callable
	func _process(_d: float) -> void:
		on_done.call()
var nodes_max := 0
var spikes := 0
var label := ""
var rng := RandomNumberGenerator.new()
var window := []         # frame times in the current 2 s window
var cast_i := 0
var last_cache := 0
var last_fields := 0
const SpritesS = preload("res://scripts/art/sprites.gd")
var profile := false
var hide_layer := ""
var extra_hide := ""
var prof := {}           # system -> total usec


func _initialize() -> void:
	rng.seed = 7
	seed(7)
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		sim_frames = int(a[0]) * 60
	label = a[1] if a.size() > 1 else "run"
	profile = a.size() > 2 and a[2] == "profile"
	drawprof = a.size() > 2 and a[2] == "drawprof"
	if drawprof:
		node_added.connect(_watch_draw)
	hide_layer = a[2].substr(5) if a.size() > 2 and a[2].begins_with("hide=") else ""
	if hide_layer.contains(","):
		extra_hide = hide_layer.get_slice(",", 1)
		hide_layer = hide_layer.get_slice(",", 0)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# Straight to the title screen (a windowed run would otherwise open on the animated
	# splash, which stays over the battle and was being measured with it).
	root.get_node("Campaign").started_once = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	main = load("res://main.tscn").instantiate()
	if label.contains("phone"):
		main.missions.pretend_phone = true
	root.add_child(main)
	var probe := PhaseProbe.new()
	probe.process_priority = 1 << 30
	probe.process_mode = Node.PROCESS_MODE_ALWAYS
	probe.on_done = func():
		t_proc_end = Time.get_ticks_usec()
		t_last_draw = t_proc_end
	root.add_child(probe)
	RenderingServer.frame_pre_draw.connect(func(): t_pre_draw = Time.get_ticks_usec())


func _setup() -> void:
	main.hud.hide_mode_select()
	main.hud.picking = true
	main.setup.choose_mode("normal")
	main.endless = true
	main.wave = 30
	main.gold = 10000000
	var troops := ["swordsman", "archer", "mage", "frost", "martial", "healer", "bard", "alchemist"]
	var emps := ["tower", "cannon", "ballista", "obelisk", "medbay", "statue", "mine"]
	if label.contains("expansion"):
		main.expansion_open = true   # (Phase 2's emplacements: placed below, after the rest)
	var i := 0
	var ys := [300.0, 380.0, 460.0, 540.0, 620.0]
	if label.begins_with("typical"):
		ys = [380.0, 620.0]
		TARGET_ENEMIES = 50
	for y in ys:
		for x in range(50, 600, 70):
			var kind: String = troops[i % troops.size()] if y < 600.0 else emps[i % emps.size()]
			main.placing_type = kind
			main.hiring.hire_at(Vector2(x + (35 if int(y) % 160 == 0 else 0), y))
			i += 1
	if label.contains("expansion"):
		# Two Beacon Towers and a pair of Runic Gateways (they link up), behind the line.
		for h in [["beacon", Vector2(110, 690)], ["beacon", Vector2(500, 690)], ["gateway", Vector2(220, 700)], ["gateway", Vector2(400, 700)]]:
			main.placing_type = h[0]
			main.hiring.hire_at(h[1])
	main.placing_type = ""
	if label.contains("expansion"):
		var all: Array = main.battlefield.get_warriors()
		print("[%s] beacons %d, gateways %d" % [label, all.filter(func(w): return w.kind == "beacon").size(), all.filter(func(w): return w.kind == "gateway").size()])
	# Six upgrades each: 3 in one path and 3 in the next (tier-3 powers everywhere).
	var n := 0
	for w in main.battlefield.get_warriors():
		main.selected = w
		var p := n % 4
		for k in 3:
			main.groups.upgrade_selected(p)
			main.groups.upgrade_selected((p + 1) % 4)
		n += 1
	main.selected = null
	# "formed" in the label: each row of troops made a formation (skirmish / crescent), held.
	if label.contains("formed"):
		var rows := {}
		for w in main.battlefield.get_warriors():
			if not w.is_emplacement():
				var k := int(roundf(w.post.y / 40.0))
				if not rows.has(k):
					rows[k] = []
				rows[k].append(w)
		var fi := 0
		for k in rows:
			main.formation_ctl.make_formation(rows[k], ["skirmish", "crescent"][fi % 2])
			fi += 1
	# "veterans" in the label: every soldier ranked (Seasoned to Legendary, in turn).
	if label.contains("veterans"):
		var VD = load("res://scripts/data/veterancy_data.gd")
		var vi := 0
		for w in main.battlefield.get_warriors():
			var s = main.service.soldier_of(w)
			if s != null and s.veteran:
				s.rank = 1 + vi % VD.LEGENDARY
				s.xp = float(VD.RANKS[s.rank]["xp"])
				main.service._apply_rank(w, true)
				vi += 1
	# "overlays" in the label: every battlefield overlay switched on.
	if label.contains("overlays"):
		for k in main.drawing.OVERLAYS:
			main.drawing.overlays[k] = true
	# Walls.
	main.placing_type = "barricade"
	for seg in [[Vector2(40, 230), Vector2(200, 230)], [Vector2(440, 230), Vector2(600, 230)], [Vector2(260, 700), Vector2(380, 700)]]:
		main.hiring._wall_click(seg[0])
		main.hiring._wall_click(seg[1])
	main.placing_type = ""
	# Castle: everything.
	for p in 4:
		for t in 4:
			main.castle_ctl.castle_upgrade(p)
	for k in Data.ABILITIES:
		main.castle_ctl.ability_item(k)
	main.wave_active = true
	Engine.time_scale = 1.0 if label.begins_with("typical") else 3.0
	if profile:
		main.set_process(false)
		for layer in [main.warrior_layer, main.enemy_layer, main.fx_layer, main.powers, main.castle, main.ambience, main.wall_layer]:
			layer.process_mode = Node.PROCESS_MODE_DISABLED
	match hide_layer:
		"enemies": main.enemy_layer.visible = false
		"warriors": main.warrior_layer.visible = false
		"castle": main.castle.visible = false
		"fx": main.fx_layer.visible = false
		"hud": main.hud.visible = false
		"ambience": main.ambience.visible = false
		"powers": main.powers.visible = false
		"overlay": main.overlay.visible = false
		"ground": RenderingServer.canvas_item_clear(main.get_canvas_item())
		"all":
			for l in [main.enemy_layer, main.warrior_layer, main.castle, main.fx_layer, main.hud, main.ambience, main.powers, main.overlay, main.wall_layer, main.grave_layer]:
				l.visible = false
	print("[%s] setup: %d warriors, %d guards, %d walls" % [label, main.battlefield.get_warriors().size(), main.powers.guards.size(), main.battlefield.get_barricades().size()])


func _top_up() -> void:
	var have: int = main.battlefield.get_enemies().size() + main.spawn_queue.size()
	for k in range(have, TARGET_ENEMIES):
		var kind: String = ENEMY_KINDS[rng.randi() % ENEMY_KINDS.size()]
		main.spawn_queue.append([kind, 30])
	main.spawn_interval = 0.05


func _process(_d: float) -> bool:
	frames += 1
	var now := Time.get_ticks_usec()
	if frames > start_frame + 1:
		if t_proc_end > t_frame_start and t_pre_draw > t_proc_end:
			ph_proc.append((t_proc_end - t_frame_start) / 1000.0)
			ph_draw.append((t_pre_draw - t_proc_end) / 1000.0)
		else:
			undrawn += 1
	t_frame_start = now
	if frames == 5:
		_setup()
	if frames >= 5:
		main.gold = 10000000
		main.castle_hp = main.castle_max   # keep the game going
		if frames % 30 == 0:
			_top_up()
	if extra_hide != "" and frames == start_frame - 1:
		var m := {"ground": main.overlay, "enemies": main.enemy_layer, "warriors": main.warrior_layer, "castle": main.castle, "fx": main.fx_layer, "hud": main.hud, "ambience": main.ambience, "powers": main.powers}
		if m.has(extra_hide): m[extra_hide].visible = false
		if extra_hide == "ground":
			pass
	if extra_hide == "ground" and frames == start_frame + 2:
		RenderingServer.canvas_item_clear(main.get_canvas_item())
	if hide_layer == "freeze" and frames == start_frame - 1:
		main.process_mode = Node.PROCESS_MODE_DISABLED
		main.hud.process_mode = Node.PROCESS_MODE_DISABLED
		for l in [main.enemy_layer, main.warrior_layer, main.castle, main.fx_layer, main.ambience, main.powers, main.wall_layer]:
			l.process_mode = Node.PROCESS_MODE_DISABLED
		# keep redrawing what moves, as if it were live
	if hide_layer == "freeze" and frames > start_frame:
		for l in [main.enemy_layer, main.warrior_layer, main.fx_layer]:
			for n in l.get_children():
				n.queue_redraw()
		main.castle.queue_redraw()
		main.ambience.queue_redraw()
		main.powers.queue_redraw()
	if hide_layer == "ground" and frames == start_frame - 5:
		RenderingServer.canvas_item_clear(main.get_canvas_item())
	if profile and frames > 5:
		_run_profiled(0.05)
	if frames > start_frame:
		var ms := (now - last_us) / 1000.0
		times.append(ms)
		window.append(ms)
		if ms > 33.4:
			spikes += 1
		var cache_n: int = SpritesS._cache.size()
		var fields_n: int = main.paths.fields.size() + (1 if main.paths.troop_grid != null else 0)
		if ms > 55.0:
			print("[%s] SPIKE f%d %.0f ms | new sprites %d | path fields %d->%d | enemies %d fx %d" % [label, frames, ms, cache_n - last_cache, last_fields, fields_n, main.battlefield.get_enemies().size(), main.fx_layer.get_child_count()])
		last_cache = cache_n
		last_fields = fields_n
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		objs.append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		rcpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu())
		rgpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		nodes_max = maxi(nodes_max, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
		# Abilities every few seconds, at the thick of it.
		if frames % 120 == 0:
			var keys: Array = main.powers.abilities()
			var key: String = keys[cast_i % keys.size()]
			cast_i += 1
			main.powers.cooldown[key] = 0.0
			main.powers.trigger(key)
			if main.powers.aiming != "":
				var es: Array = main.battlefield.get_enemies()
				if not es.is_empty():
					main.powers.aim_click(es[0].position)
		if window.size() == 120:
			window.sort()
			print("[%s] t=%3ds enemies %3d fx %3d nodes %4d | frame avg %5.1f max %5.1f ms | draws %d" % [label, (frames - start_frame) / 60,
					main.battlefield.get_enemies().size(), main.fx_layer.get_child_count(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
					_avg(window), window[-1], draws[-1]])
			window.clear()
			var mix := {}
			for n in main.fx_layer.get_children():
				var k: String = n.get("mode") if n.get("mode") != null else n.get_script().resource_path.get_file()
				mix[k] = mix.get(k, 0) + 1
			print("[%s] FXMIX %s" % [label, str(mix)])
	if label == "shot" and frames in [start_frame + 200, start_frame + 420]:
		root.get_texture().get_image().save_png("%sstress_shot_%d.png" % ["user://", frames])
	last_us = now
	if frames >= start_frame + sim_frames:
		_report()
		return true
	return false


## drawprof: a thing's "draw" signal comes right after its _draw, and redraws run one
## after another, so the time since the last one's signal is (about) this one's _draw.
func _watch_draw(n: Node) -> void:
	if not n is CanvasItem:
		return
	var key: String = n.get_script().resource_path.get_file() if n.get_script() != null else n.get_class()
	if n.get_script() != null and n.get_script().resource_path == "":
		key = "inner:" + (n.get_script().get_instance_base_type() as String) + ":" + str(n.get_parent().get_script().resource_path.get_file() if n.get_parent() != null and n.get_parent().get_script() != null else "")
	n.draw.connect(func():
		var now := Time.get_ticks_usec()
		if frames > start_frame:
			var e: Array = dprof.get(key, [0, 0])
			e[0] += now - t_last_draw
			e[1] += 1
			dprof[key] = e
		t_last_draw = now)


func _time(key: String, nodes: Array, d: float) -> void:
	var t0 := Time.get_ticks_usec()
	for n in nodes:
		if is_instance_valid(n) and not n.is_queued_for_deletion() and n.has_method("_process"):
			n._process(d)
	if frames > start_frame:
		prof[key] = prof.get(key, 0) + Time.get_ticks_usec() - t0


func _run_profiled(d: float) -> void:
	_time("main+hud", [main], d)
	_time("warriors", main.warrior_layer.get_children(), d)
	_time("enemies", main.enemy_layer.get_children(), d)
	_time("fx+projectiles", main.fx_layer.get_children(), d)
	_time("powers", [main.powers], d)
	_time("guards", main.powers.guards, d)
	_time("walls", main.wall_layer.get_children(), d)
	_time("castle+xray", [main.castle] + main.castle.get_children(), d)
	_time("ambience", [main.ambience], d)


func _avg(a: Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1)


func _pct(a: Array, p: float) -> float:
	var b := a.duplicate()
	b.sort()
	return b[mini(int(b.size() * p), b.size() - 1)]


func _report() -> void:
	var line := []
	for i in range(mini(300, times.size() - 1), mini(420, times.size())):
		line.append(str(roundi(times[i])))
	print("[%s] SERIES %s" % [label, " ".join(line)])
	if profile:
		var keys := prof.keys()
		keys.sort_custom(func(x, y): return prof[x] > prof[y])
		for k in keys:
			print("[%s] PROFILE %-15s %6.2f ms/frame" % [label, k, prof[k] / 1000.0 / times.size()])
	if drawprof:
		var keys := dprof.keys()
		keys.sort_custom(func(x, y): return dprof[x][0] > dprof[y][0])
		for k in keys.slice(0, 20):
			print("[%s] DRAWPROF %-40s %6.3f ms/frame  %6.1f redraws/frame" % [label, k, dprof[k][0] / 1000.0 / times.size(), float(dprof[k][1]) / times.size()])
	print("[%s] SUMMARY frames %d | frame ms avg %.2f p50 %.2f p95 %.2f p99 %.2f max %.2f | spikes>33ms %d | process ms avg %.2f p99 %.2f | draw calls avg %.0f max %.0f | objects avg %.0f | nodes max %d" % [
			label, times.size(), _avg(times), _pct(times, 0.5), _pct(times, 0.95), _pct(times, 0.99), _pct(times, 1.0), spikes,
			_avg(proc), _pct(proc, 0.99), _avg(draws), _pct(draws, 1.0), _avg(objs), nodes_max])
	if undrawn > 0:
		print("[%s] WARNING %d frames weren't drawn (the window was hidden or covered?): run it again, with the window in view" % [label, undrawn])
	print("[%s] PHASES ms avg: scripts' _process %.2f | _draw callbacks %.2f | rendering and the rest %.2f" % [label, _avg(ph_proc), _avg(ph_draw), _avg(times) - _avg(ph_proc) - _avg(ph_draw)])
	print("[%s] RENDER cpu ms avg %.2f p95 %.2f | gpu ms avg %.2f p95 %.2f" % [label, _avg(rcpu), _pct(rcpu, 0.95), _avg(rgpu), _pct(rgpu, 0.95)])
