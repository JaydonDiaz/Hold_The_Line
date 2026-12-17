extends SceneTree
## The generated trials beside the ten challenges (scripts/mission/challenges.gd): Boss Rush,
## the Daily Siege and Draft. Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/trials_test.gd
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## B  Boss Rush: a boss (or a flier of the Warlord's rank) in every one of its ten waves, the
##    Ogre King in the last; played and recorded like a challenge.
## D  The Daily Siege: the same siege for the same date, another for another date; a rule,
##    foes and two bosses from the date; scored (a hundred a wave held, more for a win), the
##    best score kept for the day.
## S  The Daily Siege's result to share: its day, rule, waves, score and link; the end
##    screen's button copies it, and no other battle's has one. The wave that broke the
##    line isn't counted as held.
## R  Draft: five rounds of three offers, none offered twice, a work in round four; the
##    battle allows only what was drafted; a draft id that isn't one is nothing.
## M  The menu: Boss Rush, the Daily Siege and Draft on the Challenges' second page; Draft
##    goes round by round to the battle's own page; the ten's count and achievements are
##    only theirs.

var main
var fails := 0
var checks := 0
const CH = preload("res://scripts/mission/challenges.gd")
const Data = preload("res://scripts/data/data.gd")
const RECORDS := "user://trials_test_records.cfg"


func check(ok: bool, what: String) -> void:
	checks += 1
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	root.get_node("Campaign").save_path = "user://trials_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RECORDS))
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	_b()
	_d()
	_r()
	await _m()
	await _play()
	if main != null:
		main.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RECORDS))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


# --- B ---

func _b() -> void:
	var m := CH.mission("boss_rush")
	check(m.get("challenge", "") == "boss_rush" and int(m["waves"]) == 10, "B  Boss Rush is a ten-wave challenge mission")
	var every := true
	for w in range(1, 11):
		var ex: Array = m["extra"].get(w, [])
		every = every and ex.any(func(k): return Data.ENEMIES[k].get("boss", false) or int(Data.ENEMIES[k]["tier"]) >= 5)
	check(every, "B  ...a boss in every wave")
	check((m["extra"][10] as Array).has("ogre_king"), "B  ...the Ogre King last")
	check(CH.rules_text("boss_rush").contains("A boss every wave"), "B  ...and its page says so")


# --- D ---

func _d() -> void:
	var a := CH.get_def("daily-20261214")
	var a2 := CH.get_def("daily-20261214")
	check(not a.is_empty() and a == a2, "D  the same date, the same siege")
	var differ := false
	for day in range(15, 22):
		if CH.get_def("daily-202612%02d" % day) != a:
			differ = true
	check(differ, "D  another date, another siege")
	check(a.get("scored", false) and a["daily"] == "2026-12-14" and (a["extra"] as Dictionary).size() == 3, "D  scored, its date on it, two bosses and a troll pair")
	var known := true
	for w in a["pool"]:
		known = known and (a["pool"][w] as Array).all(func(k): return Data.ENEMIES.has(k))
	for w in a["extra"]:
		known = known and (a["extra"][w] as Array).all(func(k): return Data.ENEMIES.has(k))
	check(known, "D  ...every foe in it is a real one")
	check(CH.daily_id("2026-12-14") == "daily-20261214" and CH.get_def(CH.daily_id()).size() > 0, "D  today's id from the clock")
	check(CH.get_def("daily-2026").is_empty() and CH.get_def("daily-abcdefgh").is_empty(), "D  a bad date is nothing")
	check(CH.score(5, false, 0.0, 300.0, 2) == 450, "D  the score: 100 a wave held, less 25 a troop lost (%d)" % CH.score(5, false, 0.0, 300.0, 2))
	check(CH.score(12, true, 1.0, 600.0, 0) == 1200 + 500 + 300 + 100, "D  ...a win: 500 more, the castle's share and quickness (%d)" % CH.score(12, true, 1.0, 600.0, 0))


# --- R ---

func _r() -> void:
	var picked := []
	var ok := true
	var work_round := false
	for r in range(1, CH.DRAFT_ROUNDS + 1):
		var offers: Array = CH.draft_offers(4242, r, picked)
		ok = ok and offers.size() == 3 and offers.all(func(k): return not picked.has(k))
		if r == CH.DRAFT_WORK_ROUND:
			work_round = offers.all(func(k): return CH.DRAFT_WORKS.has(k))
		picked.append(offers[0])
	check(ok, "R  five rounds of three, none offered once drafted (%s)" % ", ".join(picked))
	check(work_round, "R  ...round four offers works")
	check(CH.draft_offers(4242, 1, []) == CH.draft_offers(4242, 1, []), "R  ...the same draft offers the same")
	var id := "draft-4242-" + ".".join(picked)
	var d := CH.get_def(id)
	var troops := picked.filter(func(k): return CH.DRAFT_TROOPS.has(k))
	check(d["rules"]["only"] == troops and d["rules"]["builds"] == picked.filter(func(k): return CH.DRAFT_WORKS.has(k)), "R  the battle allows only the drafted troops and works")
	check(CH.get_def("draft-4242-dragon").is_empty() and CH.get_def("draft-x-archer").is_empty() and CH.get_def("draft-4242-").is_empty(), "R  a draft that isn't one is nothing")


# --- M ---

