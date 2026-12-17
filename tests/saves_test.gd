extends SceneTree
## Battles kept to come back to (scripts/game/saves.gd). Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/saves_test.gd
## R  Round trip: every kind of battle (Classic on the meadow and on a campaign field, each
##    Battle Mode, story battles with bells, contracts and ice, a challenge, the Daily Siege)
##    played a while, written down, opened in a fresh scene: it stands as it did, and goes on.
## A  An army with all its trimmings: upgrades, walls, a Tower's crew, formations, groups,
##    orders, gateways, the downed, graves, records, the castle's upgrades.
## F  The files: saved by itself as waves start and end, kept apart, only the latest few,
##    gone once the battle's over; broken and later-version files left out; not in Freeplay,
##    the Tutorial or the campaign.
## M  The menus: Continue and the Daily Siege over the main menu's cards, the list, a
##    battle's page, deleting one; Save and leave.
## S  What's shared: Classic's and a Battle Mode's lines, and the button on their ends.

const Data = preload("res://scripts/data/data.gd")
const Saves = preload("res://scripts/game/saves.gd")
const Scenarios = preload("res://scripts/mission/scenarios.gd")
const CH = preload("res://scripts/mission/challenges.gd")
const Barricade = preload("res://scripts/troops/barricade.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
const DIR := "user://saves_test"

var checks := 0
var fails := 0
var main


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL ", what)


func _initialize() -> void:
	root.get_node("Campaign").save_path = "user://saves_test.cfg"
	root.get_node("Campaign").started_once = true
	Saves.dir = DIR
	_wipe()
	seed(11)
	_run.call_deferred()


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(f))


func frames(n: int) -> void:
	for i in n:
		await process_frame


func fresh() -> void:
	if main != null:
		main.queue_free()
		await frames(2)
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await frames(2)


func play(key: String) -> void:
	await fresh()
	main.hud.hide_mode_select()
	main.missions._on_mode_chosen(key)
	await frames(2)


func hire(kind: String, at: Vector2, tiers := [0, 0, 0, 0]):
	var w := Warrior.new()
	w.setup(kind, Data.WARRIORS[kind], main, main.paths.open_spot(at))
	w.tiers = tiers.duplicate()
	w._apply_upgrades()
	w.hp = w.max_hp
	w.position = w.post
	main.warrior_layer.add_child(w)
	main.battlefield.warriors_changed()
	return w


