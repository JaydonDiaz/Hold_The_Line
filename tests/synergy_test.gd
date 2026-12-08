extends SceneTree
## Crosspath synergies and inter-unit reactions (data/synergy_data.gd, game/interactions.gd).
## Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/synergy_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## D  Data: six synergies for each of the ten troops (one per Tier III pair), names unique,
##    triggers and paths real; emplacement ones on real paths; reactions all described
## A  Activation: only with two paths at Tier III; a Tier IV + II build has none; gone again
##    with a path below Tier III; it needs no purchase of its own
## E  Every synergy's effects run on a real unit and foe without a script error
## F  Framework rules: cooldowns, every nth, and the depth guard (nothing a synergy does
##    sets off another, or itself)
## S  Samples in play: Bladestorm, Riposte, Lightning Lance, Iron Phalanx, Plaguebringer,
##    Sympathetic Detonation, Angel's Embrace, Crescendo
## R  Reactions: Shatter Shot, Ignition, Thermal Shock, Marked Prey, Easy Prey, Sitting
##    Ducks, Pinned Targets, Steady Discipline, Polar Magnetism

const Data = preload("res://scripts/data/data.gd")
const SD = preload("res://scripts/data/synergy_data.gd")
const TROOPS := ["swordsman", "pikeman", "archer", "mage", "frost", "martial", "assassin", "healer", "bard", "alchemist"]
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
	root.get_node("Campaign").save_path = "user://synergy_test.cfg"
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
	seed(7)
	if _on("D"):
		_data()
	if _on("A"):
		await _activation()
	if _on("E"):
		await _every()
	if _on("F"):
		await _framework()
	if _on("S"):
		await _samples()
	if _on("R"):
		await _reactions()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://synergy_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://synergy_test.cfg"))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _fresh() -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	main.expansion_open = true   # (Beacon Towers and Runic Gateways outside the campaign)
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("normal")
	main.gold = 99999
	main.deploying = false
	await process_frame


func _hire(kind: String, at: Vector2, tiers := [0, 0, 0, 0]):
	main.placing_type = kind
	main.hiring.hire_at(at)
	main.placing_type = ""
	main.selected = null
	var all: Array = main.battlefield.get_warriors().filter(func(w): return w.kind == kind)
	var w = all[all.size() - 1]
	w.build_left = 0.0
	w.position = w.post
	w.tiers = tiers.duplicate()
	w._apply_upgrades()
	w.hp = w.max_hp
	return w


func _foe(kind: String, at: Vector2, hp := 9999.0):
	main.waves._spawn_enemy(kind, 1, at)
	var e = main.enemy_layer.get_child(main.enemy_layer.get_child_count() - 1)
	e.max_hp = hp
	e.hp = hp
	e.speed = 0.0
	return e


func _pair_tiers(s: Dictionary) -> Array:
	var t := [0, 0, 0, 0]
	t[s["paths"][0]] = 3
	t[s["paths"][1]] = 3
	return t


# --- D ---

func _data() -> void:
	var names := {}
	var ids := {}
	var bad := []
	for kind in TROOPS:
		var mine: Array = SD.of_kind(kind)
		var pairs := {}
		for s in mine:
			var p: Array = s["paths"]
			pairs["%d%d" % [mini(p[0], p[1]), maxi(p[0], p[1])]] = true
		check(mine.size() == 6 and pairs.size() == 6, "%s: six synergies, one for each pair of paths" % Data.WARRIORS[kind]["name"])
	for s in SD.SYNERGIES:
		if names.has(s["name"]) or ids.has(s["id"]):
			bad.append(s["name"])
		names[s["name"]] = true
		ids[s["id"]] = true
		var d: Dictionary = Data.WARRIORS.get(s["kind"], {})
		var p: Array = s["paths"]
		if d.is_empty() or p[0] == p[1] or p[0] >= d["paths"].size() or p[1] >= d["paths"].size():
			bad.append(s["id"] + " (paths)")
		if s["on"] != "passive" and s["on"] != "song_kill" and not SD.TRIGGERS.has(s["on"]):
			bad.append(s["id"] + " (trigger " + s["on"] + ")")
		if String(s["desc"]).length() < 20:
			bad.append(s["id"] + " (desc)")
		# A synergy's name isn't any upgrade's name (no mix-ups on the card).
		for path in d.get("paths", []):
			for t in path["tiers"]:
				if t["name"] == s["name"]:
					bad.append(s["id"] + " (name clash with an upgrade)")
	check(bad.is_empty(), "every synergy: unique name and id, real paths and trigger, a description (%s)" % ", ".join(bad))
	check(SD.SYNERGIES.filter(func(s): return not TROOPS.has(s["kind"])).size() >= 20, "emplacements have synergies too (%d)" % SD.SYNERGIES.filter(func(s): return not TROOPS.has(s["kind"])).size())
	var rbad := []
	for id in SD.REACTIONS:
		var r: Dictionary = SD.REACTIONS[id]
		if not r.has("name") or String(r.get("desc", "")).length() < 20 or (r.get("needs", []) as Array).size() != 2:
			rbad.append(id)
	check(SD.REACTIONS.size() >= 8 and rbad.is_empty(), "%d inter-unit reactions, each named, described, with the two it needs (%s)" % [SD.REACTIONS.size(), ", ".join(rbad)])
	check(SD.for_pair("mage", 3, 0)["name"] == "Stormblade" and SD.for_pair("assassin", 0, 2)["name"] == "Phantom", "the brief's examples are there: Stormblade, Phantom")