func _m() -> void:
	main = load("res://main.tscn").instantiate()
	main.records_path = RECORDS
	root.add_child(main)
	await _frames(3)
	var hud = main.hud
	await create_timer(0.8).timeout
	hud._show_cards("challenges2")
	await create_timer(1.0).timeout
	var names: Array = hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)
	check(names.slice(4) == ["Boss Rush", "Daily Siege", "Draft", "Back"], "M  the second page: Boss Rush, the Daily Siege, Draft (%s)" % ", ".join(names))
	hud._show_cards("draft:777")
	await create_timer(0.6).timeout
	var key := ""
	for r in CH.DRAFT_ROUNDS:
		names = hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)
		check(names.size() == 4 and names[3] == "Back" and hud.mode_sub.text.contains("round %d of %d" % [r + 1, CH.DRAFT_ROUNDS]), "M  draft round %d: three offers and Back (%s)" % [r + 1, ", ".join(names)])
		hud.mode_cards[0].pressed.emit()
		await create_timer(0.6).timeout
	check(hud.mode_sub.text.begins_with("Draft") and (hud.mode_cards[0].get_child(0) as Label).text == "Begin", "M  ...then the battle's page: %s" % hud.mode_sub.text.split("\n")[0])
	var names2: Array = hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)
	check(names2.has("Redraft"), "M  ...with Redraft")
	hud._show_cards("chd:" + CH.daily_id())
	await create_timer(0.6).timeout
	check(hud.mode_sub.text.begins_with("Daily Siege") and (hud.mode_cards[0].get_child(0) as Label).text == "Begin", "M  the Daily Siege's page")


func _play() -> void:
	var hud = main.hud
	hud._show_cards("chd:boss_rush")
	await create_timer(0.6).timeout
	hud.mode_cards[0].pressed.emit()
	await create_timer(2.5).timeout
	check(main.started and main.challenge != null and main.challenge.id == "boss_rush" and main.battle_id == "ch:boss_rush", "M  Begin starts Boss Rush")
	# A won Boss Rush: its record kept, but not one of the ten.
	main.wave = 10
	var line: String = main.challenge.finish(true)
	var cfg := ConfigFile.new()
	cfg.load(RECORDS)
	check(int(CH.record(cfg, "boss_rush").get("wins", 0)) == 1 and CH.won_count(cfg) == 0, "M  its win kept (%s), the ten's count still 0" % line)
	check(not main.achieve.has("challenger") if main.achieve.has_method("has") else true, "M  ...and no Challenger achievement for it")
	# A Daily Siege's score, and the day's best.
	main.challenge.def = CH.get_def(CH.daily_id())
	main.challenge.id = CH.daily_id()
	main.challenge.rules = main.challenge.def["rules"]
	main.wave = 7
	var l1: String = main.challenge.finish(false)
	var l2: String = main.challenge.finish(false)
	cfg.load(RECORDS)
	var rec: Dictionary = CH.record(cfg, CH.daily_id())
	check(l1.begins_with("Score ") and int(rec.get("best_score", -1)) == main.challenge.last_score and l2.contains("today's best"), "M  the Daily Siege: \"%s\", then \"%s\"" % [l1, l2])
	check(main.challenge.summary(false).contains("Score"), "M  ...its end screen gives the score")
	await _share()


# --- S ---

func _share() -> void:
	var def: Dictionary = main.challenge.def
	var Share = load("res://scripts/ui/share.gd")
	var lost: String = Share.text(def, 4, false, 375, 0)
	check(lost.contains(def["daily"]) and lost.contains(def["rule"]) and lost.contains("4 of 12") and lost.contains("Score 375") and lost.contains("itch.io"), "S  a lost siege's lines: day, rule, waves, score, link")
	check(lost.count("🟩") == 4 and lost.count("🟥") == 1 and lost.count("⬛") == 7, "S  ...a square a wave: 4 held, 1 lost, 7 not reached")
	var won: String = Share.text(def, 12, true, 2100, 3)
	check(won.count("🟩") == 12 and not won.contains("🟥") and won.contains("Gold"), "S  a won one: all twelve, and its medal")
	var mine: String = main.challenge.share_text(false)
	check(mine.contains("Score %d" % main.challenge.last_score), "S  the battle's own score is the one shared")
	var buttons := func() -> Array: return main.hud.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Copy result"))
	main.hud.show_battle_end(false, "Daily Siege", "", "", "battle:x:normal", 6, "Play again", mine)
	await _frames(2)
	var found: Array = buttons.call()
	check(found.size() == 1, "S  its end screen has the button")
	var windowed := DisplayServer.get_name() != "headless"
	var before := DisplayServer.clipboard_get() if windowed else ""
	found[0].pressed.emit()
	await _frames(1)
	check(found[0].text.begins_with("Copied"), "S  ...pressed, it says it's copied")
	if windowed:
		DisplayServer.clipboard_set(before)   # (the player's own clipboard, as it was)
	main.hud.get_children().filter(func(c): return c is ColorRect).map(func(c): c.queue_free())
	main.wave = 5
	main.wave_active = true
	main.modes._finish(false)
	await _frames(2)
	check(main.waves.waves_survived() == 4 and main.challenge.share_text(false).contains("4 of 12") and main.challenge.summary(false).contains("4 of 12"), "S  broken in wave 5: four held, in the score, the summary and the share")
	main.hud.get_children().filter(func(c): return c is ColorRect).map(func(c): c.queue_free())
	await _frames(2)
	main.challenge.def = CH.get_def("boss_rush")
	var rush: String = main.challenge.share_text(true)
	check(rush.contains("Boss Rush") and rush.contains("Held all 10 waves") and not rush.contains("Score") and rush.contains("itch.io"), "S  Boss Rush, unscored, shares its waves and medal")
	main.hud.show_battle_end(true, "Boss Rush", "", "", "battle:x:normal", 10, "Play again", "")
	await _frames(2)
	check(buttons.call().is_empty(), "S  an end with nothing to share has no button")
