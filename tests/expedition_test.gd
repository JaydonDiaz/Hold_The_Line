extends SceneTree
## Expedition mode and relics (docs/expansion_roadmap.md Phase 6, spec sections 21-22). Run
## from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/expedition_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## R  The road: seeded (same seed, same road), first a battle, last the boss, every place
##    reachable, no hard place too early, a rest camp before the boss
## T  Every battle on any road makes a sound mission of known foes, fought by known rules
## S  Setting out, saving, taking it up again, abandoning it
## E  The stops: each one's offer, and what each choice does (gold, health, XP, upgrades
##    within the limits, recruits, relics, the six-relic limit)
## B  A battle: the army onto the field (names, ranks, upgrades kept), relics on; after it the
##    survivors carried on, the downed hurt, the fallen remembered, salvage and the reward;
##    the next battle has the same soldiers; a lost battle ends it, with its summary
## X  Each relic does what it says, in battle
## C  Classic untouched: no relics, nothing changed
## M  The menus: Expedition on the title screen, a company, a difficulty, the road; a battle
##    started from it
## P  A first battle played a while for real

const Data = preload("res://scripts/data/data.gd")
const Scenarios = preload("res://scripts/mission/scenarios.gd")
const Rules = preload("res://scripts/mission/rules.gd")
const Ex = preload("res://scripts/expedition/expedition.gd")
const ED = preload("res://scripts/expedition/expedition_data.gd")
const RD = preload("res://scripts/data/relics_data.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
const SAVE := "user://expedition_test.cfg"
const RUN := "user://expedition_test_run.cfg"
const RECORDS := "user://expedition_test_records.cfg"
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
	Ex.path = RUN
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
	_clear()
	for s in ["R", "T", "S", "E", "B", "X", "C", "M", "P"]:
		if _on(s):
			await call("_" + s.to_lower())
	if main != null:
		main.free()
	_clear()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _clear() -> void:
	for f in [SAVE, RUN, RECORDS]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _fresh() -> void:
	if main != null and is_instance_valid(main):
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = RECORDS
	root.add_child(main)
	await _frames(3)


## Battle `id` of the saved expedition, as the road starts it.
func _battle(id: String) -> void:
	await _fresh()
	var trip = Ex.load_run()
	trip.run["at"] = id
	trip.save()
	main.battle_id = "exp:" + id
	main.setup.choose_mode(trip.run["difficulty"])
	await _frames(4)


func _kill_all() -> void:
	for e in main.battlefield.get_enemies():
		e.take_damage(1e9, false)
	main.spawn_queue.clear()


func _army() -> Array:
	return main.battlefield.get_warriors().filter(func(w): return not w.is_emplacement() and not w.from_allies() and not main.missions.temp_allies.has(w))


# --- R ---

func _r() -> void:
	var bad := []
	for s in 40:
		var r: Dictionary = Ex.make_route(1000 + s)
		var cols: Array = r["cols"]
		var nodes: Dictionary = r["nodes"]
		var why := ""
		if cols.size() != ED.COLUMNS:
			why = "columns"
		elif nodes[cols[0][0]]["kind"] != "battle" or cols[0].size() != 1:
			why = "first"
		elif nodes[cols[-1][0]]["kind"] != "boss" or cols[-1].size() != 1:
			why = "last"
		else:
			for c in range(1, cols.size()):
				for id in cols[c]:
					if not (cols[c - 1] as Array).any(func(p): return (nodes[p]["links"] as Array).has(id)):
						why = "unreachable %s" % id
				for id in cols[c - 1]:
					if (nodes[id]["links"] as Array).is_empty() or not (nodes[id]["links"] as Array).all(func(l): return (cols[c] as Array).has(l)):
						why = "links %s" % id
			for c in range(1, 3):
				for id in cols[c]:
					if ED.FIRST_SAFE.has(nodes[id]["kind"]):
						why = "too hard too soon %s" % id
			for c in range(1, cols.size() - 1):
				var kinds: Array = (cols[c] as Array).map(func(id): return nodes[id]["kind"])
				if not kinds.any(func(k): return ED.BATTLES.has(k)):
					why = "no battle in column %d" % c
			if not (cols[-2] as Array).any(func(id): return nodes[id]["kind"] == "rest"):
				why = "no rest before the boss"
		if why != "":
			bad.append("%d: %s" % [1000 + s, why])
	check(bad.is_empty(), "R  forty roads: 8 columns, a battle first, the boss last, every place reachable, none too hard too soon, a rest before the boss %s" % str(bad))
	check(Ex.make_route(77) == Ex.make_route(77) and Ex.make_route(77) != Ex.make_route(78), "R  the same seed makes the same road; another, another")
	var kinds := {}
	for s in 40:
		for n in Ex.make_route(2000 + s)["nodes"].values():
			kinds[n["kind"]] = true
	check(kinds.size() >= 15, "R  forty roads between them have nearly every kind of place (%d of %d)" % [kinds.size(), ED.NODES.size()])


# --- T ---

func _t() -> void:
	for k in ED.NODES:
		if ED.NODES[k].has("battle"):
			check(not Ex.templates(ED.NODES[k]["battle"], k).is_empty(), "T  %s has battlefields to be fought on (%d)" % [k, Ex.templates(ED.NODES[k]["battle"], k).size()])
	var bad := []
	var n := 0
	for s in 25:
		var trip = Ex.start("normal", "line", 3000 + s)
		for id in trip.run["route"]["nodes"]:
			if not trip.is_battle(id):
				continue
			n += 1
			var m: Dictionary = trip.mission_for(id)
			var foes := []
			for key in ["pool", "extra"]:
				for w in m.get(key, {}):
					foes += m[key][w]
			var r = Rules.make(m)
			if m.is_empty() or int(m["waves"]) < 3 or not foes.all(func(f): return Data.ENEMIES.has(f)) or m.get("expedition", "") != id \
					or not (m["allies"] as Array).is_empty() or m.get("endless", false) or r == null:
				bad.append(id + " " + str(m.get("name", "")))
			if trip.mission_for(id) != m:
				bad.append(id + " differs")
	check(bad.is_empty() and n > 100, "T  %d battles on 25 roads: each a mission of known foes, no lent troops, not endless, the same every time %s" % [n, str(bad.slice(0, 5))])
	var trip = Ex.load_run()
	var boss: Dictionary = trip.mission_for(trip.run["route"]["cols"][-1][0])
	var last: Array = boss["extra"][int(boss["waves"])]
	check(last.has("warlord") and last.any(func(k): return Data.ENEMIES[k].has("region")), "T  the boss's last wave brings a regional terror and a Warlord (%s)" % str(last))


# --- S ---

func _s() -> void:
	Ex.abandon()
	check(not Ex.has_run() and Ex.load_run() == null, "S  no expedition to start with")
	var trip = Ex.start("hard", "woodland", 42)
	check(Ex.has_run() and FileAccess.file_exists(RUN), "S  setting out saves it")
	var back = Ex.load_run()
	check(back.run == trip.run, "S  taken up again just as it was")
	check((back.run["army"] as Array).map(func(a): return a["kind"]) == ED.COMPANIES["woodland"]["troops"] and int(back.run["gold"]) == ED.START_GOLD,
			"S  the company chosen and the starting gold")
	check(back.next_nodes() == [back.run["route"]["cols"][0][0]], "S  the first place is the only way to begin")
	Ex.abandon()
	check(not Ex.has_run(), "S  abandoning it removes it")
	var cfg := ConfigFile.new()
	cfg.set_value("expedition", "run", {"version": 99})
	cfg.save(RUN)
	check(Ex.load_run() == null, "S  a save from a newer version isn't taken up (no crash)")


# --- E ---

func _e() -> void:
	var trip = Ex.start("normal", "line", 5)
	for kind in ED.EVENTS:
		# A stop of each kind, next on the road.
		trip.run["route"]["nodes"]["n1_0"]["kind"] = kind
		var o: Array = trip.offer("n1_0")
		check(o.size() >= 2 and o[-1]["key"] == "leave" and o.all(func(x): return x.has("label") and x.has("cost")), "E  %s: something on offer, and Move on (%d)" % [kind, o.size()])
	trip.run["route"]["nodes"]["n0_0"]["links"] = ["n1_0"]
	trip.run["at"] = "n0_0"
	trip.run["done"] = ["n0_0"]
	trip.run["route"]["nodes"]["n1_0"]["kind"] = "rest"
	for rec in trip.run["army"]:
		rec["hp"] = 0.2
		rec["injured"] = true
	trip.enter("n1_0")
	check(trip.run["at"] == "n1_0" and trip.run["pending"]["kind"] == "event", "E  entering a stop brings up its choices")
	check(not trip.offer("n1_0").any(func(o): return o["key"].begins_with("heal")),
			"E  rest: no healing on offer (troops are back to health soon after a battle starts)")
	check(trip.choose("walls:1.2") == "" and is_equal_approx(float(trip.run["next"].get("castle", 1.0)), 1.2),
			"E  rest: mending the walls makes the next castle 20% stronger")
	check(trip.run["pending"].is_empty() and trip.run["done"].has("n1_0"), "E  ...one choice, and the stop is done")
	check(trip.choose("xp:40") != "", "E  ...and nothing more can be had there")
	# Training: three free upgrades, within the limits.
	trip.run["route"]["nodes"]["n1_0"]["kind"] = "training"
	trip.run["pending"] = {"node": "n1_0", "kind": "event", "taken": [], "choices": trip.offer("n1_0")}
	trip.run["army"][0]["tiers"] = [4, 2, 0, 0]
	trip.run["gold"] = 500
	check(trip.choose("train") == "" and int(trip.run["gold"]) == 410, "E  training: the sergeant's lessons cost 90")
	var ups: Array = trip.run["army"].map(func(a): return Ex._ups(a))
	check(ups.count(1) == 3 and ups[0] == 6, "E  ...three troops a free upgrade each, the full one untouched (%s)" % str(ups))
	# The merchant: relics with a price, recruits again and again.
	trip.run["route"]["nodes"]["n1_0"]["kind"] = "merchant"
	trip.run["pending"] = {"node": "n1_0", "kind": "event", "taken": [], "choices": trip.offer("n1_0")}
	var offer: Array = trip.offer("n1_0")
	var relic: Dictionary = offer.filter(func(o): return o["key"].begins_with("buy:"))[0]
	var hire: Dictionary = offer.filter(func(o): return o["key"].begins_with("hire:"))[0]
	var before := (trip.run["army"] as Array).size()
	trip.run["gold"] = 1000
	trip.choose(relic["key"])
	trip.choose(hire["key"])
	trip.choose(hire["key"])
	check(trip.run["relics"].has(relic["key"].substr(4)) and (trip.run["army"] as Array).size() == before + 2
			and int(trip.run["gold"]) == 1000 - int(relic["cost"]) - 2 * int(hire["cost"]), "E  merchant: a relic bought, a recruit hired twice, the gold paid")
	check(trip.choose(relic["key"]) != "", "E  ...the same relic can't be bought twice")
	trip.run["gold"] = 0
	check(trip.choose(hire["key"]) == "Not enough gold", "E  ...nor anything without the gold")
	trip.choose("leave")
	check(trip.run["pending"].is_empty(), "E  ...Move on leaves")
	# The six-relic limit.
	trip.run["relics"] = RD.RELICS.keys().slice(0, 6)
	trip.run["route"]["nodes"]["n1_0"]["kind"] = "relic"
	trip.run["pending"] = {"node": "n1_0", "kind": "event", "taken": [], "choices": trip.offer("n1_0")}
	var r: String = trip.offer("n1_0")[0]["key"]
	check(trip.choose(r).begins_with("Six relics"), "E  six relics carried: no seventh until one's left behind")
	trip.drop_relic(trip.run["relics"][0])
	check(trip.choose(r) == "" and (trip.run["relics"] as Array).size() == 6, "E  ...leave one, and the new one can be taken")
	check(trip.offer_relics(5, 3).all(func(x): return not trip.run["relics"].has(x)), "E  relics on offer are never ones already carried")
	# Ruins and wounded.
	trip.run["route"]["nodes"]["n1_0"]["kind"] = "ruins"
	trip.run["pending"] = {"node": "n1_0", "kind": "event", "taken": [], "choices": trip.offer("n1_0")}
	trip.run["next"] = {}
	trip.choose("walls:1.4")
	check(is_equal_approx(float(trip.run["next"].get("castle", 1.0)), 1.4), "E  ruins: the plans make the next castle stronger")
	trip.run["route"]["nodes"]["n1_0"]["kind"] = "shrine"
	trip.run["pending"] = {"node": "n1_0", "kind": "event", "taken": [], "choices": trip.offer("n1_0")}
	trip.run["relics"] = []
	trip.choose("pray")
	check(is_equal_approx(float(trip.run["next"].get("castle", 1.0)), 1.4 * 0.7) and (trip.run["relics"] as Array).size() == 1,
			"E  shrine: praying gives a relic and costs the next castle 30% (on top of the plans)")
	var heals := []
	for kind in ED.EVENTS:
		trip.run["route"]["nodes"]["n1_0"]["kind"] = kind
		for o in trip.offer("n1_0"):
			if o["key"].begins_with("heal") or "health" in String(o["text"]) and not "castle" in String(o["text"]):
				heals.append(kind + ": " + o["label"])
	check(heals.is_empty(), "E  no stop offers troop healing or costs troop health %s" % str(heals))
	trip.run["route"]["nodes"]["n1_0"]["kind"] = "wounded"
	trip.run["pending"] = {"node": "n1_0", "kind": "event", "taken": [], "choices": trip.offer("n1_0")}
	before = (trip.run["army"] as Array).size()
	trip.choose("wounded")
	check((trip.run["army"] as Array).size() == before + 2, "E  wounded soldiers taken in: two more")


# --- B ---

func _b() -> void:
	var trip = Ex.start("normal", "line", 21)
	trip.run["army"][0]["tiers"] = [2, 0, 0, 0]
	trip.run["army"][0]["log"] = [0, 0]
	trip.run["relics"] = ["marching_drum"]
	trip.run["next"] = {"castle": 1.4}
	trip.save()
	var first: String = trip.run["route"]["cols"][0][0]
	await _battle(first)
	check(main.expedition != null and main.mission.get("expedition", "") == first, "B  a battle of the expedition")
	var army := _army()
	check(army.size() == 5 and army.all(func(w): return main.paths.troop_can_stand(w.position)), "B  the army is on the field, on open ground (%d)" % army.size())
	var knight = army.filter(func(w): return w.tiers[0] == 2)
	check(knight.size() == 1, "B  ...with its upgrades")
	check(army.all(func(w): return w.mods.has("relic:marching_drum")), "B  ...and its relics (the Marching Drum on every troop)")
	check(main.gold == ED.START_GOLD, "B  ...and its gold (%d)" % main.gold)
	check(is_equal_approx(main.castle_max, roundf(Data.CASTLE_HP * Data.DIFFICULTIES["normal"]["castle"]) * 1.4), "B  ...the old fort's plans: the castle 40% stronger")
	var names: Array = army.map(func(w): return w.soldier.name if w.soldier != null else "")
	check(names.all(func(n): return n != ""), "B  each one a named soldier")
	# One falls for good, one is down when it ends, one builds a tower.
	var gone = army[1]
	var hurt = army[2]
	main.service.on_fell(gone)
	gone.queue_free()
	hurt.take_damage(1e9)
	main.gold = 300
	main.placing_type = "tower"
	main.hiring.hire_at(main.paths.open_spot(Vector2(main.FIELD_W / 2.0, main.CASTLE_Y - 150.0)))
	await _frames(2)
	var tower_spent: int = main.battlefield.get_warriors().filter(func(w): return w.kind == "tower").map(func(w): return w.spent).reduce(func(a, b): return a + b, 0)
	var gold_left: int = main.gold
	main.wave = int(main.mission["waves"])
	main.modes._finish(true)
	trip = Ex.load_run()
	check(trip.run["done"].has(first) and trip.run["at"] == first, "B  won: the place is done")
	var kept: Array = trip.run["army"].map(func(a): return a.get("soldier", {}).get("name", ""))
	check(kept.size() == 4 and not kept.has(gone.soldier.name if is_instance_valid(gone) else "?"), "B  the survivors carried on, the fallen not (%s)" % str(kept))
	var hurt_rec: Array = trip.run["army"].filter(func(a): return a.get("injured", false))
	check(hurt_rec.size() == 1 and is_equal_approx(float(hurt_rec[0]["hp"]), ED.INJURED_HP), "B  the troop down at the end comes on hurt")
	check((trip.run["stats"]["fallen"] as Array).size() == 1 and trip.run["stats"]["fallen"][0]["name"] != "", "B  the fallen remembered by name")
	var reward := ED.reward_gold(0, "battle")
	check(int(trip.run["gold"]) == gold_left + reward + roundi(tower_spent * ED.SALVAGE) and tower_spent > 0,
			"B  gold: what was left, the reward, half the tower back as salvage (%d)" % int(trip.run["gold"]))
	check(trip.run["next"].is_empty(), "B  the plans are spent")
	# The next battle: the same soldiers, ranks kept.
	var next: String = trip.next_nodes().filter(func(id): return trip.is_battle(id))[0] if trip.next_nodes().any(func(id): return trip.is_battle(id)) else ""
	if next == "":
		next = trip.next_nodes()[0]
		trip.run["route"]["nodes"][next]["kind"] = "battle"
	for rec in trip.run["army"]:
		var s: Dictionary = rec.get("soldier", {})
		s["xp"] = 500.0
		rec["soldier"] = s
	trip.save()
	await _battle(next)
	var again: Array = _army().map(func(w): return w.soldier.name)
	again.sort()
	kept.sort()
	check(again == kept, "B  the next battle: the same soldiers (%s)" % str(again))
	check(_army().all(func(w): return w.soldier.rank > 0), "B  ...with the ranks they earned")
	check(_army().filter(func(w): return w.has_meta("injured")).size() == 1, "B  ...the hurt one still hurt")
	main.modes._finish(false)
	trip = Ex.load_run()
	check(trip.run["over"] == "lost" and trip.next_nodes().is_empty(), "B  a battle lost: the expedition is over")
	var lines: Array = trip.summary_lines()
	check(lines.size() >= 4 and "Battles won: 1 of 2" in "\n".join(lines), "B  ...its summary (%s)" % " / ".join(lines.slice(0, 3)))
	check(trip.keep_record(RECORDS), "B  ...and the furthest reached kept in the records")


# --- X ---

func _relic_battle(ids: Array) -> void:
	var trip = Ex.start("normal", "line", 33)
	trip.run["relics"] = ids
	trip.save()
	await _battle(trip.run["route"]["cols"][0][0])


func _x() -> void:
	await _relic_battle([])
	var base_castle: float = main.castle_max
	var base_cd: float = main.powers.recharge("fireball")
	var base_cost: int = main.hiring.hire_cost("tower")
	var w = _army()[0]
	w.spent = 100
	var base_sell: int = w.sell_value()
	main.waves._spawn_enemy("orc", 3, Vector2(320, 200))
	var plain_orc: float = main.battlefield.get_enemies()[0].max_hp
	await _relic_battle(["keystone", "dawn_ember", "guild_plans", "free_coin"])
	check(is_equal_approx(main.castle_max, base_castle * 1.3), "X  Ashwatch Keystone: the castle 30% stronger")
	check(is_equal_approx(main.powers.recharge("fireball"), base_cd * 0.75), "X  Ember of Dawnspire: abilities recharge 25% faster")
	check(main.hiring.hire_cost("tower") < base_cost and main.hiring.hire_cost("archer") == int(Data.WARRIORS["archer"]["cost"] * Data.DIFFICULTIES["normal"]["cost"]) or main.hiring.hire_cost("tower") < base_cost,
			"X  Guild Plans: emplacements cheaper (%d, not %d)" % [main.hiring.hire_cost("tower"), base_cost])
	w = _army()[0]
	w.spent = 100
	check(w.sell_value() > base_sell, "X  Coin of the Free Cities: more back from a sale (%d, not %d)" % [w.sell_value(), base_sell])
	await _relic_battle(["broken_crown", "greenwood_fang", "frozen_tear", "mountain_heart"])
	check(_army().all(func(x): return x.mods.get("relic:broken_crown", {}).get("damage", 1.0) == 1.3), "X  Broken Crown: every troop hits 30% harder")
	main.waves._spawn_enemy("orc", 3, Vector2(320, 200))
	var orc = main.battlefield.get_enemies()[0]
	check(is_equal_approx(orc.max_hp, plain_orc * 1.2), "X  ...and every foe has 20%% more health (%.0f, not %.0f)" % [orc.max_hp, plain_orc])
	_kill_all()
	main.gold = 2000
	main.placing_type = "assassin"
	main.hiring.hire_at(main.paths.open_spot(Vector2(200, 600)))
	main.placing_type = "frost"
	main.hiring.hire_at(main.paths.open_spot(Vector2(300, 600)))
	await _frames(2)
	var assassin = main.battlefield.get_warriors().filter(func(x): return x.kind == "assassin")[0]
	check(is_equal_approx(assassin.damage, Data.WARRIORS["assassin"]["damage"] * 1.25 * 1.3), "X  Greenwood's Fang: Assassins 25% harder (with the Crown's 30%)")
	var frost = main.battlefield.get_warriors().filter(func(x): return x.kind == "frost")[0]
	check(frost.mods.get("relic:frozen_tear", {}).get("slow_time", 1.0) == 1.4 and is_equal_approx(frost.slow_time, Data.WARRIORS["frost"].get("slow_time", 0.0) * 1.4),
			"X  Frozen Tear: chill lasts 40% longer")
	main.placing_type = "barricade"
	var a := Vector2(120, 560)
	main.hiring._wall_click(a)
	main.hiring._wall_click(a + Vector2(80, 0))
	await _frames(2)
	var walls: Array = main.wall_layer.get_children().filter(func(x): return x.kind == "barricade")
	check(not walls.is_empty() and walls[0].mods.has("relic:mountain_heart"), "X  Heart of the Mountain: barricades 50% stronger")
	await _relic_battle(["first_oath", "bell_of_mercy", "ledger", "veterans_medal"])
	check(is_equal_approx(main.relics.mult("bounty"), 1.2) and is_equal_approx(main.relics.mult("xp"), 1.5), "X  the Ledger and the Veteran's Medal: 20% more bounty, 50% more XP")
	main.waves.start_wave(true)
	await _frames(10)
	var t = _army()[0]
	var t2 = _army()[1]
	t.take_damage(1e9)
	await _frames(3)
	check(t.is_active() and t.hp >= t.max_hp * 0.49 and t.hp <= t.max_hp * 0.7, "X  Banner of the First Oath: the first troop down rises at once, at half health")
	t2.take_damage(1e9)
	await _frames(3)
	check(not t2.is_active(), "X  ...once a wave: the second stays down")
	var h = _army().filter(func(x): return x.is_active())[0]
	h.hp = h.max_hp * 0.5
	var armor: float = h.armor
	h.receive_heal(10.0, [])
	check(h.armor > armor, "X  Bell of Mercy: a troop healed is warded")
	await _frames(60 * 4)
	check(is_equal_approx(h.armor, armor), "X  ...for a moment only")


# --- C ---

func _c() -> void:
	await _fresh()
	main.missions._on_mode_chosen("normal")
	await _frames(3)
	check(main.relics.owned.is_empty() and main.expedition == null, "C  Classic: no relics, no expedition")
	check(main.relics.mult("bounty") == 1.0 and main.relics.mult("sell") == 1.0 and main.relics.mult("ability_cd") == 1.0, "C  ...every relic multiplier is one")
	check(main.castle_max == roundf(Data.CASTLE_HP * Data.DIFFICULTIES["normal"]["castle"]), "C  ...the castle as ever")
	main.placing_type = "archer"
	main.hiring.hire_at(Vector2(300, 600))
	await _frames(2)
	check(main.battlefield.get_warriors().all(func(w): return not w.mods.keys().any(func(k): return str(k).begins_with("relic:"))), "C  ...no troop carries a relic")


# --- M ---

func _m() -> void:
	Ex.abandon()
	await _fresh()
	var hud = main.hud
	await create_timer(0.8).timeout
	hud._show_cards("top")
	await create_timer(1.0).timeout
	var names: Array = hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)
	check(names == ["Campaign", "Classic", "Expedition", "Battle Modes", "Freeplay", "Tutorial", "Settings", "Wardrobe"], "M  the title menu: %s" % ", ".join(names))
	var fit := true
	for c in hud.mode_cards:
		fit = fit and c.position.y >= 430.0 and c.position.x >= 0.0 and c.position.x + c.size.x <= 640.0 and c.position.y + c.size.y <= 1040.0
	check(fit, "M  ...seven cards on the screen")
	hud._show_cards("expedition")
	await create_timer(1.0).timeout
	names = hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)
	check(names.size() == 4 and names[0] == ED.COMPANIES["line"]["name"] and names[3] == "Back", "M  no expedition yet: the three companies (%s)" % ", ".join(names))
	hud._show_cards("exp_diff:arcane")
	await create_timer(1.0).timeout
	check(hud.mode_cards.size() == 4, "M  a company: its three difficulties and Back")
	main.missions._on_mode_chosen("expedition:new:arcane:easy")
	await _frames(3)
	var v = hud.world_map
	check(v != null and v.get("trip") != null and v.trip.run["company"] == "arcane" and v.trip.run["difficulty"] == "easy", "M  setting out shows the road")
	var first: String = v.trip.run["route"]["cols"][0][0]
	check(v.node_buttons.size() == v.trip.run["route"]["nodes"].size(), "M  ...every place on it")
	v.pick(first)
	check(v.selected == first and v.panel.get_child_count() > 2, "M  ...picking a place says what it is")
	v.go_to(first)
	await _frames(6)
	check(main.started and main.battle_id == "exp:" + first and main.expedition != null and _army().size() == 5, "M  ...and To battle starts it with the army")
	# Back on the road between battles.
	main.wave = int(main.mission["waves"])
	main.modes._finish(true)
	await _fresh()
	main.missions.open_expedition()
	await _frames(3)
	v = hud.world_map if hud == main.hud else main.hud.world_map
	check(v != null and v.trip.run["done"].has(first) and not v.trip.next_nodes().is_empty(), "M  after the battle, the road again: the next places to choose")
	await _fresh()   # (the title screen again, as Main menu brings it)
	await create_timer(0.8).timeout
	main.hud._show_cards("expedition")
	await create_timer(1.0).timeout
	names = main.hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)
	check(names == ["Continue", "Abandon", "Back"], "M  an expedition on the road: Continue or Abandon (%s)" % ", ".join(names))


# --- P ---

func _p() -> void:
	var trip = Ex.start("normal", "line", 7)
	await _battle(trip.run["route"]["cols"][0][0])
	main.waves.start_wave(true)
	Engine.time_scale = 3.0
	var frames := 0
	while frames < 60 * 80 and not main.game_over and main.wave < 3:
		await process_frame
		frames += 1
		if not main.wave_active and not main.game_over:
			main.waves.start_wave(true)
	Engine.time_scale = 1.0
	check(main.wave >= 3 or main.game_over, "P  the first battle's waves come (wave %d)" % main.wave)
	print("     after %ds: wave %d, castle %d, army %d" % [frames / 60, main.wave, main.castle_hp, _army().size()])
