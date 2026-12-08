extends SceneTree
## Commanding a big army: control groups, the tactical pause, saved formations per group.
## Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/command_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## G  Control groups: Ctrl+n makes the selection group n (a troop in one group at a time),
##    Ctrl+Shift+n adds, Alt+n takes out, Shift+n selects; picked twice quickly its reserves
##    go in; a rally point and Rally; the bar shows each group's size and health; a group's
##    number kept in a unit's record; plain number keys still hire
## P  Tactical pause: P stops the field (troops, enemies, shots, spawning); orders can be
##    given and happen once it goes on; the pause button and banner
## S  Saved formations: a control group saves and recalls its own shape; others share one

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
	root.get_node("Campaign").save_path = "user://command_test.cfg"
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
	seed(9)
	if _on("G"):
		await _groups()
	if _on("P"):
		await _pause()
	if _on("S"):
		await _saved()
	if main != null:
		main.free()
	for f in ["user://command_test.cfg", "user://command_test_formations.cfg"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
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
	main.formation_ctl.formations_path = "user://command_test_formations.cfg"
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


func _key(code: int, ctrl := false, shift := false, alt := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	ev.ctrl_pressed = ctrl
	ev.shift_pressed = shift
	ev.alt_pressed = alt
	main.input._key(ev)


# --- G ---

func _groups() -> void:
	await _fresh()
	var a = await _hire("swordsman", Vector2(200, 600))
	var b = await _hire("archer", Vector2(250, 640))
	var c = await _hire("healer", Vector2(300, 660))
	var d = await _hire("pikeman", Vector2(400, 600))
	main.group = [a, b, c]
	_key(KEY_1, true)
	check(main.groups.control_group(1).size() == 3 and a.control_group == 1, "Ctrl+1: those three are group 1")
	main.formation_ctl._cancel()
	main.selected = d
	_key(KEY_2, true)
	check(main.groups.control_group(2) == [d], "Ctrl+2 on one troop: group 2")
	main.selected = null
	main.group = [d]
	main.selected = d
	_key(KEY_1, true, true)
	check(main.groups.control_group(1).size() == 4 and main.groups.control_group(2).is_empty() and d.control_group == 1, "Ctrl+Shift+1: he joins group 1 (and leaves group 2)")
	main.formation_ctl._cancel()
	_key(KEY_1, false, true)
	check(main.group.size() == 4 and main.group.has(d), "Shift+1 selects all of group 1")
	main.group = [d]
	main.selected = d
	main.group = []
	_key(KEY_1, false, false, true)
	check(main.groups.control_group(1).size() == 3 and d.control_group == 0, "Alt+1 takes him back out")
	main.formation_ctl._cancel()
	# A plain number key still hires.
	main.hud.show_tab("troops")
	var n0: int = main.battlefield.get_warriors().size()
	_key(KEY_1)
	check(main.placing_type != "" and main.battlefield.get_warriors().size() == n0, "a plain 1 still picks a troop to hire")
	main.placing_type = ""
	# Reserves sent in by picking the group twice quickly.
	main.orders.give_order("reserve", true, main.groups.control_group(1))
	main.formation_ctl._cancel()
	main.groups.pick_group(1)
	check(a.reserve, "picked once: still in reserve")
	main.groups.pick_group(1)
	check(not a.reserve and not b.reserve, "picked twice quickly: into battle")
	# Rally.
	main.groups.set_rally(1, Vector2(320, 450))
	main.groups.rally_group(1)
	var mid := Vector2.ZERO
	for w in main.groups.control_group(1):
		mid += w.post
	mid /= 3.0
	check(mid.distance_to(Vector2(320, 450)) < 40.0, "Rally: the group's posts go to its rally point (keeping their shape)")
	# The bar.
	main.hud.refresh(main)
	var btn: Button = main.hud.army.group_btns[1]
	check(btn.visible and "1 · 3" in btn.text and not main.hud.army.group_btns[2].visible, "the group bar shows group 1 (3 troops), not the empty group 2")
	a.take_damage(99999.0)
	main.hud.refresh(main)
	check("1 down" in btn.text and main.hud.army.group_bars[1].size.x < main.hud.army.GROUP_W - 7.0, "...and when one's downed, and its health")
	a.revived(1.0)
	# Kept in a record.
	var rec: Dictionary = main.rules._unit_record(b)
	b.queue_free()
	await process_frame
	var back = main.rules._make_unit(rec)
	check(back.control_group == 1 and main.groups.control_group(1).has(back), "a unit's control group is kept in its record")


# --- P ---

func _pause() -> void:
	await _fresh()
	var a = await _hire("archer", Vector2(320, 640))
	var g = _foe("goblin", Vector2(320, 420))
	main.wave_active = true
	main.spawn_queue = [["goblin", 1, -1]]
	main.spawn_timer = 0.5
	await _frames(30)
	_key(KEY_P)
	check(main.modes.paused, "P pauses")
	var gp: Vector2 = g.position
	var hp0: float = g.hp
	var queued: int = main.spawn_queue.size()
	await _frames(90)
	check(g.position == gp and g.hp == hp0, "...the enemy stands still and nothing hits it")
	check(main.spawn_queue.size() == queued, "...and no more come on")
	main.hud.refresh(main)
	check(main.hud.army.pause_banner.visible and main.hud.army.pause_btn.text == ">", "...the banner says so; the button goes on")
	main.selected = a
	var ap: Vector2 = a.position
	main.groups.order_move(Vector2(200, 640))
	await _frames(30)
	check(a.post.distance_to(Vector2(200, 640)) < 5.0 and a.position == ap, "an order given while paused waits (post %s, at %s)" % [a.post, a.position])
	main.hud.army.pause_btn.emit_signal("pressed")
	check(not main.modes.paused, "the button goes on again")
	await _frames(90)
	check(a.position.distance_to(ap) > 20.0, "...and the order's carried out")
	check(g.position != gp, "...and the enemy comes on")


# --- S ---

func _saved() -> void:
	await _fresh()
	var t := []
	for i in 4:
		t.append(await _hire("swordsman", Vector2(200 + i * 50, 600)))
	main.group = t.duplicate()
	main.groups.assign_group(3)
	var f = main.formation_ctl.make_formation(t, "wedge")
	check(main.formation_ctl.slot_for(t) == "group3", "a whole control group saves in its own slot")
	check(main.formation_ctl.save_formation(t, main.formation_ctl.slot_for(t)), "...saved")
	main.formation_ctl.leave_formation(t)
	check(main.formation_ctl.slot_for(t.slice(0, 2)) == "1", "part of a group: the shared slot")
	var g = main.formation_ctl.load_formation(t, "group3")
	check(g != null and g.slots.size() == 4, "group 3's formation comes back")
	check(main.formation_ctl.load_formation(t, "group5") == null, "...a group that's saved none: nothing")
