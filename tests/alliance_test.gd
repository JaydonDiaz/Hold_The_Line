extends SceneTree
## Phase 4, strengthening the alliance (docs/expansion_roadmap.md, spec sections 15-18).
## Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/alliance_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## O  Operations: their battles are sound; they open with their territory; each one won
##    changes the battle it prepares (and only that one), skipping them changes nothing
## R  Reinforcements: one per faction, campaign only, from the factions in the Line; uses,
##    cooldowns, only in a wave; troops are existing kinds, posted only on good ground,
##    temporary (leave on time, at the wave's end or when downed) and never lost for good;
##    each call's own effect
## C  Champions: who they are and when they come; one a battle; tougher, their own ability
##    (no upgrade paths), never sold; downed, carried back and sent out again, never lost;
##    the campaign keeps their record
## H  The Hall of Remembrance and save version 5: the fallen and deeds recorded at a battle's
##    end and saved; a version-4 save still loads (with an empty Hall); odd records dropped;
##    the Hall opens from the Ledger with its words; the united ending speaks of it

const Data = preload("res://scripts/data/data.gd")
const CD = preload("res://scripts/data/campaign_data.gd")
const AD = preload("res://scripts/data/alliance_data.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
const SAVE := "user://alliance_test.cfg"
var main
var C
var fails := 0
var checks := 0
var only := ""


func check(ok: bool, what: String) -> void:
	checks += 1
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	C = root.get_node("Campaign")
	C.save_path = SAVE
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
	for s in ["O", "R", "C", "H"]:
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


func _fresh(mode := "normal") -> void:
	await _new_main()
	main.hud.picking = true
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


## A campaign far enough on: every territory in `ts` secured, its people in the Line.
func _campaign(ts: Array, allies := []) -> void:
	C.reset()
	C.difficulty = "normal"
	for t in ts:
		for m in CD.TERRITORIES[t]["missions"]:
			C.completed.append(m)
		var f: String = CD.TERRITORIES[t]["faction"]
		if f != "" and not C.allies.has(f):
			C.allies.append(f)
	for f in allies:
		if not C.allies.has(f):
			C.allies.append(f)


func _kinds(m: Dictionary) -> Array:
	var out := []
	for key in ["pool", "extra"]:
		for w in m.get(key, {}):
			out += m[key][w]
	return out


func _squads(m: Dictionary) -> Array:
	var out := []
	for w in m.get("squads", {}):
		out += m["squads"][w]
	return out


# --- O ---

func _o() -> void:
	# Their battles are sound missions, each in the territory of the battle it prepares.
	for op in AD.OPERATIONS:
		var m: Dictionary = CD.MISSIONS.get(op, {})
		var target: String = AD.OPERATIONS[op]["for"]
		check(not m.is_empty() and m.get("operation", false), "%s is an operation's battle" % op)
		check(CD.MISSIONS.has(target) and CD.MISSIONS[target]["territory"] == m["territory"]
				and (CD.TERRITORIES[m["territory"]].get("operations", []) as Array).has(op),
				"%s is listed in the territory of %s" % [op, target])
		check(not (CD.TERRITORIES[m["territory"]]["missions"] as Array).has(op), "%s never counts toward securing the territory" % op)
		check(_kinds(m).all(func(k): return Data.ENEMIES.has(k)) and (m["pool"] as Dictionary).has(1), "%s sends known foes from wave 1" % op)
		check((m.get("extra", {}) as Dictionary).keys().all(func(w): return int(w) >= 1 and int(w) <= int(m["waves"])), "%s's extras fall in its waves" % op)
		check(_squads(m).all(func(q): return Data.SQUADS.has(q)), "%s's squads exist" % op)
		for key in ["intro", "outro"]:
			check(CD.STORY.has(m.get(key, "")), "%s has its %s" % [op, key])

	# They open with their territory, and not before.
	_campaign(["ashwatch", "stonehollow"])
	check(not C.requirements_met("sable") and C.operations("sable").is_empty(), "no operations before Sable Crossing opens")
	_campaign(["ashwatch", "stonehollow", "greenwood", "mercyvale"])
	check(C.requirements_met("sable") and C.operations("sable").size() == AD.OPERATIONS.size(), "all three operations open with Sable Crossing")
	check(C.secured("sable") == false, "operations open: Sable Crossing still not secured")

	# Skipping them all leaves the battle as it always was.
	var base: Dictionary = CD.MISSIONS["sable_crossing"]
	var same := AD.with_operations(base, "sable_crossing", [])
	same.erase("ops_done")
	same.erase("op_intel")
	check(same == base, "no operations won: Sable Crossing unchanged")
	check(AD.with_operations(base, "another_battle", AD.OPERATIONS.keys())["ops_done"].is_empty(), "operations change only the battle they prepare")
	# Each one won, its effect.
	var all := AD.with_operations(base, "sable_crossing", AD.OPERATIONS.keys())
	check(not _kinds(all).has("sapper") and not _squads(all).has("Breaching Party"), "Siege Camp destroyed: no Sappers or Breaching Parties")
	check(int(all["gold"]) == int(base.get("gold", Data.START_GOLD)) + 150, "Supply Depot captured: 150 more gold")
	check(int(all["op_intel"]) == 2, "Scouts rescued: two intel levels")
	check((all["pool"][1] as Array).size() > 0, "the first wave still sends foes")
	check(base == CD.MISSIONS["sable_crossing"] and _kinds(CD.MISSIONS["sable_crossing"]) == _kinds(base), "the data itself is never changed")

	# In battle: the operations won apply to the real battle.
	_campaign(["ashwatch", "stonehollow", "greenwood", "mercyvale"])
	C.completed += ["op_depot", "op_scouts"]
	check(C.ops_won_for("sable_crossing").size() == 2, "the campaign knows which operations were won")
	await _play("sable_crossing")
	check(main.gold == int(base.get("gold", Data.START_GOLD)) + 150, "Sable Crossing starts with the depot's gold (%d)" % main.gold)
	check(int(main.intel.bonus_sources.get("operations", 0)) == 2, "and the scouts' fuller reports")
	check(_kinds(main.mission).has("sapper") == _kinds(base).has("sapper"), "the Siege Camp wasn't won: its Sappers still come")
	# All three won: the Siege Camp's Sappers never come, wave 4 included (its only new kind).
	C.completed += ["op_siege_camp"]
	await _play("sable_crossing")
	var sappers := 0
	for i in 4:
		main.waves.start_wave(true)
		await _frames(20)
		sappers += main.battlefield.get_enemies().filter(func(e): return e.kind == "sapper").size()
		sappers += main.spawn_queue.filter(func(q): return q is Array and q[0] == "sapper").size()
	check(main.wave == 4 and sappers == 0, "the Siege Camp burned: four waves at Sable Crossing, no Sappers (wave %d)" % main.wave)
	# Each operation's own battle plays.
	for op in AD.OPERATIONS:
		await _play(op)
		check(C.mission_id == op and main.mission.get("operation", false), "%s starts" % op)
		main.waves.start_wave(true)
		await _frames(30)
		check(main.wave == 1 and not main.game_over, "%s's first wave marches" % op)
	# Classic has none of it.
	await _fresh("normal")
	check(main.mission.is_empty(), "Classic: no mission, no operations")


# --- R ---

func _r() -> void:
	# One per faction, each a different faction, using existing troop kinds.
	var factions := {}
	for k in AD.REINFORCEMENTS:
		var d: Dictionary = AD.REINFORCEMENTS[k]
		factions[d["faction"]] = true
		check(CD.FACTIONS.has(d["faction"]), "%s answers for a real faction" % k)
		check(int(d["uses"]) >= 1 and float(d["cooldown"]) > 0.0 and d.has("desc"), "%s has uses, a cooldown and words" % k)
		for row in d.get("troops", []):
			check(Data.WARRIORS.has(row[0]) and (row[2] as Array).size() == 4, "%s brings existing %s" % [k, row[0]])
	check(factions.size() == 8 and AD.REINFORCEMENTS.size() == 8, "eight reinforcements, one per faction")

	# Classic, Freeplay and the Tutorial: none.
	await _fresh("normal")
	check(main.alliance.available().is_empty(), "Classic: no reinforcements")
	var deep_spots: Array = main.alliance.spots_near(Vector2(main.FIELD_W / 2.0, 60.0), 3, true)
	check(deep_spots.size() == 3 and deep_spots.all(func(q): return q.y < main.DEPLOY_TOP), "on open ground, From the Shadows' spots can be behind enemy lines")
	check(main.alliance.spots_near(Vector2(main.FIELD_W / 2.0, 60.0), 3, false).all(func(q): return q.y >= main.DEPLOY_TOP), "other calls stay behind the deploy line")
	await _fresh("freeplay")
	check(main.alliance.available().is_empty(), "Freeplay: no reinforcements")

	# The campaign: those of the factions in the Line.
	_campaign(["ashwatch", "stonehollow"])
	await _play(CD.TERRITORIES["stonehollow"]["missions"][0])
	check(main.alliance.available() == ["fortify"], "only Stonehollow in the Line: only its call (%s)" % [main.alliance.available()])
	_campaign(["ashwatch", "stonehollow", "greenwood", "mercyvale"], CD.FACTIONS.keys())
	await _play("op_depot")   # (a castle battle on the open meadow)
	var al = main.alliance
	check(al.available().size() == 8, "all eight peoples joined: all eight calls")
	check(al.problem("shadows") == "Only during a wave", "calls wait for a wave")
	al.trigger("shadows")
	check(al.aiming == "", "before a wave, pressing does nothing")
	main.waves.start_wave(true)
	await _frames(5)
	check(al.problem("shadows") == "", "in a wave, it can be called")

	# From the Shadows: behind enemy lines, on good ground, temporary.
	var deep := Vector2(main.FIELD_W / 2.0, 70.0)
	al.trigger("shadows")
	check(al.aiming == "shadows", "a targeted call waits for a click")
	al.aim_click(deep)
	var shadows: Array = al.called.filter(func(w): return w.kind == "assassin")
	check(shadows.size() == 3, "three Assassins answer (%d)" % shadows.size())
	check(shadows.any(func(w): return w.post.y < main.DEPLOY_TOP) or main.paths.has_terrain(), "posted beyond the deploy line, behind enemy lines (where troops can reach)")
	check(shadows.all(func(w): return main.hiring.ground_problem(w.post) == "" and w.post.y >= al.TOP_ANYWHERE), "every one on ground troops can stand on")
	check(shadows.all(func(w): return w.called_left > 0.0 and w.spent == 0), "they're temporary, and free")
	check(al.uses_left("shadows") == 1 and al.ready_in("shadows") > 0.0, "a use spent and the cooldown running")
	check(al.problem("shadows").begins_with("Ready in"), "and it says when it's ready")
	# Never off the field or in the castle.
	var spots: Array = al.spots_near(Vector2(-200, main.CASTLE_Y + 300), 6)
	check(spots.all(func(q): return q.x >= 0 and q.x <= main.FIELD_W and q.y <= main.CASTLE_Y and q.y >= main.DEPLOY_TOP), "spots asked for off the field land on it")

	# Order's Vanguard and the Golden Company: elite, trained.
	al.cooldown.clear()
	al.call_in("vanguard", Vector2(main.FIELD_W / 2.0, 500))
	var monks: Array = al.called.filter(func(w): return w.kind == "martial")
	check(monks.size() == 3 and monks.all(func(w): return (w.tiers as Array).reduce(func(a, b): return a + b, 0) >= 3), "Order's Vanguard: three trained Martial Artists")
	al.call_in("golden", Vector2(main.FIELD_W / 2.0 - 150, 420))
	check(al.called.filter(func(w): return w.kind in ["swordsman", "pikeman", "archer"]).size() == 6, "Golden Company: six mercenaries")
	al.call_in("battery", Vector2(main.FIELD_W / 2.0 + 150, 600))
	var guns: Array = al.called.filter(func(w): return w.kind == "cannon")
	check(guns.size() == 3 and guns.all(func(w): return w.is_emplacement() and w.build_left <= 0.0), "Grand Battery: three mortars, ready to fire")
	check(al.uses_left("battery") == 0 and al.problem("battery") == "Used up this battle", "the battery comes once a battle")

	# Downed: carried off, never a grave or a loss.
	var graves: int = main.grave_layer.get_child_count()
	var fallen: int = main.service.fallen.size()
	var m0 = monks[0]
	m0.take_damage(99999.0)
	await _frames(3)
	check(not is_instance_valid(m0) or m0.is_queued_for_deletion(), "a downed reinforcement is carried off")
	await _frames(2)
	check(main.grave_layer.get_child_count() == graves and main.service.fallen.size() == fallen, "no grave, no one lost for good")
	# Time up: they go.
	var m1 = monks[1]
	m1.called_left = 0.02
	await _frames(3)
	check(not is_instance_valid(m1) or m1.is_queued_for_deletion(), "a reinforcement leaves when its time is up")

	# Emergency Fortification: repairs and shields the castle.
	main.castle_hp = main.castle_max * 0.5
	var hp0: float = main.castle_hp
	al.call_in("fortify", Vector2.INF)
	check(main.castle_hp > hp0, "Emergency Fortification repairs the castle")
	var before: float = main.castle_hp
	main.waves.damage_castle(100.0)
	check(is_equal_approx(before - main.castle_hp, 100.0 * (1.0 - main.powers.armor()) * 0.5), "and the castle takes half damage")

	# Mercy's Intervention: the downed get up.
	var w = main.battlefield.get_warriors().filter(func(x): return x.called_left <= 0.0 and not x.is_emplacement() and x.is_active())
	if not w.is_empty():
		w[0].take_damage(99999.0)
		await _frames(1)
		check(w[0].down_timer > 0.0, "(a troop of the player's own is downed)")
		al.call_in("mercy", Vector2.INF)
		check(w[0].is_active(), "Mercy's Intervention gets the downed back up")
		check(al.called.filter(func(x): return x.kind == "healer").size() == 3, "and three Healers stay to tend them")
	else:
		check(false, "a troop of the player's own to down (none on the field)")

	# Winter's Wrath and Arcane Convergence hurt enemies.
	await _frames(60)
	var foes: Array = main.battlefield.get_enemies()
	if foes.is_empty():
		main.waves.start_wave(true)
		await _frames(60)
		foes = main.battlefield.get_enemies()
	check(not foes.is_empty(), "(enemies on the field)")
	if not foes.is_empty():
		var e = foes[0]
		var hp_e: float = e.hp
		al.call_in("winter", Vector2.INF)
		await _frames(3)
		check(e.hp < hp_e or e.dead, "Winter's Wrath chills the enemy")
		check(al.blizzard_left > 0.0, "and the blizzard lasts")
		var e2 = main.battlefield.get_enemies()[0] if not main.battlefield.get_enemies().is_empty() else null
		if e2 != null:
			var hp2: float = e2.hp
			al.call_in("convergence", e2.position)
			await _frames(3)
			check(e2.hp < hp2 or e2.dead, "Arcane Convergence strikes enemies near the nexus")

	# The wave ends: they all go.
	main.wave_active = false
	await _frames(3)
	check(al.called.is_empty(), "at the wave's end every reinforcement leaves")


# --- C ---

func _c() -> void:
	for id in ["hale", "dagna", "ilse", "kaito"]:
		check(AD.CHAMPIONS.has(id), "%s is a champion" % id)
	for id in AD.CHAMPIONS:
		var c: Dictionary = AD.CHAMPIONS[id]
		check(CD.SPEAKERS.has(c["speaker"]) and Data.WARRIORS.has(c["kind"]) and (c["needs"] == "" or CD.FACTIONS.has(c["needs"])), "%s: a known speaker, troop kind and people" % id)
		check(["deploy", "ability", "down", "back"].all(func(k): return (c["lines"] as Dictionary).has(k)) and c.has("ability") and c.has("desc"), "%s has an ability, words and lines" % id)

	await _fresh("normal")
	check(main.alliance.champions_open().is_empty(), "Classic: no champions")
	_campaign(["ashwatch", "stonehollow"])
	await _play(CD.TERRITORIES["stonehollow"]["missions"][0])
	check(main.alliance.champions_open() == ["hale"], "early on, only Captain Hale")
	_campaign(["ashwatch", "stonehollow", "greenwood", "mercyvale"], CD.FACTIONS.keys())
	await _play("op_depot")
	var al = main.alliance
	check(al.champions_open().size() == AD.CHAMPIONS.size(), "every people in the Line: every champion")
	var graves: int = main.grave_layer.get_child_count()
	var fallen: int = main.service.fallen.size()
	al.trigger("champion:hale")
	check(al.aiming == "champion:hale", "a champion's button waits for a click on the field")
	al.aim_click(Vector2(main.FIELD_W / 2.0, 560))
	var hale = al.champ
	check(hale != null and hale.champion == "hale" and hale.kind == "swordsman", "Captain Hale takes the field")
	check(hale.max_hp >= Data.WARRIORS["swordsman"]["hp"] * 2.0, "tougher than any Knight (%d)" % hale.max_hp)
	check(hale.path_state(0) == "none" and hale.path_state(1) == "none", "no upgrade paths: her own ability instead")
	check(main.formation_ctl.sellable([hale]).is_empty(), "she can't be sold")
	check(main.service.soldier_of(hale) == null, "no service record (she's no recruit)")
	check(al.champions_open() == ["hale"] and al.champion_problem("ilse") != "", "one champion a battle")
	check(hale._extra_stats().contains("Champion"), "the inspect panel says what she is")
	# Her aura and her ability.
	var knight = Warrior.new()
	knight.setup("swordsman", Data.WARRIORS["swordsman"], main, Vector2(main.FIELD_W / 2.0 + 40, 560))
	knight.position = knight.post
	main.warrior_layer.add_child(knight)
	hale.position = hale.post
	await _frames(2)
	check(is_equal_approx(al.champion_buff(knight, "damage"), 0.1), "Knights near her fight harder")
	check(al.champion_problem("hale") == "Only during a wave", "her ability waits for a wave")
	main.waves.start_wave(true)
	await _frames(5)
	al.trigger("champion:hale")
	check(al.champ_cd > 0.0 and al.champion_buff(knight, "damage") >= 0.39, "Hold the Line!: the Knight rallied")
	# Downed: carried back, sent out again, never lost.
	hale.take_damage(999999.0)
	await _frames(3)
	check(al.champ == null and al.downs == 1 and al.back_in > 0.0, "downed, she's carried back to the castle")
	check(main.grave_layer.get_child_count() == graves and main.service.fallen.size() == fallen, "no grave, no one lost")
	check(al.champion_problem("hale").begins_with("Back in"), "and says when she can go out again")
	al.back_in = 0.0
	al.trigger("champion:hale")
	al.aim_click(Vector2(main.FIELD_W / 2.0, 520))
	check(al.champ != null and al.champ.champion == "hale", "sent out again")
	al.on_battle_over(true)
	var rec: Dictionary = C.champions.get("hale", {})
	check(rec.get("battles", 0) == 1 and rec.get("wins", 0) == 1 and rec.get("downs", 0) == 1, "the campaign keeps her record (%s)" % [rec])

	# The others' abilities.
	for id in ["kaito", "ysra", "thorne", "ilse", "dagna"]:
		_campaign(["ashwatch", "stonehollow", "greenwood", "mercyvale"], CD.FACTIONS.keys())
		await _play("op_depot")
		al = main.alliance
		main.waves.start_wave(true)
		await _frames(240)
		var foes: Array = main.battlefield.get_enemies()
		var spot := Vector2(main.FIELD_W / 2.0, 400)
		if not foes.is_empty():
			spot = (foes[0].position + Vector2(0, 60)).clamp(Vector2(30, main.DEPLOY_TOP), Vector2(main.FIELD_W - 30, main.CASTLE_Y - 30))
		al.trigger("champion:" + id)
		al.aim_click(spot)
		var ch = al.champ
		check(ch != null and ch.champion == id, "%s takes the field" % id)
		if ch == null:
			continue
		ch.position = ch.post
		var near: Array = main.battlefield.get_enemies().filter(func(e): return e.position.distance_to(ch.position) < 120.0)
		var hp_sum := 0.0
		for e in near:
			hp_sum += e.hp
		var hurt = null
		if id == "ilse":
			hurt = main.battlefield.get_warriors().filter(func(w): return w.champion == "" and w.is_active() and not w.is_emplacement())
			if not hurt.is_empty():
				hurt = hurt[0]
				hurt.hp = hurt.max_hp * 0.3
		al.trigger("champion:" + id)
		check(al.champ_cd > 0.0, "%s's ability goes off" % id)
		match id:
			"kaito":
				check(near.is_empty() or near.any(func(e): return e.stun_timer > 0.0 or e.dead), "Hundred Palms stuns the enemies round him")
			"ysra":
				check(near.is_empty() or near.any(func(e): return e.freeze_timer > 0.0 or e.dead), "Frozen Pact freezes the enemies round her")
			"thorne":
				var after := 0.0
				for e in near:
					after += e.hp if is_instance_valid(e) and not e.dead else 0.0
				check(near.is_empty() or after < hp_sum, "Warden's Volley strikes the enemies near her")
			"ilse":
				check(hurt == null or hurt.hp > hurt.max_hp * 0.3, "Mass Mending heals the army")


# --- H ---

func _h() -> void:
	C.reset()
	C.difficulty = "normal"
	C.completed = ["op_depot"]
	C.note_champion("ilse", true, 0)
	C.remember("Sable Crossing", [{"name": "Wren Ashby", "kind": "archer", "rank": 4, "cause": "an orc", "wave": 3},
			{"name": "Bad Record", "kind": "no_such_kind"}], {"battles_won": 1, "civilians": 12, "commanders": 1, "nonsense": 5})
	check(C.memorial["fallen"].size() == 1 and C.memorial["fallen"][0]["battle"] == "Sable Crossing", "the fallen are remembered by name and battle")
	var d: Dictionary = C.deeds()
	check(d["battles_won"] == 1 and d["civilians"] == 12 and d["commanders"] == 1 and d["operations"] == 1 and d["legends_lost"] == 1, "deeds counted (%s)" % [d])
	check(not C.memorial["deeds"].has("nonsense"), "unknown deeds are not kept")
	check(C.save_game(), "a version 5 save is written")
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	check(cfg.get_value("meta", "version", 0) == 5 and cfg.has_section_key("state", "memorial") and cfg.has_section_key("state", "champions"), "it's version 5, with the Hall and the champions")
	C.reset()
	C.load_game()
	check(C.memorial["fallen"].size() == 1 and C.memorial["fallen"][0]["name"] == "Wren Ashby" and int(C.memorial["deeds"].get("civilians", 0)) == 12, "the Hall comes back from the save")
	check(int(C.champions.get("ilse", {}).get("battles", 0)) == 1, "the champions' records come back")
	check(C.completed.has("op_depot"), "operations won come back (as missions won)")
	# A version 4 save (before Phase 4) still loads, with an empty Hall.
	var old := ConfigFile.new()
	old.set_value("meta", "version", 4)
	old.set_value("state", "difficulty", "hard")
	old.set_value("state", "completed", CD.TERRITORIES["ashwatch"]["missions"])
	old.set_value("state", "allies", ["stonehollow"])
	old.save(SAVE)
	check(C.load_game() and C.difficulty == "hard" and C.allied("stonehollow"), "a version 4 save loads")
	check(C.memorial["fallen"].is_empty() and C.memorial["deeds"].is_empty() and C.champions.is_empty(), "with an empty Hall and no champion records")
	# Odd records in a save are dropped.
	var bad := ConfigFile.new()
	bad.set_value("meta", "version", 5)
	bad.set_value("state", "champions", {"hale": {"battles": "lots"}, "nobody": {"battles": 3}})
	bad.set_value("state", "memorial", {"fallen": [{"name": 7}, "junk", {"name": "Ok", "kind": "pikeman", "rank": 99}], "deeds": {"calls": -4, "civilians": 2.0}})
	bad.save(SAVE)
	C.load_game()
	check(C.champions.keys() == ["hale"] and C.champions["hale"]["battles"] == 0, "odd champion records dropped")
	check(C.memorial["fallen"].size() == 1 and C.memorial["fallen"][0]["rank"] == 4, "odd fallen records dropped, ranks kept in range")
	check(not C.memorial["deeds"].has("calls") and C.memorial["deeds"].get("civilians") == 2, "odd deed counts dropped")

	# A battle's end records it.
	_campaign(["ashwatch", "stonehollow", "greenwood", "mercyvale"], CD.FACTIONS.keys())
	await _play("op_depot")
	main.waves.start_wave(true)
	await _frames(10)
	main.alliance.call_in("fortify", Vector2.INF)
	main.service.fallen.append({"name": "Tobin Marsh", "kind": "pikeman", "rank": 1, "cause": "a troll", "wave": 1})
	main.modes._finish(true)
	await _frames(3)
	d = C.deeds()
	check(C.memorial["fallen"].any(func(r): return r["name"] == "Tobin Marsh" and r["battle"] == CD.MISSIONS["op_depot"]["name"]), "a battle's fallen go into the Hall")
	check(d["battles_won"] == 1 and d["settlements"] == 1 and d["calls"] == 1, "and its deeds (%s)" % [d])
	cfg = ConfigFile.new()
	cfg.load(SAVE)
	check((cfg.get_value("state", "memorial", {}).get("fallen", []) as Array).size() >= 1, "saved with the battle")

	# The Hall opens from the Ledger, with its words.
	var map = main.hud.show_world_map(C)
	await _frames(2)
	if map.overlay != null:
		map.overlay.queue_free()   # (the battle's news over the map: not what's tested here)
		map.overlay = null
	map.show_ledger()
	var hall_button = _find_button(map.overlay, "Remembrance")
	check(hall_button != null, "the Ledger has a way into the Hall")
	if hall_button != null:
		hall_button.pressed.emit()
	await _frames(2)
	var text := _all_text(map.overlay)
	check(text.contains("Hall of Remembrance") and text.contains("No one holds the line alone.") and text.contains("Tobin Marsh"), "the Hall shows the fallen and its words")
	check(text.contains("Civilians rescued") and text.contains("Operations completed") and text.contains("Peoples united"), "and the deeds")
	# The united ending speaks of it.
	var outro: Array = CD.STORY["ds_assault_outro"]
	check(outro.any(func(l): return l["text"].contains("Hall") and l.get("if", {}).get("flag", "") == "ds_united"), "the united ending speaks of the Hall")


func _find_button(n: Node, text: String):
	if n == null:
		return null
	if n is Button and (n as Button).text == text:
		return n
	for c in n.get_children():
		var f = _find_button(c, text)
		if f != null:
			return f
	return null


func _all_text(n: Node) -> String:
	if n == null:
		return ""
	var out := ""
	if n is Label:
		out += (n as Label).text + "\n"
	for c in n.get_children():
		out += _all_text(c)
	return out
