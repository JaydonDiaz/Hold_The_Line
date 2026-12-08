extends SceneTree
## Phase 3's integration (docs/expansion_roadmap.md, spec sections 11-14): the six new foes,
## the elites, the minibosses and the regional terrain brought into Classic, the campaign
## and the Sandbox. Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/integration_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## C  Classic's waves: none of the six before wave 14, then one new kind a wave to 19; each
##    kept to its cap; the new squads march together, from their own waves
## B  Classic's bosses: a miniboss leads wave 15 and every tenth after, in turn, in place of
##    that wave's Warlord (announced); the Ogre King's waves (20, 30... unbound from 50) stay
## E  Elites: how many a wave has (Classic from wave 10, by difficulty; the campaign by act,
##    none in acts 1 and 2); one modifier each in standard play, two only on Hard past the
##    final wave; never on a goblin, a champion or a boss; they come on as elites; none in
##    Freeplay's waves or the Tutorial
## M  The campaign: each region has its miniboss on a mission's last wave, at the mission's
##    own level (and no other region has it),
##    each of the six is met in its region with a word of warning, the first missions meet
##    none of them, and a mission's waves send them
## T  Regional terrain is live on the campaign's maps and in Classic on a campaign
##    battlefield; the meadow, Freeplay and the Tutorial have none; a mid-battle change of
##    field brings the new ground's own terrain
## X  The Sandbox's custom waves take the new foes, the minibosses and elites

const Data = preload("res://scripts/data/data.gd")
const ED = preload("res://scripts/data/elites_data.gd")
const TD = preload("res://scripts/data/terrain_data.gd")
const CD = preload("res://scripts/data/campaign_data.gd")
const Elites = preload("res://scripts/enemies/elites.gd")
const Maps = preload("res://scripts/campaign/maps.gd")
const SAVE := "user://integration_test.cfg"
const SIX := ["beast_handler", "burrower", "shadowstalker", "siege_crew", "oathbreaker", "runestone_golem"]
const MINIS := ["hollowfang", "iron_butcher", "mourning_hand", "pale_colossus", "forsaken_magister"]
var main
var W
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
	seed(11)
	W = load("res://scripts/main.gd").WavesCtl
	for s in ["C", "B", "E", "M", "T", "X"]:
		if _on(s):
			await call("_" + s.to_lower())
	if main != null:
		main.free()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _new_main() -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)


## A battle in `mode` ("normal", "hard", "freeplay"...), on Classic's `classic_map` if given.
func _fresh(mode := "normal", classic_map := "") -> void:
	await _new_main()
	main.hud.picking = true
	main.classic_map = classic_map
	main.setup.choose_mode(mode)
	await _frames(2)


## Straight into a campaign mission, its story skipped.
func _play(id: String) -> void:
	await _new_main()
	main.hud.hide_mode_select()
	main.missions.start_mission(id)
	await process_frame
	if main.hud.story != null:
		main.hud.story.skip()
	await _frames(2)


# --- C ---

