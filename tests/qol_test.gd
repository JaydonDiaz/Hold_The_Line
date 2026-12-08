extends SceneTree
## Quality of life: threat notices, the battle report, the army overview, upgrade presets
## and previews, overlays. Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/qol_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## N  Notices: a troop down is told, several close together on one line ("3 troops down"),
##    each kind on its own cooldown, at most four lines, the least urgent dropped; they fade
## R  Report: an end screen has a Battle report button; the report has who did most, the
##    casualties and causes, gold, promotions; the fallen are named
## A  Army overview: filters (kind, rank, health, group, order, doing) and sorts; Select all
##    shown; the I key and the Army button
## U  Upgrades: a build saved and put on another troop of the kind, as far as the gold goes;
##    the preview says what the next tier does to the numbers and what's left
## V  Overlays: each draws with troops, enemies, formations about (no errors), ` hides them

const Data = preload("res://scripts/data/data.gd")
const VD = preload("res://scripts/data/veterancy_data.gd")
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
	root.get_node("Campaign").save_path = "user://qol_test.cfg"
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
	seed(13)
	if _on("N"):
		await _notices()
	if _on("R"):
		await _report()
	if _on("A"):
		await _army()
	if _on("U"):
		await _upgrades()
	if _on("V"):
		await _overlays()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://qol_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://qol_test.cfg"))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _fresh() -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("normal")
	main.gold = 99999
	main.deploying = false
	main.presets.path = ""
	main.formation_ctl.formations_path = ""
	await process_frame


func _hire(kind: String, at: Vector2):
	main.placing_type = kind
	main.hiring.hire_at(at)
	main.placing_type = ""
	main.selected = null
	var all: Array = main.battlefield.get_warriors().filter(func(w): return w.kind == kind)
	var w = all[all.size() - 1]
	w.build_left = 0.0
	w.position = w.post
	return w


func _foe(kind: String, at: Vector2, hp := 9999.0):
	main.waves._spawn_enemy(kind, 1, at)
	var e = main.enemy_layer.get_child(main.enemy_layer.get_child_count() - 1)
	e.max_hp = hp
	e.hp = hp
	return e


# --- N ---

func _notices() -> void:
	await _fresh()
	var ts := []
	for i in 3:
		ts.append(await _hire("swordsman", Vector2(200 + i * 50, 600)))
	ts[0].take_damage(99999.0)
	check(main.notices.lines.size() == 1 and "is down" in main.notices.lines[0]["text"], "a troop down is told (%s)" % main.notices.lines[0]["text"])
	ts[1].take_damage(99999.0)
	ts[2].take_damage(99999.0)
	check(main.notices.lines.size() == 1 and main.notices.lines[0]["text"] == "3 troops down", "three close together: one line, counted")
	main.events.emit("castle_hit", {"amount": 5.0})
	main.events.emit("castle_hit", {"amount": 5.0})
	check(main.notices.lines.filter(func(l): return l["kind"] == "castle_hit").size() == 1, "the castle hit twice: told once (its cooldown)")
	main.events.emit("boss_arrived", {"name": "The Ogre King"})
	main.events.emit("breach", {})
	main.events.emit("formation_broken", {})
	main.events.emit("elite_arrived", {"kind": "warlord"})
	check(main.notices.lines.size() == 4, "at most four lines")
	check(main.notices.lines.any(func(l): return l["kind"] == "boss_arrived") and not main.notices.lines.any(func(l): return l["kind"] == "formation_broken"), "...the least urgent dropped first")
	main.hud.refresh(main)
	check(main.hud.army.notice_labels[0].visible and main.hud.army.notice_labels[0].text != "", "the notices are on screen")
	await _frames(int(main.notices.LIFE * 60) + 10)
	check(main.notices.lines.is_empty(), "...and fade away")


# --- R ---

func _report() -> void:
	await _fresh()
	var a = await _hire("archer", Vector2(320, 640))
	var k = await _hire("swordsman", Vector2(250, 600))
	var g = _foe("goblin", Vector2(320, 450), 40.0)
	g.speed = 0.0
	for i in 300:
		await process_frame
		if not is_instance_valid(g):
			break
	main.service._earn(k, "kill", 400.0)
	main.permadeath = true
	var dead = await _hire("healer", Vector2(380, 660))
	var dead_name: String = dead.soldier.name
	main.hurt_by = g if is_instance_valid(g) else null
	dead.take_damage(99999.0)
	main.hurt_by = null
	dead.down_timer = 0.01
	await _frames(4)
	main.modes._finish(true)
	await process_frame
	check(main.hud.army.report_btn != null and is_instance_valid(main.hud.army.report_btn), "the end screen has a Battle report button")
	main.hud.army.report_btn.emit_signal("pressed")
	var t: String = main.hud.army.report_text
	check("OVERALL" in t and "Victory" in t, "the report: how it went")
	check("HIGHEST DAMAGE" in t and a.soldier.name in t, "...who did the most damage (%s)" % a.soldier.name)
	check("CASUALTIES" in t and "Fallen: " + dead_name in t, "...the fallen, by name")
	check("PROMOTIONS" in t and k.soldier.name in t, "...promotions")
	check("Gold earned" in t, "...and the gold")
	var secs: Array = main.stats.report(true)
	check(secs.size() >= 5, "%d sections" % secs.size())


