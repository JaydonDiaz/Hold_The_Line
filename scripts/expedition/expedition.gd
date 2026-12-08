extends RefCounted
## An Expedition (spec section 21): one army taken down a branching road of battles and
## stops to a final battle, kept between them: its soldiers (names, ranks, upgrades,
## health), its gold, its relics. Saved after every step (`path`, records.cfg's neighbour),
## so it can be left and taken up again; the road is made from a seed, so the same seed
## always gives the same road (tests rely on it).
##
## The run is a Dictionary (`run`), saved as it is:
##   version, seed, difficulty, company, gold, army [unit records, as rules._unit_record],
##   relics [ids], route {nodes: {id: node}, cols: [[ids]]}, at (node id, "" before the
##   first), done [ids], next {bonuses for the next battle}, over ("" / "won" / "lost"),
##   stats {battles, won, kills, gold, nodes, fallen [{name, kind, rank, where}],
##   veterans [{name, kind, rank}], started}, pending {an event's offer, kept on a reload}
## A node: {id, kind, col, row, links [ids in the next column], seed}.
## A battle is played as the Battle Modes play a scenario: "battle:exp:<node>:<difficulty>"
## (Scenarios.get_scenario("exp:<node>") is mission_for(node)).

const ED = preload("res://scripts/expedition/expedition_data.gd")
const RD = preload("res://scripts/data/relics_data.gd")
const CD = preload("res://scripts/data/campaign_data.gd")
const Data = preload("res://scripts/data/data.gd")
const Scenarios = preload("res://scripts/mission/scenarios.gd")
const VD = preload("res://scripts/data/veterancy_data.gd")

static var path := "user://expedition.cfg"   # (tests point it at a file of their own)
var run := {}


# --- Saving ---------------------------------------------------------------------------

static func has_run() -> bool:
	var e = load_run()
	return e != null and e.run.get("over", "") == ""


static func load_run():
	if not FileAccess.file_exists(path):
		return null
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return null
	var r = cfg.get_value("expedition", "run", {})
	if not r is Dictionary or r.is_empty() or int(r.get("version", 0)) > ED.VERSION or not r.has("route"):
		return null
	var e = load("res://scripts/expedition/expedition.gd").new()
	e.run = r
	return e


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("expedition", "run", run)
	cfg.save(path)


static func abandon() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# --- A new expedition and its road --------------------------------------------------------

static func start(difficulty: String, company: String, seed_value := -1):
	var e = load("res://scripts/expedition/expedition.gd").new()
	if seed_value < 0:
		seed_value = randi() % 1000000
	e.run = {"version": ED.VERSION, "seed": seed_value, "difficulty": difficulty, "company": company, "gold": ED.START_GOLD,
		"army": [], "relics": [], "at": "", "done": [], "next": {}, "over": "", "pending": {},
		"stats": {"battles": 0, "won": 0, "kills": 0, "gold": 0, "nodes": 0, "fallen": [], "veterans": [], "started": int(Time.get_unix_time_from_system())}}
	var x := 0
	for kind in ED.COMPANIES[company]["troops"]:
		e.run["army"].append({"kind": kind, "tiers": [0, 0, 0, 0], "hp": 1.0, "post": Vector2(200 + x * 60, 600)})
		x += 1
	e.run["route"] = make_route(seed_value)
	e.save()
	return e