func _c() -> void:
	await _fresh()
	var early := []
	for n in range(1, 14):
		for t in 4:
			early.append_array(main.waves._build_wave(n))
	check(not early.any(func(k): return k in SIX), "C  none of the six before wave 14")
	var firsts := SIX.map(func(k): return int(W.NEW_FOES[k]))
	var sorted := firsts.duplicate()
	sorted.sort()
	check(sorted == [14, 15, 16, 17, 18, 19], "C  ...then one new kind a wave, 14 to 19 (%s)" % str(firsts))
	var ok := true
	for k in SIX:
		var n: int = W.NEW_FOES[k]
		var before := 0
		var at := 0
		for t in 8:
			before += main.waves._build_wave(n - 1).count(k)
			at += main.waves._build_wave(n).count(k) + main.waves._build_wave(n + 1).count(k)
		if before > 0 and not Data.SQUADS.values().any(func(q): return int(q["from"]) < n and (q["kinds"] as Array).has(k)):
			ok = false
		if at == 0:
			ok = false
			print("   %s never came on waves %d-%d" % [k, n, n + 1])
	check(ok, "C  ...each joins the mix on its own wave, not before")
	var over := []
	for n in [19, 24, 29]:
		for t in 6:
			var list: Array = main.waves._build_wave(n)
			var sq_extra := {}
			for sq in main.wave_squads:
				for k in Data.SQUADS[sq]["kinds"]:
					sq_extra[k] = int(sq_extra.get(k, 0)) + 1
			for k in W.FOE_CAPS:
				if list.count(k) > int(W.FOE_CAPS[k]) + int(sq_extra.get(k, 0)):
					over.append("%s x%d on %d" % [k, list.count(k), n])
	check(over.is_empty(), "C  ...each of them kept to its cap a wave (%s)" % ", ".join(over))
	var big := 0
	for t in 6:
		big = maxi(big, main.waves._build_wave(19).size())
	check(big <= W.wave_size(19) + 8, "C  ...and the waves are no bigger for them (%d)" % big)
	# The new squads.
	var news := ["Beast Masters", "Undermining", "Siege Train", "Oathsworn Knives", "Runic Bulwark"]
	var bad := []
	for sq in news:
		var d: Dictionary = Data.SQUADS[sq]
		for k in d["kinds"]:
			if W.NEW_FOES.has(k) and int(W.NEW_FOES[k]) >= int(d["from"]):
				bad.append(sq)
		if not W.squads_for(int(d["from"])).has(sq) or W.squads_for(int(d["from"]) - 1).has(sq):
			bad.append(sq + " (from)")
	check(bad.is_empty(), "C  the new squads march from their own waves, after their kinds are known (%s)" % ", ".join(bad))
	var list: Array = main.waves._build_wave(16)
	var bm: Array = Data.SQUADS["Beast Masters"]["kinds"]
	var at2 := -1
	for i in list.size() - bm.size() + 1:
		if list.slice(i, i + bm.size()) == bm:
			at2 = i
	check(main.wave_squads.has("Beast Masters") and at2 >= 0, "C  ...a Beast Master's pack comes as one on wave 16")
	check(SIX.all(func(k): return W.FOE_HINTS.has(k)) and MINIS.all(func(k): return W.FOE_HINTS.has(k)), "C  every one of them has its card the first time it's seen")


# --- B ---

## How many of `kind` the last wave built has in its squads.
func _squad_count(kind: String) -> int:
	var n := 0
	for sq in main.wave_squads:
		n += (Data.SQUADS[sq]["kinds"] as Array).count(kind)
	return n


func _b() -> void:
	var rot := [15, 25, 35, 45, 55, 65].map(func(n): return W.miniboss_for(n))
	check(rot == ["hollowfang", "mourning_hand", "iron_butcher", "pale_colossus", "forsaken_magister", "hollowfang"],
			"B  a miniboss leads waves 15, 25, 35... in turn (%s)" % str(rot))
	check(range(1, 80).filter(func(n): return W.miniboss_for(n) != "").all(func(n): return n >= 15 and n % 10 == 5),
			"B  ...and no other waves (never with the Ogre King)")
	await _fresh()
	var w15: Array = main.waves._build_wave(15)
	var lords15 := w15.count("warlord") - _squad_count("warlord")
	var w10: Array = main.waves._build_wave(10)
	var w45: Array = main.waves._build_wave(45)
	var lords45 := w45.count("warlord") - _squad_count("warlord")
	check(w15.count("hollowfang") == 1 and lords15 == 0, "B  wave 15: the Hollowfang, in place of the Warlord (%d)" % lords15)
	check(w10.count("warlord") == 1 and not MINIS.any(func(k): return w10.has(k)), "B  wave 10 still has its Warlord")
	check(w45.count("pale_colossus") == 1 and lords45 == 2, "B  past the final wave, the miniboss takes one Warlord's place (wave 45: the Colossus and two)")
	check(not MINIS.any(func(k): return main.waves._build_wave(20).has(k) or main.waves._build_wave(30).has(k)), "B  the Ogre King's waves have no miniboss")
	main.wave = 14
	main.waves.start_wave(true)
	check(main.hud.message_label.text.contains("The Hollowfang"), "B  wave 15 announces it (%s)" % main.hud.message_label.text)
	check(main.spawn_queue.any(func(e): return e[0] == "hollowfang"), "B  ...and it's in the wave")
	main.spawn_queue.clear()
	var dues := {}
	for n in [19, 20, 25, 30, 50]:
		main.wave = n
		main.waves.boss_spawned = false
		dues[n] = main.waves._boss_due()
	check(dues == {19: false, 20: true, 25: false, 30: true, 50: true}, "B  the Ogre King still comes on 20 and every tenth wave after (%s)" % str(dues))
	main.waves._spawn_enemy("hollowfang", 15, Vector2(main.FIELD_W / 2.0, 120))
	await process_frame
	var hf = main.battlefield.get_enemies().filter(func(e): return e.kind == "hollowfang")[0]
	check(absf(hf.max_hp - Data.ENEMIES["hollowfang"]["hp"] * Data.level_growth(15, Data.HP_GROWTH, Data.LATE_HP_GROWTH)) < 1.0,
			"B  in Classic a miniboss has its full health (%.0f)" % hf.max_hp)
	hf.queue_free()
	main.wave = 50
	main.waves._spawn_boss()
	await process_frame
	check(main.battlefield.get_enemies().any(func(e): return e.kind == "ogre_unbound"), "B  ...unbound from wave 50")