# --- A ---

func _activation() -> void:
	await _fresh()
	var m = await _hire("mage", Vector2(300, 620))
	check(m.synergy.is_empty(), "a plain Mage has no synergy")
	m.tiers = [3, 2, 0, 0]
	m._apply_upgrades()
	check(m.synergy.is_empty(), "Storm III + Arcane II: none yet")
	m.tiers = [3, 3, 0, 0]
	m._apply_upgrades()
	check(m.synergy.get("name", "") == "Lightning Lance", "Storm III + Arcane Lance III: Lightning Lance wakes (%s)" % m.synergy.get("name", "-"))
	m.tiers = [4, 0, 2, 0]
	m._apply_upgrades()
	check(m.synergy.is_empty(), "a Tier IV + II build has none")
	# Bought the ordinary way: the sixth upgrade wakes it, with nothing more to pay.
	var k = await _hire("swordsman", Vector2(400, 620))
	for p in [0, 0, 0, 1, 1]:
		k.upgrade(p)
	check(k.synergy.is_empty(), "a Knight with Damage III + Blades II: none")
	var gold_before: int = main.gold
	var cost: int = k.upgrade_cost(1)
	k.upgrade(1)
	check(k.synergy.get("name", "") == "Bladestorm", "the sixth upgrade (Blades III) wakes Bladestorm (%s)" % k.synergy.get("name", "-"))
	check(k.total_upgrades() == 6, "...with the six-upgrade limit kept (%d)" % k.total_upgrades())
	check(gold_before - main.gold <= cost, "...and nothing paid beyond the upgrade itself")


# --- E ---

func _every() -> void:
	await _fresh()
	var x := 140.0
	var ran := 0
	for s in SD.SYNERGIES:
		if s["fx"].is_empty():
			continue
		var kind: String = s["kind"]
		if kind == "barricade":
			continue   # (drawn between two points: checked in S)
		var w = await _hire(kind, Vector2(x, 640), _pair_tiers(s))
		x = 140.0 if x > 520.0 else x + 30.0
		if w.synergy.get("id", "") != s["id"]:
			check(false, "%s gets %s" % [kind, s["name"]])
			continue
		var e = _foe("orc", w.position + Vector2(0, -40), 5000.0)
		var helper = _foe("goblin", w.position + Vector2(20, -60), 5000.0)
		var ally = await _hire("swordsman", w.position + Vector2(30, 10))
		ally.hp = ally.max_hp * 0.2
		main.interactions.go(w, s, e, {"target": ally, "amount": 30.0, "over": 10.0, "at": e.position, "struck": [e, helper],
				"spell": "vines", "radius": 70.0, "rune": "storm", "count": 3, "crit": true, "direct": true})
		ran += 1
		await process_frame
		for n in [e, helper, ally]:
			if is_instance_valid(n):
				n.queue_free()
		w.queue_free()
		await process_frame
	check(ran >= 70, "%d synergies' effects ran on a unit and a foe (script errors would show in the run)" % ran)
	check(main.interactions.depth == 0, "the depth guard is back to 0 after them all")


# --- F ---