## The road for `seed_value`: ED.COLUMNS columns, the first one battle, the last the boss,
## 2-4 places in each between, each joined to one or two in the next (every place reachable).
## Safeguards: no elite, risky, siege or counterattack in the first two columns; a rest camp in
## the column before the boss; every middle column has a battle and (with room) something else.
static func make_route(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var nodes := {}
	var cols := []
	for c in ED.COLUMNS:
		var n := 1 if c == 0 or c == ED.COLUMNS - 1 else rng.randi_range(2, 4)
		var col := []
		for r in n:
			var id := "n%d_%d" % [c, r]
			nodes[id] = {"id": id, "kind": "", "col": c, "row": r, "links": [], "seed": rng.randi()}
			col.append(id)
		cols.append(col)
	# What each place is.
	for c in cols.size():
		var col: Array = cols[c]
		var kinds := []
		if c == 0:
			kinds = ["battle"]
		elif c == cols.size() - 1:
			kinds = ["boss"]
		else:
			for r in col.size():
				kinds.append(_pick_kind(rng, c))
			var keep := -1   # (the rest camp before the boss, placed first so nothing overwrites it)
			if c == cols.size() - 2:
				keep = kinds.find("rest")
				if keep < 0:
					keep = rng.randi() % kinds.size()
					kinds[keep] = "rest"
			if not kinds.any(func(k): return ED.BATTLES.has(k)):
				kinds[_other(rng, kinds.size(), keep)] = "battle"
			if kinds.size() >= 2 and not kinds.any(func(k): return ED.EVENTS.has(k)):
				var e := _other(rng, kinds.size(), keep)
				if kinds.filter(func(k): return ED.BATTLES.has(k)).size() > 1 or not ED.BATTLES.has(kinds[e]):
					kinds[e] = ED.EVENTS[rng.randi() % ED.EVENTS.size()]
		for r in col.size():
			nodes[col[r]]["kind"] = kinds[r]
	# The ways on: each place to the one or two nearest it in the next column; then any place
	# nobody reaches gets a way in from its nearest neighbour back.
	for c in cols.size() - 1:
		var a: Array = cols[c]
		var b: Array = cols[c + 1]
		for i in a.size():
			var at := (i + 0.5) / a.size()
			var near := 0
			for j in b.size():
				if absf((j + 0.5) / b.size() - at) < absf((near + 0.5) / b.size() - at):
					near = j
			var links: Array = nodes[a[i]]["links"]
			links.append(b[near])
			var other := near + (1 if rng.randf() < 0.5 else -1)
			if other >= 0 and other < b.size() and rng.randf() < 0.6:
				links.append(b[other])
		for j in b.size():
			if not a.any(func(id): return (nodes[id]["links"] as Array).has(b[j])):
				var best: String = a[0]
				for id in a:
					if absf((nodes[id]["row"] + 0.5) / a.size() - (j + 0.5) / b.size()) < absf((nodes[best]["row"] + 0.5) / a.size() - (j + 0.5) / b.size()):
						best = id
				nodes[best]["links"].append(b[j])
		for id in a:
			nodes[id]["links"].sort()
	return {"nodes": nodes, "cols": cols}


## A random index below n that isn't `keep`.
static func _other(rng: RandomNumberGenerator, n: int, keep: int) -> int:
	var i := rng.randi() % n
	if i == keep:
		i = (i + 1) % n
	return i


static func _pick_kind(rng: RandomNumberGenerator, c: int) -> String:
	var total := 0
	for k in ED.WEIGHTS:
		if c <= 2 and ED.FIRST_SAFE.has(k):
			continue
		total += int(ED.WEIGHTS[k])
	var roll := rng.randi() % total
	for k in ED.WEIGHTS:
		if c <= 2 and ED.FIRST_SAFE.has(k):
			continue
		roll -= int(ED.WEIGHTS[k])
		if roll < 0:
			return k
	return "battle"


# --- Where the army can go ------------------------------------------------------------------

func node(id: String) -> Dictionary:
	return run["route"]["nodes"].get(id, {})


## The places the army can go next: the first column at the start, then where the place it's
## at leads.
func next_nodes() -> Array:
	if run["over"] != "":
		return []
	if run["at"] == "":
		return run["route"]["cols"][0].duplicate()
	if not (run["done"] as Array).has(run["at"]):
		return [run["at"]]   # (a battle begun but not finished: it's still there to fight)
	return node(run["at"])["links"].duplicate()


func can_go(id: String) -> bool:
	return next_nodes().has(id)


func is_battle(id: String) -> bool:
	return ED.BATTLES.has(node(id).get("kind", "")) or node(id).get("kind", "") == "boss"


func depth() -> int:
	return (run["done"] as Array).size()


# --- A battle ------------------------------------------------------------------------------

## Node `id` as a mission: a campaign battlefield of its kind (its map, foes, the way it's
## fought) with the story and the lent troops taken out, the waves and strength set by how
## far along the road it is. Same node, same battle.
func mission_for(id: String) -> Dictionary:
	var n := node(id)
	if n.is_empty():
		return {}
	var kind: String = n["kind"]
	var col := int(n["col"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(n["seed"])
	var t: String = ED.NODES[kind]["battle"]
	var m := {}
	var pool: Array = templates(t, kind)
	if not pool.is_empty():
		var src: String = pool[rng.randi() % pool.size()]
		m = Scenarios.get_scenario(src).duplicate(true)
	for k in ["endless", "from_story", "requires_map", "allies", "lend", "help", "intro", "outro", "track", "reward", "unlocks",
			"bonus_points", "operation", "story", "training", "elites", "mend"]:
		m.erase(k)
	m["allies"] = []
	m["lend"] = []
	m["type"] = t
	m["name"] = "%s: %s" % [ED.NODES[kind]["name"], m.get("name", "the road")]
	m["waves"] = ED.waves(col, kind)
	m["level"] = ED.level(col, kind)
	m["gold"] = int(run["gold"])
	m["expedition"] = id
	if not m.has("pool") or (m["pool"] as Dictionary).is_empty():
		m["pool"] = {1: ["goblin", "goblin", "orc"], 2: ["wolf"], 3: ["skeleton_archer"], 5: ["troll"]}
	if not m.has("count"):
		m["count"] = [6, 2]
	# The "extra" foes past the waves it now has are dropped; the boss and the elites get theirs.
	var extra := {}
	for w in m.get("extra", {}):
		if int(w) <= int(m["waves"]):
			extra[w] = m["extra"][w]
	m["extra"] = extra
	match kind:
		"elite":
			var el := {}
			for w in range(1, int(m["waves"]) + 1):
				el[w] = 1 + w / 2
			m["elites"] = el
		"risky":
			m["count"] = [int(m["count"][0]) + 3, int(m["count"][1]) + 1]
			m["elites"] = {int(m["waves"]): 2}
		"boss":
			var minis := Data.ENEMIES.keys().filter(func(k): return Data.ENEMIES[k].has("region"))
			minis.sort()
			var last := int(m["waves"])
			m["extra"][last] = (m["extra"].get(last, []) as Array) + [minis[rng.randi() % minis.size()], "warlord"]
			m["elites"] = {last - 1: 1, last: 2}
	m["notes"] = {1: ED.NODES[kind]["text"]}
	return m


## The battles a kind of node can be fought on: Battle Modes scenarios of its type that need
## no campaign map to be open, and campaign battles of that type on a map of their own (for
## the castle, its plain battles: no operation, no finale, no convoy, no boss of their own).
static func templates(t: String, kind := "") -> Array:
	var out := []
	for id in Scenarios.SCENARIOS:
		var s: Dictionary = Scenarios.SCENARIOS[id]
		if s["type"] == t and not str(s.get("map", "")).begins_with("ds_") and not s.has("convoy"):
			out.append(id)
	if t == "castle":
		for m in CD.MISSIONS:
			var d: Dictionary = CD.MISSIONS[m]
			if d.get("type", "castle") != "castle" or d.get("map", "") == "" or str(d.get("map", "")).begins_with("ds_") \
					or d.get("operation", false) or d.has("convoy") or d.has("assault") or d.has("finale") \
					or str(d.get("territory", "")) == "dawnspire" or d.has("help"):
				continue
			var foes := []
			for key in ["pool", "extra"]:
				for w in d.get(key, {}):
					foes += d[key][w]
			if foes.any(func(k): return Data.ENEMIES.get(k, {}).has("region") or Data.ENEMIES.get(k, {}).get("boss", false)):
				continue
			out.append("story:" + m)
	out.sort()
	return out


## Where the army stands at the start of a battle of these rules: round the gate, the keep's
## first ring, the fort, the camp.
static func deploy_center(main) -> Vector2:
	var r = main.rules
	var x: float = main.FIELD_W / 2.0
	if r.get("layers") is Array and not (r.layers as Array).is_empty():
		return Vector2(x, float(r.layers[0]["y"]) + 50.0)
	if r.get("fort") != null and is_instance_valid(r.fort):
		return r.fort.position + Vector2(0, 70)
	return Vector2(x, main.CASTLE_Y - 90.0 if main.rules.has_castle() else 600.0)


## At the start of a battle: the army onto the field round the deploy point, the relics
## taken up, the next-battle bonuses spent.
func deploy(main) -> void:
	var at := deploy_center(main)
	var army: Array = run["army"]
	var i := 0
	for rec in army:
		var r: Dictionary = (rec as Dictionary).duplicate(true)
		r.erase("formation")
		r.erase("group")
		var off := Vector2(((i % 6) - 2.5) * 42.0, (i / 6) * 44.0)
		var k: float = main.FIELD_W / 640.0
		r["post"] = Vector2((at.x + off.x) / k, at.y + off.y)
		var w = main.rules._make_unit(r)
		if w != null and r.get("injured", false):
			w.set_meta("injured", true)
		i += 1
	main.relics.start(run["relics"])
	var nx: Dictionary = run["next"]
	if nx.has("castle") and main.rules.has_castle():
		main.castle_max *= float(nx["castle"])
		main.castle_hp = main.castle_max
	run["next"] = {}
	run["stats"]["battles"] = int(run["stats"]["battles"]) + 1
	save()


## A battle over: who's left (back into the army: the downed come on hurt, the fallen are
## remembered), what's left on the field (sold for salvage), the gold; and the node is done
## (or the expedition is over).
func after_battle(main, won: bool) -> Dictionary:
	var out := {"lost": [], "salvage": 0, "reward": 0, "relic": false}
	var army := []
	for w in main.battlefield.get_warriors() + main.wall_layer.get_children():
		if not is_instance_valid(w) or not w.has_method("from_allies") or w.from_allies() or main.missions.temp_allies.has(w) \
				or w.summoned or w.clone_of != null or w.get("independent") == true:
			continue
		if w.is_emplacement() or w.kind == "barricade":
			if not w.broken:
				out["salvage"] += roundi(w.spent * ED.SALVAGE)
			continue
		if w.is_queued_for_deletion():
			continue
		var rec: Dictionary = main.rules._unit_record(w)
		rec.erase("lent")
		if not w.is_active():
			rec["hp"] = ED.INJURED_HP
			rec["injured"] = true
		else:
			rec.erase("injured")
		army.append(rec)
	for f in main.service.fallen:
		if not f.get("veteran", true):
			continue   # (an emplacement's record: no soldier)
		out["lost"].append(f)
		(run["stats"]["fallen"] as Array).append({"name": f.get("name", ""), "kind": f.get("kind", ""),
				"rank": VD.RANKS[clampi(int(f.get("rank", 0)), 0, VD.RANKS.size() - 1)]["name"], "where": main.mission.get("name", "")})
	run["stats"]["kills"] = int(run["stats"]["kills"]) + int(main.events.counts.get("kill", 0))
	var id: String = main.mission.get("expedition", "")
	if not won:
		run["army"] = army
		_end("lost")
		return out
	var n := node(id)
	out["reward"] = ED.reward_gold(int(n.get("col", 0)), n.get("kind", "battle"))
	run["gold"] = main.gold + out["salvage"] + out["reward"]
	run["stats"]["gold"] = int(run["stats"]["gold"]) + out["reward"] + out["salvage"]
	run["stats"]["won"] = int(run["stats"]["won"]) + 1
	run["army"] = army
	_finish_node(id)
	if n.get("kind", "") in ["elite", "risky"]:
		run["pending"] = {"node": id, "kind": "relic", "offer": offer_relics(int(n["seed"]), 3)}
		out["relic"] = true
	if n.get("kind", "") == "boss":
		_end("won")
	save()
	return out


func _finish_node(id: String) -> void:
	run["at"] = id
	if not (run["done"] as Array).has(id):
		run["done"].append(id)
	run["stats"]["nodes"] = int(run["stats"]["nodes"]) + 1


func _end(how: String) -> void:
	run["over"] = how
	run["pending"] = {}
	var vets := []
	for rec in run["army"]:
		var s: Dictionary = rec.get("soldier", {})
		if s.get("name", "") != "":
			vets.append({"name": s["name"], "kind": rec["kind"], "rank": VD.RANKS[VD.rank_of(float(s.get("xp", 0.0)))]["name"], "xp": float(s.get("xp", 0.0))})
	vets.sort_custom(func(a, b): return a["xp"] > b["xp"])
	run["stats"]["veterans"] = vets.slice(0, 5)
	save()


# --- Relics --------------------------------------------------------------------------------

## `n` relics not yet carried, by rarity (the same seed, the same offer).
func offer_relics(seed_value: int, n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var left: Array = RD.RELICS.keys().filter(func(k): return not (run["relics"] as Array).has(k))
	left.sort()
	var out := []
	while out.size() < n and not left.is_empty():
		var total := 0
		for k in left:
			total += int(RD.RARITY[RD.RELICS[k]["rarity"]])
		var roll := rng.randi() % total
		for k in left:
			roll -= int(RD.RARITY[RD.RELICS[k]["rarity"]])
			if roll < 0:
				out.append(k)
				left.erase(k)
				break
	return out


func can_take_relic() -> bool:
	return (run["relics"] as Array).size() < RD.MAX_HELD


func take_relic(id: String) -> bool:
	if not RD.RELICS.has(id) or (run["relics"] as Array).has(id) or not can_take_relic():
		return false
	run["relics"].append(id)
	save()
	return true


func drop_relic(id: String) -> void:
	run["relics"].erase(id)
	save()


# --- Events --------------------------------------------------------------------------------

## What node `id` offers: [{"key", "label", "text", "cost"}...] (always ending in "leave").
## Made from the node's seed, so a reload offers the same.
func offer(id: String) -> Array:
	var n := node(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(n["seed"])
	var out := []
	match n["kind"]:
		"merchant":
			for r in offer_relics(int(n["seed"]), 2):
				out.append({"key": "buy:" + r, "label": RD.RELICS[r]["name"], "text": RD.RELICS[r]["text"], "cost": RD.PRICE[RD.RELICS[r]["rarity"]], "again": false})
			for k in _kinds(rng, 2):
				out.append({"key": "hire:" + k, "label": "Hire a %s" % Data.WARRIORS[k]["name"], "text": "Joins the army", "cost": int(Data.WARRIORS[k]["cost"]), "again": true})
			out.append({"key": "heal:1.0", "label": "Field surgeon", "text": "Every troop back to full health", "cost": 60, "again": false})
		"rest":
			out.append({"key": "heal:%.2f" % (0.6 * _rest()), "label": "Tend the wounded", "text": "Every troop mends %d%% of its health" % roundi(60 * _rest()), "cost": 0})
			out.append({"key": "xp:40", "label": "Drill", "text": "Every soldier gains 40 XP", "cost": 0})
			out.append({"key": "free:pikeman", "label": "Take on a recruit", "text": "A Pikeman joins, for nothing", "cost": 0})
		"training":
			out.append({"key": "train", "label": "Sergeant's lessons", "text": "Your three least-upgraded troops each get a free upgrade", "cost": 90})
			out.append({"key": "xp:70", "label": "Hard drills", "text": "Every soldier gains 70 XP", "cost": 50})
		"ruins":
			out.append({"key": "gold:%d" % (70 + rng.randi() % 60), "label": "Salvage", "text": "Carry off what's in the storeroom", "cost": 0})
			out.append({"key": "walls", "label": "Take the plans", "text": "The next castle has 40% more health", "cost": 0})
		"envoy":
			var f: Array = ["archer", "assassin", "healer", "frost", "bard", "alchemist", "martial", "mage"]
			var picks := []
			while picks.size() < 2:
				var k: String = f[rng.randi() % f.size()]
				if not picks.has(k):
					picks.append(k)
			for k in picks:
				out.append({"key": "free:" + k, "label": "A %s" % Data.WARRIORS[k]["name"], "text": "Joins the army, already trained once", "cost": 0, "trained": true})
		"wounded":
			out.append({"key": "wounded", "label": "Take them in", "text": "A Knight and an Archer join, badly hurt", "cost": 0})
			out.append({"key": "thanks", "label": "Give them supplies", "text": "They'll press a keepsake on you (a relic)", "cost": 50})
		"shrine":
			out.append({"key": "pray", "label": "Pray", "text": "A relic, but every troop loses a third of its health", "cost": 0})
			out.append({"key": "heal:0.5", "label": "Leave an offering", "text": "Every troop mends half its health", "cost": 40})
		"relic":
			for r in offer_relics(int(n["seed"]), 3):
				out.append({"key": "take:" + r, "label": RD.RELICS[r]["name"], "text": RD.RELICS[r]["text"], "cost": 0})
	out.append({"key": "leave", "label": "Move on", "text": "", "cost": 0})
	return out


func _rest() -> float:
	var m := 1.0
	for r in run["relics"]:
		m *= float(RD.RELICS[r]["effect"].get("rest", 1.0))
	return m


static func _kinds(rng: RandomNumberGenerator, n: int) -> Array:
	var all := ["swordsman", "pikeman", "archer", "healer", "mage", "assassin", "frost", "bard", "alchemist", "martial"]
	var out := []
	while out.size() < n:
		var k: String = all[rng.randi() % all.size()]
		if not out.has(k):
			out.append(k)
	return out


## Enters event node `id` (the army moves there).
func enter(id: String) -> void:
	if not can_go(id) or is_battle(id):
		return
	run["at"] = id
	run["pending"] = {"node": id, "kind": "event", "taken": [], "choices": offer(id)}   # (kept: what's on offer stays as it was first shown)
	save()


## Choice `key` at the event the army is at. Returns "" or why it can't be had. A choice
## without "again" ends the stop (as does "leave"); a merchant's goods can be bought until
## the army moves on.
func choose(key: String) -> String:
	var id: String = run["pending"].get("node", "")
	if id == "":
		return "Nothing to choose here"
	var pick := {}
	for o in pending_offer():
		if o["key"] == key:
			pick = o
	if pick.is_empty():
		return "Not on offer"
	if (run["pending"].get("taken", []) as Array).has(key) and not pick.get("again", false):
		return "Already taken"
	var cost := int(pick.get("cost", 0))
	if cost > int(run["gold"]):
		return "Not enough gold"
	var parts := key.split(":")
	match parts[0]:
		"leave":
			_close()
			save()
			return ""
		"buy", "take":
			if not can_take_relic():
				return "Six relics carried: leave one behind first"
			take_relic(parts[1])
		"hire":
			_recruit(parts[1], 1.0)
		"free":
			_recruit(parts[1], 1.0, pick.get("trained", false))
		"heal":
			for rec in run["army"]:
				rec["hp"] = minf(1.0, float(rec.get("hp", 1.0)) + float(parts[1]))
				if float(rec["hp"]) > ED.INJURED_HP:
					rec.erase("injured")
		"xp":
			for rec in run["army"]:
				var s: Dictionary = rec.get("soldier", {})
				if s.is_empty():
					s = {"kind": rec["kind"], "xp": 0.0}
				s["xp"] = float(s.get("xp", 0.0)) + float(parts[1])
				rec["soldier"] = s
		"train":
			var order: Array = (run["army"] as Array).duplicate()
			order.sort_custom(func(a, b): return _ups(a) < _ups(b))
			for rec in order.slice(0, 3):
				_free_tier(rec)
		"gold":
			run["gold"] = int(run["gold"]) + int(parts[1])
		"walls":
			run["next"]["castle"] = 1.4
		"wounded":
			_recruit("swordsman", 0.3)
			_recruit("archer", 0.3)
		"thanks", "pray":
			var r: Array = offer_relics(int(node(id)["seed"]) + 7, 1)
			if not r.is_empty() and can_take_relic():
				take_relic(r[0])
			if parts[0] == "pray":
				for rec in run["army"]:
					rec["hp"] = maxf(0.1, float(rec.get("hp", 1.0)) - 0.34)
	run["gold"] = int(run["gold"]) - cost
	if run["pending"].has("taken"):
		(run["pending"]["taken"] as Array).append(key)
	if not pick.get("again", false) and parts[0] != "buy":
		_close()
	save()
	return ""


func _relic_offer() -> Array:
	var out := []
	for r in run["pending"].get("offer", []):
		out.append({"key": "take:" + r, "label": RD.RELICS[r]["name"], "text": RD.RELICS[r]["text"], "cost": 0})
	out.append({"key": "leave", "label": "Leave them", "text": "", "cost": 0})
	return out


## The choices on offer where the army stands now (an event's, or a won battle's relics).
func pending_offer() -> Array:
	match run["pending"].get("kind", ""):
		"event":
			return run["pending"]["choices"] if run["pending"].has("choices") else offer(run["pending"]["node"])
		"relic":
			return _relic_offer()
	return []


func _close() -> void:
	var id: String = run["pending"].get("node", "")
	run["pending"] = {}
	if id != "" and not (run["done"] as Array).has(id):
		_finish_node(id)


func _recruit(kind: String, hp: float, trained := false) -> void:
	var rec := {"kind": kind, "tiers": [1 if trained else 0, 0, 0, 0], "hp": hp, "post": Vector2(320, 600)}
	if trained:
		rec["log"] = [0]
	if hp <= ED.INJURED_HP + 0.1:
		rec["injured"] = true
	run["army"].append(rec)


static func _ups(rec: Dictionary) -> int:
	var n := 0
	for t in rec.get("tiers", []):
		n += int(t)
	return n


## A free upgrade for a carried troop: the next tier on the path it's furthest along (the
## first, if none), within the usual limits (four on a path, six in all).
static func _free_tier(rec: Dictionary) -> void:
	var tiers: Array = rec.get("tiers", [0, 0, 0, 0])
	var paths: Array = Data.WARRIORS[rec["kind"]]["paths"]
	if _ups(rec) >= 6:
		return
	var best := -1
	for p in mini(tiers.size(), paths.size()):
		if (paths[p]["tiers"] as Array).is_empty() or int(tiers[p]) >= 4:
			continue
		if best < 0 or int(tiers[p]) > int(tiers[best]):
			best = p
	if best < 0:
		return
	tiers[best] = int(tiers[best]) + 1
	rec["tiers"] = tiers
	var log: Array = rec.get("log", [])
	log.append(best)
	rec["log"] = log


# --- Summary --------------------------------------------------------------------------------

## The expedition in lines of text (the summary at its end, and the ledger on the road).
func summary_lines() -> Array:
	var s: Dictionary = run["stats"]
	var out := []
	out.append("%s on %s" % [ED.COMPANIES[run["company"]]["name"], Data.DIFFICULTIES[run["difficulty"]]["name"]])
	out.append("Places reached: %d of %d   Battles won: %d of %d" % [int(s["nodes"]), int(ED.COLUMNS), int(s["won"]), int(s["battles"])])
	out.append("Foes slain: %d   Gold won: %d   Relics: %d" % [int(s["kills"]), int(s["gold"]), (run["relics"] as Array).size()])
	out.append("Soldiers lost: %d" % (s["fallen"] as Array).size())
	for f in (s["fallen"] as Array).slice(0, 6):
		out.append("   %s (%s%s), at %s" % [f["name"] if f["name"] != "" else "A soldier", Data.WARRIORS.get(f["kind"], {}).get("name", f["kind"]),
				", " + f["rank"] if f["rank"] != "" else "", f["where"]])
	if not (s["veterans"] as Array).is_empty():
		out.append("Who came through:")
		for v in s["veterans"]:
			out.append("   %s, %s %s" % [v["name"], v["rank"], Data.WARRIORS.get(v["kind"], {}).get("name", v["kind"])])
	return out


## Keeps the expedition in records.cfg (section "expedition"): runs, wins per difficulty, the
## furthest reached. Returns whether it's a new furthest.
func keep_record(records_path: String) -> bool:
	if records_path == "":
		return false
	var cfg := ConfigFile.new()
	cfg.load(records_path)
	cfg.set_value("expedition", "runs", int(cfg.get_value("expedition", "runs", 0)) + 1)
	if run["over"] == "won":
		var key := "wins_" + str(run["difficulty"])
		cfg.set_value("expedition", key, int(cfg.get_value("expedition", key, 0)) + 1)
	var best := int(cfg.get_value("expedition", "furthest", 0))
	var now := int(run["stats"]["nodes"])
	if now > best:
		cfg.set_value("expedition", "furthest", now)
	var found: Array = cfg.get_value("expedition", "relics_found", [])
	for r in run["relics"]:
		if not found.has(r):
			found.append(r)
	cfg.set_value("expedition", "relics_found", found)
	cfg.save(records_path)
	return now > best