# --- E ---

func _counts(diff: String, waves: Array) -> Array:
	main.difficulty = diff
	return waves.map(func(n): return main.waves.elite_count(n))


func _e() -> void:
	await _fresh()
	check(_counts("normal", [1, 9, 10, 14, 15, 20, 30]) == [0, 0, 1, 1, 2, 3, 5], "E  Classic: elites from wave 10, one more every five waves")
	check(_counts("easy", [10, 14, 15, 20]) == [0, 0, 1, 2], "E  ...one fewer on Easy")
	check(_counts("hard", [9, 10, 15]) == [0, 2, 3], "E  ...one more on Hard (and none before wave 10)")
	main.difficulty = "normal"
	var good := true
	var seen := 0
	for t in 20:
		var kinds: Array = main.waves._build_wave(15)
		var out: Array = main.waves._banded(kinds, 15, 15)
		var el: Array = out.filter(func(e): return not (e[3] as Array).is_empty())
		seen += el.size()
		for e in el:
			var d: Dictionary = Data.ENEMIES[e[0]]
			if (e[3] as Array).size() != 1 or e[0] == "goblin" or d.get("boss", false) or int(d.get("tier", 1)) > ED.MAX_TIER \
					or not Elites.compatible(e[0], d, e[3][0]):
				good = false
				print("   bad elite: %s" % str(e))
		if el.size() != 2:
			good = false
	check(good and seen == 40, "E  a wave's elites: as many as it's due, one modifier each, only on foes it suits (%d)" % seen)
	main.difficulty = "hard"
	var two := 0
	var most := 0
	for t in 10:
		var out: Array = main.waves._banded(main.waves._build_wave(25), 25, 25)
		for e in out:
			most = maxi(most, (e[3] as Array).size())
			if (e[3] as Array).size() == 2:
				two += 1
	check(most == 2 and two <= 10, "E  Hard, past the final wave: one elite a wave may carry two modifiers (%d of 10)" % two)
	main.difficulty = "hard"
	var out18: Array = main.waves._banded(main.waves._build_wave(18), 18, 18)
	check(out18.all(func(e): return (e[3] as Array).size() <= 1), "E  ...but not before it")
	main.difficulty = "normal"
	# They come on as elites.
	main.wave = 11
	main.waves.start_wave(true)
	var due: int = main.spawn_queue.filter(func(e): return not (e[3] as Array).is_empty()).size()
	main.spawn_interval = 0.02
	for i in 400:
		await process_frame
		if main.spawn_queue.is_empty():
			break
	await process_frame
	var came: int = main.battlefield.get_enemies().filter(func(e): return not e.elites.is_empty()).size()
	check(due == 1 and came == 1, "E  wave 12's elite comes on as one (due %d, came %d)" % [due, came])
	# Freeplay and the Tutorial: none.
	check(main.waves._banded(["orc", "troll"], 30).all(func(e): return (e[3] as Array).is_empty()), "E  a wave banded without its number (Freeplay's) has no elites")
	await _fresh("freeplay")
	check(main.waves.elite_count(30) == 0, "E  Freeplay: none")
	main.free()
	main = null
	await _fresh("tutorial")
	check(main.waves.elite_count(30) == 0, "E  the Tutorial: none")
	# The campaign, by act.
	await _play("mv_sanctuary")
	check(range(1, 10).all(func(n): return main.waves.elite_count(n) == 0), "E  the campaign's acts 1 and 2 (Mercy Vale): none")
	await _play("fm_vigil")
	main.difficulty = "normal"
	check(_counts("normal", [1, 2, 3, 4, 5, 7, 8]) == [0, 0, 1, 0, 1, 1, 0], "E  act 3 (Frostmarch): one on every other wave from the third")
	check(_counts("hard", [3, 4]) == [2, 0] and _counts("easy", [3, 5]) == [0, 0], "E  ...two on Hard, none on Easy")
	await _play("sp_relight")
	check(_counts("normal", [1, 2, 3, 4, 6, 9]) == [0, 1, 2, 1, 2, 2], "E  act 4 (the Spires): one a wave from the second, two on every third")
	main.difficulty = "hard"
	check(not main.waves.double_elite(30), "E  ...never two modifiers on one in the campaign")
	main.difficulty = "normal"