func _framework() -> void:
	await _fresh()
	var p = await _hire("pikeman", Vector2(320, 620), [3, 3, 0, 0])   # Run Through, cd 1.5
	var e = _foe("orc", Vector2(320, 560))
	var before: int = main.interactions.fired.get("run_through", 0)
	main.interactions.fire(p, "intercept", e)
	main.interactions.fire(p, "intercept", e)
	check(main.interactions.fired.get("run_through", 0) - before == 1, "a synergy on cooldown doesn't go off twice at once")
	await _frames(100)
	main.interactions.fire(p, "intercept", e)
	check(main.interactions.fired.get("run_through", 0) - before == 2, "...and goes off again once it's cooled down")
	main.interactions.fire(p, "kill", e)
	check(main.interactions.fired.get("run_through", 0) - before == 2, "...only at its own moment")
	var k = await _hire("swordsman", Vector2(200, 620), [3, 3, 0, 0])   # Bladestorm, every 4th
	var n0: int = main.interactions.fired.get("bladestorm", 0)
	for i in 3:
		main.interactions.fire(k, "hit", e)
	check(main.interactions.fired.get("bladestorm", 0) == n0, "every-nth: three blows, no spin yet")
	main.interactions.fire(k, "hit", e)
	check(main.interactions.fired.get("bladestorm", 0) == n0 + 1, "...the fourth spins")
	# Depth guard: inside a synergy, no moment is heard.
	main.interactions.depth = 1
	for i in 8:
		main.interactions.fire(k, "hit", e)
	main.interactions.depth = 0
	check(main.interactions.fired.get("bladestorm", 0) == n0 + 1, "while a synergy is going off, nothing sets off another")
	# Sympathetic Detonation: a charge setting off the others doesn't set off a chain of chains.
	var a = await _hire("alchemist", Vector2(450, 640), [0, 0, 3, 3])
	var Trap = preload("res://scripts/troops/trap.gd")
	for i in 4:
		var t = Trap.new()
		t.main = main
		t.position = Vector2(440 + i * 25, 520)
		t.source = a.get_instance_id()
		t.damage = 10.0
		main.effects.add_projectile(t)
		a.my_traps.append(t)
	var laid: Array = a.my_traps.duplicate()
	var d0: int = main.interactions.fired.get("sympathetic_detonation", 0)
	a.my_traps[0]._explode()
	await process_frame
	check(main.interactions.fired.get("sympathetic_detonation", 0) == d0 + 1, "Sympathetic Detonation goes off once for the first charge, not for each it sets off")
	check(laid.filter(func(t): return is_instance_valid(t) and not t.is_queued_for_deletion()).is_empty(), "...and all four charges went up")
	check(main.interactions.depth == 0, "the depth guard is back to 0")


# --- S ---