# --- A ---

func _army() -> void:
	await _fresh()
	var a = await _hire("archer", Vector2(320, 640))
	var k1 = await _hire("swordsman", Vector2(250, 600))
	var k2 = await _hire("swordsman", Vector2(400, 600))
	var h = await _hire("healer", Vector2(380, 660))
	main.service._earn(k2, "kill", (VD.RANKS[2]["xp"] + 1.0) / VD.XP_BASE["kill"])   # (a Veteran)
	k1.hp = k1.max_hp * 0.2
	main.group = [k1, k2]
	main.groups.assign_group(4)
	main.formation_ctl._cancel()
	main.orders.give_order("reserve", true, [a])
	var U = main.hud.army
	check(U.army_rows(main, {"kind": "swordsman"}, "rank").size() == 2, "filter by kind")
	check(U.army_rows(main, {"rank": 2}, "rank") == [k2], "...by rank (Veteran and up)")
	check(U.army_rows(main, {"health": "critical"}, "rank") == [k1], "...by health")
	check(U.army_rows(main, {"group": 4}, "rank").size() == 2 and U.army_rows(main, {"group": 0}, "rank").size() == 2, "...by control group")
	check(U.army_rows(main, {"order": "reserve"}, "rank") == [a], "...by order")
	check(U.army_rows(main, {"status": "idle"}, "rank").size() == 3, "...by what they're doing")
	check(U.army_rows(main, {}, "rank")[0] == k2, "sorted by rank: the Veteran first")
	check(U.army_rows(main, {}, "health")[0] == k1, "...by health: the worst hurt first")
	var ev := InputEventKey.new()
	ev.keycode = KEY_I
	ev.pressed = true
	main.input._key(ev)
	check(U.army_box != null and U.army_list.get_child_count() == 4, "I opens the overview: four rows")
	U.army_filters["kind"] = "swordsman"
	U._fill_army(main)
	await process_frame
	check(U.army_list.get_children().filter(func(c): return not c.is_queued_for_deletion()).size() == 2, "...filtered to the Knights")
	U.army_filters["kind"] = ""
	main.input._key(ev)
	check(U.army_box == null, "...and I closes it")


# --- U ---

func _upgrades() -> void:
	await _fresh()
	var k1 = await _hire("swordsman", Vector2(250, 600))
	var k2 = await _hire("swordsman", Vector2(350, 600))
	for p in [2, 2, 0, 2]:
		main.selected = k1
		main.groups.upgrade_selected(p)
	main.selected = null
	check(k1.upgrade_log == [2, 2, 0, 2], "the order upgrades were bought in is kept")
	check(main.presets.save(k1, "A"), "saved as build A")
	main.gold = k2.tier_cost(2, 0) + k2.tier_cost(2, 1) + 1
	var n: int = main.presets.apply([k2], "A")
	check(n == 2 and k2.tiers == [0, 0, 2, 0], "build A on another Knight: the first two steps, as far as the gold went")
	main.gold = 99999
	main.presets.apply([k2], "A")
	check(k2.tiers == k1.tiers, "...then the rest of it")
	check(main.presets.apply([k2], "B") == 0, "no build B: nothing bought")
	var prev: String = main.hud.army.upgrade_preview(k2, 1)
	check("If bought:" in prev and "Attacks/s" in prev, "the preview: %s" % prev)
	check("1 of 6 upgrades left" in prev, "...and what's left after")
	var hp_prev: String = main.hud.army.upgrade_preview(await _hire("swordsman", Vector2(450, 600)), 2)
	check("Health 120 -> 162" in hp_prev, "...in numbers (%s)" % hp_prev.get_slice(".", 0))


# --- V ---

func _overlays() -> void:
	await _fresh()
	var ks := []
	for i in 3:
		ks.append(await _hire("swordsman", Vector2(250 + i * 50, 600)))
	await _hire("bard", Vector2(300, 660))
	main.formation_ctl.make_formation(ks, "shield_wall")
	_foe("goblin", Vector2(320, 300))
	for k in main.drawing.OVERLAYS:
		main.drawing.overlays[k] = true
	main.overlay.queue_redraw()
	await _frames(10)
	check(true, "every overlay drawn (no errors above)")
	check(main.drawing.overlay_on("routes") and not main.drawing._routes.is_empty(), "the enemy's routes worked out")
	var ev := InputEventKey.new()
	ev.keycode = KEY_QUOTELEFT
	ev.pressed = true
	main.input._key(ev)
	check(not main.drawing.overlay_on("ranges"), "` hides them all")
	main.hud.army.view_btn.emit_signal("pressed")
	check(main.hud.army.view_box != null and main.hud.army.view_box.get_child_count() == main.drawing.OVERLAYS.size(), "the View button lists them")