func _run() -> void:
	await _round_trips()
	await _army()
	await _files()
	await _menus()
	await _sharing()
	_wipe()
	print("saves_test: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


# --- R ---

## Where two snapshots differ ("" if nowhere that matters), by path.
func differ(a, b, at := "") -> String:
	if (a is float or a is int) and (b is float or b is int):
		return "" if absf(float(a) - float(b)) < 0.02 * maxf(1.0, absf(float(a))) else "%s: %s / %s" % [at, a, b]
	if typeof(a) != typeof(b):
		return "%s: %s / %s" % [at, a, b]
	if a is Vector2:
		return "" if a.distance_to(b) < 1.0 else "%s: %s / %s" % [at, a, b]
	if a is Rect2:
		return "" if a.position.distance_to(b.position) < 1.0 else "%s: %s / %s" % [at, a, b]
	if a is Dictionary:
		for k in a:
			if k in IGNORE:
				continue
			if not b.has(k):
				return "%s.%s: missing" % [at, k]
			var d := differ(a[k], b[k], "%s.%s" % [at, k])
			if d != "":
				return d
		return ""
	if a is Array:
		if a.size() != b.size():
			return "%s: %d / %d of them" % [at, a.size(), b.size()]
		for i in a.size():
			var d := differ(a[i], b[i], "%s[%d]" % [at, i])
			if d != "":
				return d
		return ""
	return "" if a == b else "%s: %s / %s" % [at, a, b]

const IGNORE := ["road_len", "auto_timer", "_last", "castle_hp", "contested", "dice"]


func _round_trips() -> void:
	var keys := ["normal", "hard|quarry_road", "easy|" + _map_with_ice()]
	for id in Scenarios.SCENARIOS:
		keys.append("battle:%s:normal" % id)
	keys.append("battle:ch:%s:normal" % CH.daily_id("2026-12-17"))
	keys.append("battle:ch:boss_rush:normal")
	for m in Scenarios.CD.MISSIONS:
		var mis: Dictionary = Scenarios.CD.MISSIONS[m]
		if Scenarios.STORY_TYPES.has(mis.get("type", "castle")) and (mis.has("bells") or mis.has("contract") or mis.has("mercs") or mis.has("night") or mis.has("weather")):
			keys.append("battle:story:%s:normal" % m)
	for key in keys:
		await play(key)
		main.gold += 500
		for i in 5:
			hire(["swordsman", "archer", "mage", "pikeman", "healer"][i], Vector2(180 + i * 70, 560), [2, 1, 0, 0])
		main.auto_play = true
		main.auto_timer = 0.1
		await frames(60 * 24)
		if main.game_over:
			check(false, "R  %s: over before it could be kept" % key)
			continue
		var before: Dictionary = main.saves.snapshot()
		check(main.saves.save(), "R  %s: kept" % key)
		var run: String = main.saves.id
		await fresh()
		main.hud.hide_mode_select()
		main.missions._on_mode_chosen("resume:" + run)
		check(main.started and main.saves.id == run, "R  %s: opened again" % key)
		if not main.started:
			continue
		var after: Dictionary = main.saves.snapshot()
		var d := differ(before, after)
		check(d == "", "R  %s: stands as it did (%s)" % [key, d])
		check(main.wave > 0 and main.modes.paused == true, "R  %s: wave %d, waiting for the word" % [key, main.wave])
		var t0: int = main.battlefield.get_enemies().size()
		await frames(30)
		check(main.battlefield.get_enemies().size() == t0 and not main.game_over, "R  %s: ...nothing moves till then" % key)
		main.modes.set_paused(false)
		var w: int = main.wave
		main.castle_hp = main.castle_max
		for i in 60 * 40:
			await process_frame
			if i % 60 == 0:
				for e in main.battlefield.get_enemies().duplicate():
					e.take_damage(1e9)
				for o in main.rules.objectives():
					if o.kind != "civilian" and not o.dead:
						o.hp = o.max_hp
			if main.wave > w or main.game_over:
				break
		check(main.wave > w or main.rules.holds_waves() or main.game_over and main.victory, "R  %s: goes on to the next wave" % key)
		main.saves.forget()


func _map_with_ice() -> String:
	var Maps = load("res://scripts/campaign/maps.gd")
	for id in Maps.MAPS:
		for t in Maps.get_map(id).get("terrain", []):
			if t["kind"] == "thin_ice":
				return id
	return ""


# --- A ---

func _army() -> void:
	await play("normal")
	main.gold = 777
	main.wave = 12
	main.powers.owned["fireball"] = true
	main.powers.cooldown["fireball"] = 9.0
	main.powers.tiers[0] = 2
	main.powers.tiers[1] = 2
	main.powers._post_guards()
	main.castle_max = 700.0
	main.castle_hp = 320.0
	var knight = hire("swordsman", Vector2(200, 420), [3, 1, 0, 0])
	knight.soldier.name = "Test Knight"
	main.service._earn(knight, "damage", 4000.0)
	knight.soldier.add("kills", 31.0)
	knight.move_mode = "guard"
	knight.guard_area = Rect2(150, 380, 120, 90)
	knight.call_help = false
	knight.hp = knight.max_hp * 0.4
	var healer = hire("healer", Vector2(240, 520))
	healer.wards = [knight]
	healer.anchor = knight
	healer.anchor_off = Vector2(10, 40)
	var tower = hire("tower", Vector2(420, 480), [1, 0, 0, 0])
	var archer = hire("archer", Vector2(420, 480), [0, 2, 0, 0])
	archer.enter_tower(tower)
	var ga = hire("gateway", Vector2(120, 600))
	var gb = hire("gateway", Vector2(540, 600))
	var ruin = hire("cannon", Vector2(330, 600), [1, 1, 0, 0])
	ruin._break(true)
	var down = hire("mage", Vector2(300, 460), [1, 0, 0, 0])
	down.take_damage(1e9)
	var line := []
	for i in 3:
		line.append(hire("pikeman", Vector2(260 + i * 60, 360)))
	main.formation_ctl.make_formation(line, "shield_wall")
	main.groups.rejoin(line[0], 3)
	main.groups.rejoin(line[1], 3)
	var wall := Barricade.new()
	wall.half = Vector2(60, 0)
	wall.setup("barricade", Data.WARRIORS["barricade"], main, Vector2(320, 300))
	wall.tiers = [0, 2, 0, 0]
	wall._apply_upgrades()
	wall.hp = wall.max_hp * 0.5
	wall.spent = 90
	wall.position = wall.post
	main.wall_layer.add_child(wall)
	main.battlefield.walls_changed()
	var gone = hire("archer", Vector2(90, 330), [2, 0, 0, 0])
	main.battlefield.add_grave(gone)
	gone.queue_free()
	await frames(30)
	main.battlefield.warriors_changed()
	var stood: Dictionary = main.saves.snapshot()
	check(main.saves.save(), "A  an army kept")
	var run: String = main.saves.id
	var down_left: float = down.down_timer
	var was_hp := roundi(knight.hp)
	var rank: int = knight.soldier.rank
	await fresh()
	check(main.saves.resume(run), "A  ...opened again")
	var d := differ(stood, main.saves.snapshot())
	check(d == "", "A  ...as it stood (%s)" % d)
	await frames(2)
	var ws: Array = main.battlefield.get_warriors()
	var find := func(kind: String) -> Array: return ws.filter(func(w): return w.kind == kind)
	check(main.gold == 777 and main.wave == 12 and is_equal_approx(main.castle_hp, 320.0) and is_equal_approx(main.castle_max, 700.0), "A  gold, wave, castle")
	check(main.powers.owned.has("fireball") and main.powers.tiers[0] == 2 and main.powers.guards.size() > 0, "A  the castle's upgrades, its guards on the wall")
	check(ws.size() == 11, "A  everyone's there (%d)" % ws.size())
	var k = find.call("swordsman")[0]
	check(k.tiers == [3, 1, 0, 0] and k.soldier.name == "Test Knight" and k.soldier.rank == rank and int(k.soldier.battle["kills"]) == 31 and absi(roundi(k.hp) - was_hp) <= 2,
			"A  the Knight: upgrades, name, rank %d, kills, health %d/%d" % [k.soldier.rank, roundi(k.hp), was_hp])
	check(k.move_mode == "guard" and k.guard_area.position.distance_to(Vector2(150, 380)) < 2.0 and not k.call_help, "A  ...and his orders")
	var h = find.call("healer")[0]
	check(h.wards == [k] and h.anchor == k, "A  the Healer still keeps with him")
	var a = find.call("archer")[0]
	check(a.garrison == find.call("tower")[0] and find.call("tower")[0].crew_in == a, "A  the Archer's up in the Tower")
	check(find.call("cannon")[0].broken, "A  the ruined Cannoneer's still a ruin")
	var m = find.call("mage")[0]
	check(not m.is_active() and absf(m.down_timer - down_left) < 1.0, "A  the downed Mage has as long as she had")
	check(main.gateways.linked(find.call("gateway")[0]) == find.call("gateway")[1], "A  the gateways are linked")
	check(main.formation_ctl.formations.size() == 1 and main.formation_ctl.formations[0].layout == "shield_wall" and main.formation_ctl.formations[0].members().size() == 3, "A  the Shield Wall")
	check(main.groups.control_group(3).size() == 2, "A  control group 3")
	var b: Array = main.battlefield.get_barricades()
	check(b.size() == 1 and b[0].tiers == [0, 2, 0, 0] and absf(b[0].length() - 120.0) < 1.0 and absf(b[0].hp / b[0].max_hp - 0.5) < 0.01, "A  the wall")
	check(main.battlefield.get_graves().size() == 1 and main.battlefield.get_graves()[0].tiers == [2, 0, 0, 0], "A  the grave")
	check(not main.modes.paused, "A  between waves there's nothing to wait for: no pause")
	main.saves.forget()


# --- F ---

func _files() -> void:
	_wipe()
	await play("normal")
	check(not main.saves.save() and Saves.list().is_empty(), "F  nothing done yet: nothing to keep")
	hire("swordsman", Vector2(320, 500), [3, 3, 0, 0])
	main.waves.start_wave()
	await frames(3)
	check(Saves.list().size() == 1 and int(Saves.list()[0]["wave"]) == 1, "F  kept by itself as a wave starts")
	var size0: int = Saves.list().size()
	var at: float = Saves.list()[0]["at"]
	await create_timer(1.1).timeout
	main.saves._left = 0.01
	await frames(3)
	check(float(Saves.list()[0]["at"]) > at and Saves.list().size() == size0, "F  ...and as it goes on, in the same file")
	for i in 60 * 60:
		await process_frame
		if i % 30 == 0:
			for e in main.battlefield.get_enemies().duplicate():
				e.take_damage(1e9)
		if not main.wave_active:
			break
	await frames(3)
	check(int(Saves.list()[0]["held"]) == 1, "F  ...and as it ends")
	var first: String = main.saves.id
	await play("battle:hill_fort:hard")
	main.wave = 3
	check(main.saves.save() and main.saves.id != first and Saves.list().size() == 2, "F  another battle has a file of its own")
	check(Saves.list()[0]["name"] == "The Hill Fort" and Saves.list()[1]["name"] == "Classic", "F  the latest first: %s" % [Saves.list().map(func(h): return h["name"])])
	main.modes._finish(false)
	await frames(2)
	check(Saves.list().size() == 1 and Saves.list()[0]["id"] == first, "F  a battle that's over is gone; the other isn't")
	main.saves.save()
	check(Saves.list().size() == 1, "F  ...and isn't kept again")
	# Broken and later files.
	var f := FileAccess.open(DIR.path_join("broken.battle"), FileAccess.WRITE)
	f.store_string("not a battle at all, just some words of no use to anyone")
	f.close()
	var whole := FileAccess.get_file_as_bytes(DIR.path_join(first + ".battle"))
	f = FileAccess.open(DIR.path_join("cut.battle"), FileAccess.WRITE)
	f.store_buffer(whole.slice(0, whole.size() - 200))
	f.close()
	f = FileAccess.open(DIR.path_join("later.battle"), FileAccess.WRITE)
	f.store_var({"v": Saves.VERSION + 1, "key": "normal", "at": 1.0})
	f.close()
	var ids: Array = Saves.list().map(func(h): return h["id"])
	check(not ids.has("broken") and not ids.has("later"), "F  a broken file and a later version's are left out")
	await fresh()
	check(not main.saves.resume("cut") and not main.started, "F  one cut short isn't opened")
	check(not main.saves.resume("nothing"), "F  nor one that isn't there")
	_wipe()
	# The latest few.
	await play("normal")
	main.wave = 2
	for i in Saves.KEEP + 3:
		main.saves.id = "1000_%04d" % i
		main.saves.save()
		OS.delay_msec(3)
	check(Saves.list().size() == Saves.KEEP, "F  only the latest %d stay (%d)" % [Saves.KEEP, Saves.list().size()])
	check(Saves.list()[0]["id"] == "1000_%04d" % (Saves.KEEP + 2), "F  ...the latest first")
	_wipe()
	for key in ["freeplay", "tutorial"]:
		await play(key)
		main.wave = 2
		check(not main.saves.save(), "F  not in %s" % key)
	# The web page's own copy of the battle it was closed on.
	await play("battle:ch:%s:normal" % CH.daily_id("2026-12-17"))
	main.wave = 3
	main.saves.save()
	var kept: String = main.saves.id
	check(Saves.list()[0]["grade"] == CH.grade(CH.daily_id("2026-12-17")), "F  a challenge's card gives its own grade (%s)" % Saves.list()[0]["grade"])
	OS.delay_msec(5)
	var early: String = Saves.carried(kept)
	main.wave = 4
	main.saves.save()
	var late: String = Saves.carried(kept)
	check(not Saves.take_back(early) and int(Saves.list()[0]["wave"]) == 4, "F  the page's copy is left when the file's newer")
	Saves.remove(kept)
	check(Saves.take_back(early) and Saves.take_back(late) and Saves.list().size() == 1 and int(Saves.list()[0]["wave"]) == 4, "F  ...and taken when it's the newer")
	check(not Saves.take_back(late.left(300)) and not Saves.take_back("../x|aaaa") and not Saves.take_back("nonsense") and Saves.list().size() == 1, "F  ...and a broken one isn't")
	_wipe()
	# Put away: saved on the spot.
	await play("normal")
	main.wave = 4
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(Saves.list().size() == 1, "F  saved as the game's put away")


# --- M ---

func names() -> Array:
	return main.hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)