func _samples() -> void:
	await _fresh()
	# Bladestorm: the fourth blow spins through the foes round him.
	var k = await _hire("swordsman", Vector2(320, 620), [3, 3, 0, 0])
	k.move_mode = "hold"
	var front = _foe("orc", Vector2(320, 590))
	var side = _foe("goblin", Vector2(355, 630))
	await _frames(300)
	check(main.interactions.fired.get("bladestorm", 0) >= 1 and side.hp < side.max_hp, "Bladestorm: the Knight's spins catch the goblin at his side (%.0f/%.0f)" % [side.hp, side.max_hp])
	front.queue_free()
	side.queue_free()
	# Riposte: a block charges his next blow.
	await _fresh()
	var r = await _hire("swordsman", Vector2(320, 620), [3, 0, 3, 0])
	var o = _foe("orc", Vector2(320, 590))
	main.hurt_by = o
	main.service.on_block(r)
	main.hurt_by = null
	check(not r.syn_next.is_empty() and float(r.syn_next["mult"]) == 2.0, "Riposte: a blocked blow readies a 2x strike")
	var hp0: float = o.hp
	r._attack(o)
	check(hp0 - o.hp >= r.damage * 1.8 and r.syn_next.is_empty(), "...that lands for double and is spent (%.0f, base %.0f)" % [hp0 - o.hp, r.damage])
	# Lightning Lance: the lance conducts to foes beyond.
	var m = await _hire("mage", Vector2(200, 640), [3, 3, 0, 0])
	var big = _foe("ogre", Vector2(200, 520), 99999.0)
	var near = _foe("goblin", Vector2(240, 520), 900.0)
	m.lance_timer = 0.0
	m._cast_lance()
	check(near.hp < near.max_hp and main.interactions.fired.get("lightning_lance", 0) >= 1, "Lightning Lance: lightning leaps from the lance's mark to the goblin beside it")
	# Iron Phalanx: a catch brings the Pikemen beside him in.
	await _fresh()
	var p1 = await _hire("pikeman", Vector2(300, 620), [3, 0, 3, 0])
	var p2 = await _hire("pikeman", Vector2(340, 620))
	var f = _foe("orc", Vector2(320, 585))
	var hp1: float = f.hp
	main.interactions.fire(p1, "intercept", f)
	check(f.hp < hp1, "Iron Phalanx: the Pikeman beside him thrusts at the caught foe (%.0f)" % (hp1 - f.hp))
	check(p2.syn_k("guard") < 1.0, "...and stands firmer")
	# Plaguebringer: a flask kill spreads poison.
	var al = await _hire("alchemist", Vector2(450, 640), [3, 0, 3, 0])
	var dying = _foe("goblin", Vector2(450, 560), 1.0)
	var by = _foe("goblin", Vector2(480, 560), 900.0)
	main.credit_by = al
	dying.take_damage(50.0, true, "alchemy")
	main.credit_by = null
	check(not by.poisons.is_empty(), "Plaguebringer: a foe her flask kills poisons the one beside it")
	# Angel's Embrace: the revived rise warded.
	var h = await _hire("healer", Vector2(150, 640), [0, 0, 3, 3])
	var down = await _hire("swordsman", Vector2(170, 600))
	main.interactions.fire(h, "revive", null, {"target": down, "at": down.position})
	check(down.shield_hp >= down.max_hp * 0.3, "Angel's Embrace: a revived ally rises under a ward (%.0f)" % down.shield_hp)
	# Crescendo: kills in her song swell it.
	var b = await _hire("bard", Vector2(480, 660), [3, 3, 0, 0])
	var ally = await _hire("archer", Vector2(500, 630))
	for i in 6:
		main.interactions.song_kill(b.position + Vector2(10, -10))
	check(ally.syn_k("damage") > 1.0, "Crescendo: six foes slain in her song lift her allies")
	# Overflowing Grace (Phase 2 balance pass): a ward of at most 10% of the ally's health,
	# once in 3s per Healer (it was 15%, every heal, and kept a whole squad warded).
	var og = await _hire("healer", Vector2(300, 700), [3, 3, 0, 0])
	var full = await _hire("swordsman", Vector2(330, 660))
	var full2 = await _hire("swordsman", Vector2(270, 660))
	main.interactions.fire(og, "heal", null, {"target": full, "amount": 999.0, "over": 999.0, "at": full.position})
	check(full.shield_hp > 0.0 and full.shield_hp <= full.max_hp * 0.1 + 0.01, "Overflowing Grace: overhealing wards up to 10%% of the ally's health (%.0f of %.0f)" % [full.shield_hp, full.max_hp])
	main.interactions.fire(og, "heal", null, {"target": full2, "amount": 999.0, "over": 999.0, "at": full2.position})
	check(full2.shield_hp <= 0.0, "...once in 3s per Healer, not every heal")
	# Rally Cry (Phase 2 balance pass): every 15s, 5s long (it was 20s and 4s, and added little).
	var rc: Dictionary = SD.by_id("rally_cry")
	check(float(rc["cd"]) == 15.0 and float(rc["fx"][0]["time"]) == 5.0 and "Every 15s" in String(rc["desc"]) and "for 5s" in String(rc["desc"]),
			"Rally Cry: every 15s for 5s, and its text says so")


# --- R ---

