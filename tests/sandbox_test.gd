extends SceneTree
## Freeplay's sandbox and the achievements. Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/sandbox_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## W  Custom waves: entries sent in order, so many, at their level, from where they're set,
##    as a warband; a blizzard; saved and loaded (junk in a saved one dropped)
## T  Test controls: promote the selection, revive and heal all, hold foes still; the panel
## H  Achievements: earned once from events and from a battle's end, told in the corner,
##    listed on the Medals board; tests never touch the player's own file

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
	root.get_node("Campaign").save_path = "user://sandbox_test.cfg"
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
	seed(17)
	if _on("W"):
		await _waves()
	if _on("T"):
		await _tests()
	if _on("H"):
		await _achievements()
	if main != null:
		main.free()
	for f in ["user://sandbox_test.cfg", "user://sandbox_test_waves.cfg", "user://sandbox_test_ach.cfg"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _fresh(mode := "freeplay") -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode(mode)
	main.gold = 99999
	main.deploying = false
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


func _waves() -> void:
	await _fresh()
	check(main.custom.path == "" and main.achieve.path == "" and main.presets.path == "", "in a test the player's own files are never touched")
	var c = main.custom
	c.path = "user://sandbox_test_waves.cfg"
	c.entries = [{"kind": "orc", "count": 3, "level": 12, "at": "left"}, {"kind": "wolf", "count": 2, "level": 3, "at": "right"}]
	c.interval = 0.2
	check(c.send() == 5, "a custom wave of five sent")
	await _frames(70)
	var es: Array = main.battlefield.get_enemies()
	check(es.size() == 5, "...all five on the field, a fifth of a second apart (%d)" % es.size())
	var orcs := es.filter(func(e): return e.kind == "orc")
	var wolves := es.filter(func(e): return e.kind == "wolf")
	check(orcs.size() == 3 and wolves.size() == 2, "...three Orcs, two Wolves")
	check(orcs.all(func(e): return e.position.x < main.FIELD_W * 0.4) and wolves.all(func(e): return e.position.x > main.FIELD_W * 0.6), "...from the left and the right")
	check(orcs[0].max_hp > wolves[0].max_hp * 2.0, "...at their own levels")
	main.modes.clear_enemies()
	c.entries = [{"kind": "goblin", "count": 4, "level": 1, "at": "top"}]
	c.warband = true
	c.blizzard = true
	c.send()
	await _frames(60)
	check(not main.bands.is_empty() or main.battlefield.get_enemies().any(func(e): return e.band != null), "as a warband: they form up together")
	check(not main.hazards.blizzard.is_empty(), "...with a blizzard")
	c.save("2")
	c.entries = []
	c.warband = false
	check(c.load_slot("2") and c.entries.size() == 1 and c.warband and c.blizzard, "saved in slot 2 and loaded back")
	var cf := ConfigFile.new()
	cf.load(c.path)
	cf.set_value("waves", "3", {"entries": [{"kind": "dragon", "count": 9}, {"kind": "orc", "count": 999, "at": "moon"}], "interval": -4})
	cf.save(c.path)
	check(c.load_slot("3") and c.entries.size() == 1 and c.entries[0]["count"] == c.MAX_COUNT and c.entries[0]["at"] == "top" and c.interval >= 0.1, "a saved wave with junk in it: the junk dropped or put right")
	check(not c.load_slot("1"), "an empty slot: nothing loaded")


func _tests() -> void:
	await _fresh()
	var k = await _hire("swordsman", Vector2(300, 600))
	main.selected = k
	main.custom.promote(main.groups.selection(), 4)
	check(k.soldier.rank == 4 and not k.legend.is_empty(), "promote the selected: Legendary, with its passive")
	k.take_damage(99999.0)
	main.custom.restore_all()
	check(k.down_timer <= 0.0 and k.hp == k.max_hp, "revive and heal all")
	main.custom.set_hold_still(true)
	main.waves._spawn_enemy("orc", 5, Vector2(300, 100))
	await _frames(30)
	var o = main.battlefield.get_enemies()[0]
	var p: Vector2 = o.position
	await _frames(60)
	check(o.position.distance_to(p) < 2.0, "hold foes still: they stand")
	main.custom.set_hold_still(false)
	await _frames(60)
	check(o.position.distance_to(p) > 5.0, "...and let go, they come on")
	main.hud.refresh(main)
	check(main.hud.army.sandbox_btn.visible, "Freeplay has a Sandbox button")
	main.hud.army.sandbox_btn.emit_signal("pressed")
	check(main.hud.army.sandbox.box != null and main.hud.army.sandbox.rows.get_child_count() >= 1, "...the panel, with a row for each entry")
	main.hud.army.sandbox_btn.emit_signal("pressed")
	await _fresh("normal")
	main.hud.refresh(main)
	check(not main.hud.army.sandbox_btn.visible, "no Sandbox outside Freeplay")


func _achievements() -> void:
	await _fresh("normal")
	var A = main.achieve
	A.path = "user://sandbox_test_ach.cfg"
	var k = await _hire("swordsman", Vector2(300, 600))
	main.custom.promote([k], 4)
	main.service._earn(k, "kill", 1.0)
	A._promoted({"rank": 4})
	check(A.has("legend"), "a soldier rises to Legendary: Living Legend")
	check(main.notices.lines.any(func(l): return l["kind"] == "achievement"), "...told in the corner")
	check(not A.grant("legend"), "...earned once only")
	main.events.emit("boss_down", {"kind": "ogre_king"})
	check(A.has("kingslayer"), "the Ogre King beaten: Kingslayer")
	for i in 5:
		var w = await _hire("bard", Vector2(150 + i * 60, 680))
	main.wave = 6
	main.events.emit("battle_over", {"won": true})
	check(A.has("chorus") and A.has("none_lost") and A.has("flawless"), "a won battle with five Bards and none lost or downed: Full Chorus, Nobody Left Behind, Untouched")
	check(not A.has("wave20") and not A.has("steel"), "...but not what wasn't done")
	var A2 = load("res://scripts/game/achievements.gd").new(main)
	A2.set_path("user://sandbox_test_ach.cfg")
	check(A2.has("legend") and A2.has("chorus"), "kept in the file, read back")
	main.hud.army.show_medals(main)
	check("Living Legend" in main.hud.army.medals_text and "* Living" in main.hud.army.medals_text, "the Medals board lists them")