# --- M ---

func _m() -> void:
	var region_mission := {"greenwood": "gw_trail", "mercyvale": "mv_sanctuary", "deepdelve": "dd_entrance", "frostmarch": "fm_vigil", "spires": "sp_relight"}
	var bad := []
	for k in MINIS:
		var reg: String = Data.ENEMIES[k]["region"]
		var mid: String = region_mission[reg]
		var m: Dictionary = CD.MISSIONS[mid]
		var last: int = m["waves"]
		if not (m["extra"].get(last, []) as Array).has(k):
			bad.append(k + ": not on " + mid + "'s last wave")
		if not str(m["notes"].get(last, "")).contains(Data.ENEMIES[k]["name"]):
			bad.append(k + ": no warning")
		if float(m.get("thin", {}).get(last, 1.0)) >= 1.0:
			bad.append(k + ": its wave isn't thinned")
		for other in CD.MISSIONS:
			if str(CD.MISSIONS[other]).contains('"%s"' % k) and CD.MISSIONS[other]["territory"] != reg:
				bad.append(k + " in " + other)
	check(bad.is_empty(), "M  each region has its miniboss on a mission's last wave, announced, the wave thinned round it, and no other region has it (%s)" % ", ".join(bad))
	var met := {}
	for k in SIX:
		met[k] = []
		for id in CD.MISSIONS:
			if str(CD.MISSIONS[id]).contains('"%s"' % k):
				met[k].append(id)
	check(SIX.all(func(k): return not met[k].is_empty()), "M  each of the six is met in the campaign (%s)" % str(met))
	var acts := []
	for k in SIX:
		for id in met[k]:
			acts.append(int(CD.TERRITORIES[CD.MISSIONS[id]["territory"]]["act"]))
	check(acts.min() >= 2, "M  ...none in act 1")
	var per_act := {}
	for k in SIX:
		var a: int = 9
		for id in met[k]:
			a = mini(a, int(CD.TERRITORIES[CD.MISSIONS[id]["territory"]]["act"]))
		per_act[a] = int(per_act.get(a, 0)) + 1
	check(per_act.values().max() <= 3, "M  ...and they're spread over the acts, not all at once (%s)" % str(per_act))
	var unwarned := []
	for k in SIX:
		for id in met[k]:
			var m: Dictionary = CD.MISSIONS[id]
			var first := 99
			for n in m.get("extra", {}):
				if (m["extra"][n] as Array).has(k):
					first = mini(first, int(n))
			if first < 99 and first == _first_in(k, met[k]) and not m["notes"].has(first) and id == met[k][0]:
				unwarned.append(id + ":" + k)
	check(unwarned.is_empty(), "M  ...with a word of warning the first time (%s)" % ", ".join(unwarned))
	var early := ["ashwatch", "stonehollow", "stonehollow_workshops", "ashwatch_road", "gw_exodus", "mv_wounded"]
	check(early.all(func(id): return not (SIX + MINIS).any(func(k): return str(CD.MISSIONS[id]).contains('"%s"' % k))),
			"M  the first missions meet none of them")
	await _play("mv_sanctuary")
	var w6: Array = main.missions._mission_wave(6)
	var w4: Array = main.missions._mission_wave(4)
	check(w6.count("mourning_hand") == 1 and w4.count("oathbreaker") == 1, "M  the Last Sanctuary sends its Oathbreaker (wave 4) and the Mourning Hand (wave 6)")
	main.wave = 5
	main.waves.start_wave(true)
	check(main.spawn_queue.any(func(e): return e[0] == "mourning_hand") and main.hud.message_label.text.contains("Mourning Hand"),
			"M  ...announced as wave 6 comes (%s)" % main.hud.message_label.text.left(50))
	var mh: Array = main.spawn_queue.filter(func(e): return e[0] == "mourning_hand")
	var orc: Array = main.spawn_queue.filter(func(e): return e[0] != "mourning_hand")
	check(not mh.is_empty() and int(mh[0][1]) == main.missions.wave_level(1) and int(orc[0][1]) == main.missions.wave_level(6),
			"M  ...at the mission's own level (%d), not the level its waves have climbed to (%d)" % [main.missions.wave_level(1), main.missions.wave_level(6)])
	main.spawn_queue.clear()
	var lv: int = main.missions.wave_level(1)
	main.waves._spawn_enemy("mourning_hand", lv, Vector2(main.FIELD_W / 2.0, 120))
	await process_frame
	var hand = main.battlefield.get_enemies().filter(func(e): return e.kind == "mourning_hand")[0]
	var full: float = Data.ENEMIES["mourning_hand"]["hp"] * Data.level_growth(lv, Data.HP_GROWTH, Data.LATE_HP_GROWTH)
	check(absf(hand.max_hp - full * W.MINI_MISSION_HP) < 1.0 and hand.hp == hand.max_hp,
			"M  ...with %d%% of its health in a mission (%.0f of %.0f)" % [roundi(W.MINI_MISSION_HP * 100), hand.max_hp, full])