func banners() -> Array:
	return main.hud.mode_banners.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion()).map(func(b): return (b.get_child(0) as Label).text)


func _menus() -> void:
	_wipe()
	await fresh()
	main.hud._show_cards("top")
	check(banners() == ["Daily Siege"] and names().size() == 8, "M  nothing kept: the Daily Siege over the eight cards (%s)" % [banners()])
	main.hud.mode_banners[0].pressed.emit()
	await frames(2)
	check(names() == ["Begin", "Back"] and main.hud.mode_sub.text.begins_with("Daily Siege") and banners().is_empty(), "M  ...opens its page")
	main.hud.mode_cards[1].pressed.emit()
	await frames(2)
	check(names().has("Campaign"), "M  ...and Back goes to the main menu")
	await play("hard")
	main.wave = 23
	main.saves.save()
	main.hud.show_menu_confirm()
	var said: Array = main.hud.menu_dim.find_children("*", "Button", true, false).map(func(b): return b.text)
	check(said.has("Save and leave"), "M  the Menu button: Save and leave (%s)" % [said])
	paused = false
	await fresh()
	main.hud._show_cards("top")
	check(banners() == ["Continue", "Daily Siege"], "M  Continue, once there's a battle to come back to")
	main.hud.mode_banners[0].pressed.emit()
	await frames(2)
	check(names() == ["Continue", "Delete", "Back"] and (main.hud.mode_cards[0].get_child(2) as Label).text.contains("Wave 23"), "M  ...the only one: its page (%s)" % [names()])
	await play("battle:old_fort:easy")
	main.wave = 5
	main.saves.save()
	await fresh()
	main.hud._show_cards("top")
	main.hud.mode_banners[0].pressed.emit()
	await frames(2)
	check(names() == ["The Old Fort", "Classic", "Back"], "M  two of them: the list, the latest first (%s)" % [names()])
	main.hud.mode_cards[1].pressed.emit()
	await frames(2)
	main.hud.mode_cards[1].pressed.emit()
	await frames(2)
	check(names() == ["Delete", "Keep It"], "M  Delete asks first")
	main.hud.mode_cards[0].pressed.emit()
	await frames(2)
	check(Saves.list().size() == 1 and names() == ["The Old Fort", "Back"], "M  ...and it's gone")
	main.hud.mode_cards[0].pressed.emit()
	await frames(2)
	main.hud.mode_cards[0].pressed.emit()
	await create_timer(2.5).timeout
	check(main.started and main.battle_id == "old_fort" and main.wave == 5, "M  Continue opens it, at wave %d" % main.wave)
	# The cards and the wide buttons keep clear of one another, on a desktop and a phone.
	for phone in [false, true]:
		await fresh()
		main.hud.layout(640, 1386.0 if phone else 1040.0, phone)
		main.hud.mode_screen.queue_free()
		main.hud.show_mode_select()
		await create_timer(1.6).timeout
		var low := 0.0
		for b in main.hud.mode_banners:
			low = maxf(low, b.position.y + b.size.y)
		var high := INF
		for c in main.hud.mode_cards:
			high = minf(high, c.position.y)
		check(low > 0.0 and low <= high, "M  %s: the wide buttons end at %d, the cards start at %d" % ["phone" if phone else "desktop", low, high])
	_wipe()


# --- S ---

func _sharing() -> void:
	var Share = load("res://scripts/ui/share.gd")
	var t: String = Share.run_text("Classic", "Hard", 37, true)
	check(t.contains("Classic (Hard)") and t.contains("37 waves") and t.contains("my best") and t.contains("itch.io"), "S  a run's lines: %s" % t.replace("\n", " / "))
	check(not Share.run_text("Classic", "Hard", 3, false).contains("my best"), "S  ...no best when it isn't")
	var shown := func() -> int: return main.hud.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Copy result")).size()
	for key in ["normal", "battle:hill_fort:normal", "battle:ch:boss_rush:normal"]:
		await play(key)
		main.wave = 6
		main.modes._finish(false)
		await frames(2)
		check(shown.call() == 1, "S  %s: its end has the button" % key)
	await play("normal")
	main.modes._finish(false)
	await frames(2)
	check(shown.call() == 0, "S  no waves held: nothing to share")
