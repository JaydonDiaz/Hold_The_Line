extends SceneTree
## Challenge mode (docs/expansion_roadmap.md Phase 5, spec section 20): ten challenges, their
## restrictions enforced in play, their records and medals. Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/challenges_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## D  The ten: each a mission of known foes, with rules said plainly, a grade and a look
## A  What may be hired, built and used: The Last Ten's count, Steel and Blood's blades,
##    Arcane Supremacy's magic, No Stone Left Standing's bare field (and why, when not)
## G  A Poor Man's War's thin purse; Against the Giants' elites; Hold Until Dawn's pace
## U  Unbreakable: the first troop downed loses it, kept in the record as a try
## H  The Endless Hunt: every foe goes for the nearest troop, wherever it stands
## W  United We Stand: no win without all eight factions; with them, a medal, the record,
##    the achievements
## C  Everything else untouched: Classic and a Battle Modes scenario have no challenge
## M  The menus: Challenges in the Battle Modes, two pages of challenges, a challenge's
##    rules and record, and Begin starting it
## P  The Last Ten played a while for real: ten troops and no more

const Data = preload("res://scripts/data/data.gd")
const CH = preload("res://scripts/mission/challenges.gd")
const Scenarios = preload("res://scripts/mission/scenarios.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
const AD = preload("res://scripts/data/achievements_data.gd")
const SAVE := "user://challenges_test.cfg"
const RECORDS := "user://challenges_test_records.cfg"
const RULE_KEYS := ["max_troops", "no_downs", "only", "abilities", "builds", "no_build", "gold", "hunt", "united"]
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
	seed(5)
	_clear()
	for s in ["D", "A", "G", "U", "H", "W", "C", "M", "P"]:
		if _on(s):
			await call("_" + s.to_lower())
	if main != null:
		main.free()
	_clear()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _clear() -> void:
	for f in [SAVE, RECORDS]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


## A fresh game started with mode key `key` ("battle:ch:<id>:normal", "normal"...).
func _game(key: String) -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = RECORDS
	root.add_child(main)
	await _frames(3)
	main.missions._on_mode_chosen(key)
	await _frames(3)
	if main.hud.story != null:
		main.hud.story.skip()
	await _frames(2)


func _challenge(id: String) -> void:
	await _game("battle:ch:%s:normal" % id)


## Hires `kind` at p the way a click does (gold topped up first).
func _hire(kind: String, p: Vector2) -> bool:
	var before: int = main.battlefield.get_warriors().size()
	main.gold = 99999
	main.placing_type = kind
	main.hiring.hire_at(main.paths.open_spot(p))
	main.placing_type = ""
	return main.battlefield.get_warriors().size() > before


func _kill_all() -> void:
	for e in main.battlefield.get_enemies():
		e.take_damage(1e9, false)
	main.spawn_queue.clear()


# --- D ---

func _d() -> void:
	check(CH.CHALLENGES.size() == 10, "ten challenges (%d)" % CH.CHALLENGES.size())
	var names := {}
	for id in CH.CHALLENGES:
		var c: Dictionary = CH.CHALLENGES[id]
		names[c["name"]] = true
		var m: Dictionary = Scenarios.get_scenario("ch:" + id)
		check(m.get("challenge", "") == id and m["type"] == "castle" and not m.get("endless", false) and int(m["waves"]) > 0,
				"%s: a castle battle of %d waves to survive, not endless" % [id, int(m.get("waves", 0))])
		var kinds := []
		for key in ["pool", "extra"]:
			for w in m.get(key, {}):
				kinds += m[key][w]
		check(kinds.all(func(k): return Data.ENEMIES.has(k)) and (m["pool"] as Dictionary).has(1), "%s: known foes from wave 1" % id)
		check((c["rules"] as Dictionary).keys().all(func(k): return RULE_KEYS.has(k)), "%s: only rules challenge.gd enforces" % id)
		for k in c["rules"].get("only", []) + c["rules"].get("builds", []):
			check(Data.WARRIORS.has(k), "%s: %s is a real troop or work" % [id, k])
		for a in c["rules"].get("abilities", []):
			check(Data.ABILITIES.has(a), "%s: %s is a real ability" % [id, a])
		check(c["desc"] != "" and CH.rules_text(id).count("\n") >= 1 and CH.grade(id) != "" and Data.DIFFICULTIES.has(c["difficulty"]),
				"%s: a description, its rules said plainly, a grade (%s)" % [id, CH.grade(id)])
	check(names.size() == 10 and names.has("The Last Ten") and names.has("Hold Until Dawn"), "each with a name of its own, as in the spec")
	check(AD.LIST.has("challenger") and AD.LIST.has("trials"), "two achievements for them")
	var all := []
	for f in CH.FACTION_KINDS:
		all += CH.FACTION_KINDS[f]
	check(CH.FACTION_KINDS.size() == 8 and all.all(func(k): return Data.WARRIORS.has(k)), "United We Stand knows what each of the eight factions brings")


# --- A ---

func _a() -> void:
	await _challenge("last_ten")
	check(main.challenge != null and main.challenge.id == "last_ten", "a challenge battle has its challenge")
	var hired := 0
	for i in 12:
		if _hire(["swordsman", "archer"][i % 2], Vector2(140 + (i % 6) * 70, 520 + (i / 6) * 60)):
			hired += 1
	check(hired == 10 and main.challenge.troops_hired() == 10, "The Last Ten: ten hired, the eleventh refused (%d)" % hired)
	check(not main.missions.allowed("pikeman") and "10" in main.missions.lock_note("pikeman"), "...and the hire bar says why (%s)" % main.missions.lock_note("pikeman"))
	check(main.missions.allowed("barricade") and main.missions.allowed("cannon"), "...walls and works don't count as troops")
	check(main.challenge.status() == "Troops 10/10", "...the count shown under the wave counter (%s)" % main.challenge.status())

	await _challenge("steel_blood")
	var ok := true
	for k in ["swordsman", "pikeman", "martial", "assassin", "barricade", "ability:horn"]:
		ok = ok and main.missions.allowed(k)
	check(ok, "Steel and Blood: blades, walls and the horn")
	ok = true
	for k in ["archer", "mage", "healer", "frost", "cannon", "tower", "ability:fireball", "ability:arrows"]:
		ok = ok and not main.missions.allowed(k)
	check(ok, "...no bows, spells, healers or engines")
	check(not _hire("archer", Vector2(320, 520)) and _hire("martial", Vector2(320, 520)), "...an Archer can't be placed; a Martial Artist can")
	check(main.missions.lock_note("mage").contains("Steel and Blood"), "...and a locked one says which challenge (%s)" % main.missions.lock_note("mage"))

	await _challenge("arcane")
	ok = true
	for k in ["mage", "frost", "alchemist", "healer", "bard", "obelisk", "ability:fireball", "ability:heal"]:
		ok = ok and main.missions.allowed(k)
	for k in ["swordsman", "archer", "tower", "cannon", "ability:arrows"]:
		ok = ok and not main.missions.allowed(k)
	check(ok, "Arcane Supremacy: magic only, the Obelisk its one work")

	await _challenge("no_stone")
	ok = true
	for k in ["barricade", "tower", "cannon", "ballista", "obelisk", "medbay", "mine"]:
		ok = ok and not main.missions.allowed(k)
	check(ok and main.missions.allowed("archer") and main.missions.allowed("ability:fireball"), "No Stone Left Standing: nothing built, every troop and ability")
	check(not _hire("tower", Vector2(320, 520)), "...a Tower can't be placed")


# --- G ---

func _g() -> void:
	await _challenge("poor")
	check(is_equal_approx(main.waves.gold_share(), 0.4), "A Poor Man's War pays 40%% of kill and wave gold (%.2f)" % main.waves.gold_share())
	main.waves.start_wave(true)
	await _frames(30)
	var e = main.battlefield.get_enemies()[0] if not main.battlefield.get_enemies().is_empty() else null
	if e != null:
		var before: int = main.gold
		var full: int = e.bounty
		e.take_damage(1e9, false)
		await _frames(2)
		check(main.gold - before <= ceili(full * 0.4) + 1 and main.gold > before, "...a kill pays its share (%d of %d)" % [main.gold - before, full])
	await _challenge("giants")
	check(main.waves.elite_count(1) >= 1 and main.waves.elite_count(8) >= 4, "Against the Giants: elites from the first wave (%d, %d by the last)" % [main.waves.elite_count(1), main.waves.elite_count(8)])
	await _challenge("dawn")
	check(main.forced_auto and main.waves.pace_window() <= 8.0, "Hold Until Dawn: the waves come by themselves, 8s apart (%.0f)" % main.waves.pace_window())


# --- U ---

func _u() -> void:
	await _challenge("unbreakable")
	_hire("swordsman", Vector2(320, 540))
	_hire("healer", Vector2(320, 600))
	main.waves.start_wave(true)
	await _frames(10)
	var w = main.battlefield.get_warriors().filter(func(x): return x.kind == "swordsman")[0]
	w.take_damage(1e9)
	await _frames(5)
	check(main.game_over and not main.victory, "Unbreakable: one troop downed and it's lost")
	check(main.modes._summary(false).contains("downed"), "...the end screen says why (%s)" % main.modes._summary(false))
	var cfg := ConfigFile.new()
	cfg.load(RECORDS)
	var rec: Dictionary = CH.record(cfg, "unbreakable")
	check(int(rec.get("tries", 0)) == 1 and int(rec.get("medal", 0)) == 0, "...kept as a try, with no medal (%s)" % str(rec))


# --- H ---

func _h() -> void:
	await _challenge("hunt")
	var far = null
	_hire("archer", Vector2(60, 640))
	far = main.battlefield.get_warriors()[0]
	main.waves.start_wave(true)
	await _frames(240)
	var foes: Array = main.battlefield.get_enemies()
	check(not foes.is_empty() and foes.all(func(e): return e.hunter), "The Endless Hunt: every foe is a hunter")
	var after := 0
	for i in 120:
		await process_frame
	after = main.battlefield.get_enemies().filter(func(e): return e.aggro == far).size()
	check(after > 0, "...going for the lone Archer off in the corner (%d of %d)" % [after, main.battlefield.get_enemies().size()])
	await _game("normal")
	main.waves.start_wave(true)
	await _frames(60)
	check(main.battlefield.get_enemies().all(func(e): return not e.hunter), "...and in Classic no foe hunts")


# --- W ---

func _w() -> void:
	await _challenge("united")
	_hire("archer", Vector2(200, 540))
	_hire("mage", Vector2(260, 540))
	check(main.challenge.status() == "Factions 2/8", "United We Stand: the factions fielded counted (%s)" % main.challenge.status())
	main.wave = 10
	main.modes._finish(true)
	check(main.game_over and not main.victory and main.modes._summary(false).contains("2 of the 8"), "...a win with two of eight isn't one (%s)" % main.modes._summary(false))
	await _challenge("united")
	var x := 60
	for k in ["tower", "archer", "cannon", "healer", "frost", "bard", "martial", "mage"]:
		_hire(k, Vector2(x, 560))
		x += 66
	check(main.challenge.fielded.size() == 8, "...all eight fielded (%s)" % str(main.challenge.fielded.keys()))
	main.wave = 10
	main.castle_hp = main.castle_max
	main.modes._finish(true)
	check(main.game_over and main.victory, "...and then the win stands")
	var cfg := ConfigFile.new()
	cfg.load(RECORDS)
	var rec: Dictionary = CH.record(cfg, "united")
	check(int(rec.get("medal", 0)) == 3 and int(rec.get("tries", 0)) == 2 and int(rec.get("wins", 0)) == 1 and rec.has("best_time"),
			"...Gold (nothing lost, the castle whole), two tries, one win, a best time (%s)" % str(rec))
	check(main.achieve.has("challenger"), "...and the first challenge won earns Up to the Challenge")
	check(main.achieve.path == "", "...(in a test the player's own achievements are left alone)")


# --- C ---

func _c() -> void:
	await _game("normal")
	check(main.challenge == null and is_equal_approx(main.waves.gold_share(), 1.0) and main.missions.allowed("archer"), "Classic: no challenge, full gold, every troop")
	await _game("battle:three_towers:normal")
	check(main.challenge == null and main.missions.allowed("tower"), "a Battle Modes scenario: no challenge either")


# --- M ---

func _m() -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = RECORDS
	root.add_child(main)
	await _frames(3)
	var hud = main.hud
	await create_timer(0.8).timeout
	hud._show_cards("battle")
	var first: Button = hud.mode_cards[0]
	check((first.get_child(0) as Label).text == "Challenges" and (first.get_child(2) as Label).text.contains("Won: 1/10"),
			"the Battle Modes open with Challenges, and how many are won (%s)" % (first.get_child(2) as Label).text.replace("\n", " / "))
	hud._show_cards("challenges")
	await create_timer(1.0).timeout
	var names: Array = hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)
	check(names.size() == 8 and names[0] == "The Last Ten" and names[6] == "More" and names[7] == "Back", "page 1: six challenges, More, Back (%s)" % ", ".join(names))
	var low := true
	for c in hud.mode_cards:
		low = low and c.position.y >= 630.0 and c.position.x >= 0.0 and c.position.x + c.size.x <= 640.0
	check(low, "...along the bottom, clear of the castle")
	hud._show_cards("challenges2")
	await create_timer(1.0).timeout
	names = hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)
	check(names.size() == 8 and names[3] == "Hold Until Dawn" and names.slice(4) == ["Boss Rush", "Daily Siege", "Draft", "Back"],
			"page 2: the other four, Boss Rush, the Daily Siege, Draft and Back (%s)" % ", ".join(names))
	var united: String = (hud.mode_cards[2].get_child(2) as Label).text
	check(names[2] == "United We Stand" and united.contains("Gold medal"), "...United We Stand's card shows its medal (%s)" % united.replace("\n", " / "))
	hud._show_cards("chd:steel_blood")
	await create_timer(1.0).timeout
	check(hud.mode_sub.text.contains("Steel and Blood") and hud.mode_sub.text.contains("Knight") and hud.mode_sub.text.contains("No emplacements"),
			"a challenge's page: its rules said plainly (%s)" % hud.mode_sub.text.replace("\n", " / "))
	check((hud.mode_cards[0].get_child(0) as Label).text == "Begin" and (hud.mode_cards[0].get_child(2) as Label).text.contains("Not tried"),
			"...Begin, with its record so far")
	hud.mode_cards[0].pressed.emit()
	await create_timer(2.5).timeout
	check(main.started and main.challenge != null and main.challenge.id == "steel_blood" and main.battle_id == "ch:steel_blood",
			"...and Begin starts it")


# --- P ---

func _p() -> void:
	await _challenge("last_ten")
	for i in 10:
		_hire(["swordsman", "pikeman", "archer", "archer", "healer"][i % 5], Vector2(120 + (i % 5) * 100, 520 + (i / 5) * 60))
	main.waves.start_wave(true)
	Engine.time_scale = 3.0
	var frames := 0
	while frames < 60 * 80 and not main.game_over and main.wave < 3:
		await process_frame
		frames += 1
		if not main.wave_active and not main.game_over:
			main.waves.start_wave(true)
	Engine.time_scale = 1.0
	check(main.wave >= 3 or main.game_over, "The Last Ten: the waves come (wave %d)" % main.wave)
	check(main.challenge.troops_hired() == 10 and not main.missions.allowed("swordsman"), "...still ten hired, no more allowed")
	print("     last_ten after %ds: wave %d, castle %d, %s" % [frames / 60, main.wave, main.castle_hp, main.challenge.status()])
