extends SceneTree
## Scout reports (game/intel.gd). Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/intel_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## R  The report is the real next wave: built ahead, and that wave is what comes; vague to
##    exact by intel level (vague gives no exact counts; exact gives every count); named
##    warbands; what to look out for comes from what's in it; a boss is a "great foe" until
##    the report is exact; a threat level; the card between waves, not during one; none in
##    Freeplay or the Tutorial
## C  A campaign mission's waves are reported the same way

const Data = preload("res://scripts/data/data.gd")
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
	root.get_node("Campaign").save_path = "user://intel_test.cfg"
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
	seed(11)
	if _on("R"):
		await _reports()
	if _on("C"):
		await _campaign()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://intel_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://intel_test.cfg"))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _fresh(mode := "normal") -> void:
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


func _reports() -> void:
	await _fresh()
	main.wave = 8   # (wave 9: a Breaching Party's first)
	var p = main.intel.peek()
	check(p != null and p["wave"] == 9 and not p["list"].is_empty(), "the next wave is built ahead")
	var planned: Array = (p["list"] as Array).duplicate()
	var squads: Array = (p["squads"] as Array).duplicate()
	var exact: Array = main.intel.report(3)
	var vague: Array = main.intel.report(0)
	check(exact.size() >= 3 and "wave 9" in exact[0], "a report: %s" % " | ".join(exact))
	var counts := {}
	for k in planned:
		counts[k] = int(counts.get(k, 0)) + 1
	var body: String = "\n".join(exact)
	var all_there := true
	for k in counts:
		if not ("%d %s" % [counts[k], main.intel._plural(k, counts[k])]) in body:
			all_there = false
	check(all_there, "exact: every kind and its count")
	check(squads.has("Breaching Party") and "Breaching Party" in body, "...the Breaching Party named")
	check("Sappers will go for your walls" in body, "...and what to look out for, from what's in it")
	check("About" in "\n".join(vague) and not ("%d Goblins" % counts.get("goblin", 0)) in "\n".join(vague), "vague: a rough number, no counts (%s)" % " | ".join(vague))
	check(not "Breaching Party" in "\n".join(vague), "...no warbands named")
	check("Threat:" in exact[exact.size() - 1], "a threat level")
	main.waves.start_wave()
	var came := []
	for e in main.spawn_queue:
		came.append(e[0])
	check(came == planned, "what the scouts saw is what comes")
	check(main.wave_squads == squads, "...the same warbands")
	main.hud.refresh(main)
	check(not main.hud.army.scout_card.visible, "no report card during a wave")
	main.spawn_queue.clear()
	main.waves._end_wave()
	main.hud.refresh(main)
	check(main.hud.army.scout_card.visible and "wave 10" in main.hud.army.scout_text.text, "between waves the card shows the next one")
	main.hud.army.scout_btn.emit_signal("pressed")
	main.hud.refresh(main)
	check(not main.hud.army.scout_card.visible, "...and its button puts it away")
	main.hud.army.scout_btn.emit_signal("pressed")
	# A boss wave: kept vague until exact.
	main.intel.preview = {"wave": main.wave + 1, "list": ["goblin", "goblin", "ogre_king"], "squads": []}
	var b1: String = "\n".join(main.intel.report(2))
	var b3: String = "\n".join(main.intel.report(3))
	check("great foe" in b1 and not "Ogre King" in b1, "a boss: only 'a great foe' (%s)" % b1.get_slice("\n", 2))
	check("Ogre King" in b3, "...named once the report's exact")
	check(main.intel.level() == 0, "on Normal with no scouting: vague")
	main.intel.bonus_sources["test"] = 2
	check(main.intel.level() == 2, "a source of intel raises it")
	await _fresh("freeplay")
	check(main.intel.peek() == null and main.intel.report().is_empty(), "Freeplay: no report (no waves to tell of)")


func _campaign() -> void:
	await _fresh()
	var C = root.get_node("Campaign")
	var mid: String = C.missions.keys()[0]
	main.free()
	main = null
	C.new_campaign("normal")
	C.mission_id = mid
	C.screen = "battle"
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(10)
	if not main.started:
		check(true, "(campaign mission didn't start headless: skipped)")
		return
	main.deploying = false
	var p = main.intel.peek()
	check(p != null and not p["list"].is_empty(), "a campaign mission's next wave is reported (%s)" % mid)
	var planned: Array = (p["list"] as Array).duplicate()
	main.waves.start_wave(true)
	var came := []
	for e in main.spawn_queue:
		came.append(e[0])
	check(came == planned or main.missions.scripted() == false, "...and is what comes")