func _first_in(k: String, ids: Array) -> int:
	var m: Dictionary = CD.MISSIONS[ids[0]]
	var first := 99
	for n in m.get("extra", {}):
		if (m["extra"][n] as Array).has(k):
			first = mini(first, int(n))
	return first


# --- T ---

func _t() -> void:
	await _fresh()
	check(not main.terrain_open and not main.terrain.active(), "T  Classic on the open meadow: no regional terrain")
	await _fresh("normal", "ashwatch_ridge")
	check(main.map_id == "ashwatch_ridge" and main.terrain.active(), "T  Classic on Ashwatch Ridge: its terrain is live")
	await _fresh("freeplay")
	check(not main.terrain.active(), "T  Freeplay: none (its Sandbox's Battlefield turns it on)")
	main.free()
	main = null
	await _fresh("tutorial")
	check(not main.terrain.active(), "T  the Tutorial: none")
	var on := []
	var off := []
	for id in ["ashwatch", "gw_watchfires", "mv_sanctuary", "dd_entrance", "mo_gate", "fc_council"]:
		await _play(id)
		var want := TD.FIELDS.has(CD.MISSIONS[id]["map"])
		if main.terrain.active() != want:
			off.append(id)
		elif want:
			on.append(id)
	check(off.is_empty() and on.size() >= 5, "T  the campaign's missions have their maps' terrain live (%s; wrong: %s)" % [", ".join(on), ", ".join(off)])
	await _play("fm_vigil")
	check(not main.terrain.active(), "T  ...and a map with none has none (the Frozen Lake)")
	main.rules.change_field("ashwatch_ridge")
	check(main.terrain.active() and main.terrain.map_id == "ashwatch_ridge", "T  a change of field brings the new ground's terrain")
	main.rules.change_field("frostmarch_lake")
	check(not main.terrain.active(), "T  ...or none")


# --- X ---

func _x() -> void:
	await _fresh("freeplay")
	main.custom.path = ""
	main.custom.set_config({"entries": [{"kind": "siege_crew", "count": 2, "level": 8, "elite": "berserk"},
			{"kind": "hollowfang", "count": 1, "level": 5}, {"kind": "runestone_golem", "count": 1, "level": 5, "elite": "commander"}]})
	var kinds: Array = main.custom.entries.map(func(e): return e["kind"])
	check(kinds == ["siege_crew", "hollowfang", "runestone_golem"], "X  custom waves take the new foes and the minibosses (%s)" % str(kinds))
	check(main.custom.send() == 4, "X  ...and send them")
	check(main.custom.queue.filter(func(q): return (q[5] as Array).has("commander")).size() == 1, "X  ...elites too")