func _reactions() -> void:
	await _fresh()
	var I = main.interactions
	var c = await _hire("cannon", Vector2(300, 650))
	var frozen = _foe("orc", Vector2(300, 500), 1000.0)
	var by = _foe("goblin", Vector2(330, 500), 1000.0)
	frozen.freeze_timer = 2.0
	main.credit_by = c
	frozen.take_damage(100.0, true, "explosive")
	check(frozen.max_hp - frozen.hp >= 139.0 and by.hp < by.max_hp, "Shatter Shot: a shell on a frozen foe hits 40%% harder and shards hit the one beside it (%.0f)" % (frozen.max_hp - frozen.hp))
	var hp0: float = frozen.hp
	frozen.take_damage(100.0, true, "explosive")
	check(hp0 - frozen.hp < 120.0, "...once a while per foe")
	# Ignition: fire on a poisoned foe.
	var m = await _hire("mage", Vector2(200, 650))
	var sick = _foe("orc", Vector2(200, 500), 1000.0)
	var next = _foe("goblin", Vector2(230, 500), 1000.0)
	sick.apply_poison(5.0, 4.0, 3, 1)
	sick.apply_poison(5.0, 4.0, 3, 1)
	await process_frame   # (the field's lookup grid is built once a frame)
	main.credit_by = m
	sick.apply_burn(6.0, 3.0)
	check(sick.poisons.is_empty() and next.hp < next.max_hp and I.fired.get("ignition", 0) == 1, "Ignition: fire on a poisoned foe bursts, spending the poison")
	# Thermal Shock: freezing a burning foe.
	var hot = _foe("orc", Vector2(400, 500), 1000.0)
	hot.apply_burn(10.0, 3.0)
	hot.apply_freeze(1.0)
	check(hot.burn_timer <= 0.0 and hot.hp <= 1000.0 - 50.0, "Thermal Shock: a burning foe frozen cracks for 25 + 3x its burn (%.0f)" % (1000.0 - hot.hp))
	# Marked Prey: an Assassin's mark, an Archer's bonus.
	var a = await _hire("archer", Vector2(450, 650))
	var prey = _foe("orc", Vector2(450, 500), 1000.0)
	prey.hunt = 0.2
	prey.hunt_t = 4.0
	main.credit_by = a
	prey.take_damage(100.0)
	check(is_equal_approx(prey.max_hp - prey.hp, 120.0), "Marked Prey: an Archer hits a marked foe 20%% harder (%.0f)" % (prey.max_hp - prey.hp))
	check(a._priority_score(prey) > a._priority_score(_foe("orc", Vector2(460, 500), 1000.0)), "...and goes for it first")
	# Easy Prey: an Assassin on a confused foe.
	var s = await _hire("assassin", Vector2(520, 650))
	var dazed = _foe("orc", Vector2(520, 500), 1000.0)
	dazed.confuse_timer = 3.0
	main.credit_by = s
	dazed.take_damage(100.0)
	check(is_equal_approx(dazed.max_hp - dazed.hp, 130.0), "Easy Prey: an Assassin's cut on a bewitched foe hits 30% harder")
	# Sitting Ducks: a rooted foe and a blast.
	var held = _foe("orc", Vector2(560, 500), 1000.0)
	held.root_timer = 2.0
	main.credit_by = c
	held.take_damage(100.0, true, "alchemy")
	check(is_equal_approx(held.max_hp - held.hp, 120.0), "Sitting Ducks: a foe held in vines takes 20% more from a flask")
	# Pinned Targets: a ballista bolt on a foe a Pikeman just caught.
	var bal = await _hire("ballista", Vector2(150, 650))
	var caught = _foe("orc", Vector2(150, 500), 1000.0)
	caught.caught_t = 1.0
	main.credit_by = bal
	caught.take_damage(100.0)
	check(is_equal_approx(caught.max_hp - caught.hp, 140.0), "Pinned Targets: a ballista bolt hits a just-caught foe 40% harder")
	# Held at Swordpoint: a Pikeman on a foe fighting a Knight.
	var kn = await _hire("swordsman", Vector2(600, 600))
	var pk = await _hire("pikeman", Vector2(620, 640))
	var duel = _foe("orc", Vector2(600, 560), 1000.0)
	duel.last_foe = kn
	duel.last_foe_t = 1.0
	main.credit_by = pk
	duel.take_damage(100.0)
	check(is_equal_approx(duel.max_hp - duel.hp, 125.0), "Held at Swordpoint: a Pikeman hits a foe busy with a Knight 25% harder")
	main.credit_by = null
	# Steady Discipline: healing keeps a Martial Artist's aura going.
	var ma = await _hire("martial", Vector2(250, 600))
	var hl = await _hire("healer", Vector2(260, 640))
	ma.crimson = {"duration": 5.0, "cooldown": 15.0, "drain": 0.0}
	ma.crimson_left = 2.0
	ma.hp = ma.max_hp * 0.5
	hl._heal(ma)
	check(ma.crimson_left > 2.3, "Steady Discipline: a heal keeps his crimson aura burning (%.1fs)" % ma.crimson_left)
	for i in 10:
		hl._heal(ma)
	check(ma.react_ext <= 2.0, "...up to 2s an aura (%.1f)" % ma.react_ext)
	# Polar Magnetism: slowed foes dragged further.
	var slowed = _foe("goblin", Vector2(300, 400), 100.0)
	slowed.slow_timer = 1.0
	check(I.pull_mult(slowed) == 1.5, "Polar Magnetism: a slowed foe is pulled 50% further")
	I.enabled = false
	var plain = _foe("orc", Vector2(100, 450), 1000.0)
	plain.freeze_timer = 2.0
	main.credit_by = c
	plain.take_damage(100.0, true, "explosive")
	main.credit_by = null
	I.enabled = true
	check(is_equal_approx(plain.max_hp - plain.hp, 100.0), "with the framework switched off, a shell on a frozen foe is a plain shell")
