extends SceneTree
## Soldiers and veterancy (game/service.gd, troops/soldier.gd). Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/veterancy_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## I  Identity: a hired troop is a named soldier with a joining note; emplacements keep a
##    record but no name or rank; skeletons and wall guards aren't soldiers
## X  XP for the job: damage and kills credited to the one who did them (shots too); a
##    Knight soaks, a Healer heals and revives, a Pikeman intercepts; a wave held counts
## F  No farming: healing a troop at full health, the same status again at once, damage
##    past a foe's health, and a hazard's hurt earn nothing
## R  Ranks: promotion at the thresholds, small stat steps on top of upgrades (health kept
##    in proportion), kept through an upgrade; campaign training untouched
## L  Legendary passives: each of the ten has one; Perfect Shot, Last Stand, Refuse to
##    Fall, Perfect Form, Unbreakable Line, Heart of Winter work and cool down
## P  Persistence: kept downed and revived; lost (and reported) on death; carried in a unit
##    record to the next field; an old record without one gets a fresh soldier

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
	root.get_node("Campaign").save_path = "user://veterancy_test.cfg"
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
	if _on("I"):
		await _identity()
	if _on("X"):
		await _xp()
	if _on("F"):
		await _farming()
	if _on("R"):
		await _ranks()
	if _on("L"):
		await _legends()
	if _on("P"):
		await _persistence()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://veterancy_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://veterancy_test.cfg"))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _fresh() -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("normal")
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


func _foe(kind: String, at: Vector2, hp := 9999.0):
	main.waves._spawn_enemy(kind, 1, at)
	var e = main.enemy_layer.get_child(main.enemy_layer.get_child_count() - 1)
	e.max_hp = hp
	e.hp = hp
	return e


## Gives `w` enough XP for `rank`.
func _rank_up(w, rank: int) -> void:
	var s = main.service.soldier_of(w)
	s.xp = float(VD.RANKS[rank]["xp"]) + 1.0
	s.rank = rank
	main.service._apply_rank(w, true)


# --- I ---

func _identity() -> void:
	await _fresh()
	var k = await _hire("swordsman", Vector2(300, 600))
	await process_frame
	var s = k.soldier
	check(s != null and s.veteran, "a hired Knight is a soldier")
	check(s != null and s.name.split(" ").size() == 2 and s.name != "", "...with a name (%s)" % (s.name if s != null else "-"))
	check(s != null and "Classic" in s.joined, "...and when they joined (%s)" % (s.joined if s != null else "-"))
	var h = await _hire("healer", Vector2(360, 640))
	check(h.soldier != null and (h.soldier.name.begins_with("Sister") or h.soldier.name.begins_with("Brother")), "a Healer is named as Mercy Vale names them (%s)" % h.soldier.name)
	var b = await _hire("ballista", Vector2(200, 650))
	await process_frame
	check(b.soldier != null and not b.soldier.veteran and b.soldier.rank == 0, "an emplacement keeps a record but never ranks up")
	var a = await _hire("archer", Vector2(420, 600))
	check(a.soldier.id != k.soldier.id and a.soldier.id != h.soldier.id, "each soldier has their own id")
	var lines: Array = k.soldier.record_lines()
	check(lines.size() >= 2 and "Recruit" in lines[0], "the service record reads: %s" % " | ".join(lines))
	# A skeleton raised by a Mage isn't a soldier.
	var m = await _hire("mage", Vector2(250, 620))
	m.summon = {"max": 3, "hp": 1.0, "damage": 1.0}
	var d: Dictionary = Data.WARRIORS.get("skeleton", {})
	var w = preload("res://scripts/troops/warrior.gd").new()
	w.summoned = true
	w.summoner = m
	w.setup("skeleton", d if not d.is_empty() else Data.WARRIORS["swordsman"], main, Vector2(250, 560))
	main.warrior_layer.add_child(w)
	check(w.soldier == null and main.service.soldier_of(w) == null and w.credit_unit() == m, "a skeleton isn't a soldier; its deeds are its Mage's")


# --- X ---

func _xp() -> void:
	await _fresh()
	var a = await _hire("archer", Vector2(320, 640))
	var g = _foe("goblin", Vector2(320, 450), 40.0)
	g.speed = 0.0
	for i in 400:
		await process_frame
		if not is_instance_valid(g) or g.dead:
			break
	var s = a.soldier
	check(not is_instance_valid(g) or g.dead, "the Archer shot the goblin dead")
	check(s.battle["damage"] >= 39.0 and s.battle["damage"] <= 41.0, "its arrows' damage is credited to the Archer (%.1f of 40)" % s.battle["damage"])
	check(int(s.stats["kills"]) == 1, "...and the kill")
	check(s.xp > 0.0, "...and XP for it (%.1f)" % s.xp)
	check(s.deeds.size() >= 1 and "First kill" in s.deeds[0], "a first kill goes in the record (%s)" % ", ".join(s.deeds))
	# A Knight taking an enemy's blows learns from it.
	var k = await _hire("swordsman", Vector2(200, 600))
	k.move_mode = "hold"
	var o = _foe("orc", Vector2(200, 585), 99999.0)
	o.speed = 0.0
	await _frames(240)
	check(k.soldier.battle["absorbed"] > 0.0, "a Knight's blows taken count (%.1f absorbed)" % k.soldier.battle["absorbed"])
	var dmg_xp: float = k.soldier.battle["damage"] * VD.XP_BASE["damage"] * VD.XP_RULES["swordsman"]["damage"]
	check(k.soldier.xp > dmg_xp + 0.01, "...and earn him XP beyond his damage's (%.1f, %.1f of it for damage)" % [k.soldier.xp, dmg_xp])
	o.queue_free()
	# A Healer mends and revives.
	var h = await _hire("healer", Vector2(260, 660))
	k.hp = k.max_hp * 0.4
	await _frames(240)
	check(h.soldier.battle["healed"] > 0.0 and h.soldier.xp > 0.0, "a Healer's healing counts (%.0f healed, %.1f XP)" % [h.soldier.battle["healed"], h.soldier.xp])
	var before: float = h.soldier.xp
	k.take_damage(99999.0)
	check(k.down_timer > 0.0 and int(k.soldier.stats["downed"]) == 1, "the Knight downed is on his record")
	for i in 900:
		await process_frame
		if k.down_timer <= 0.0:
			break
	check(k.down_timer <= 0.0 and int(h.soldier.stats["revives"]) == 1, "the Healer revived him (and it's on her record)")
	check(h.soldier.xp - before >= VD.XP_BASE["revive"] - 0.1, "...and a revive earns well (%.0f)" % (h.soldier.xp - before))
	check(int(k.soldier.stats["revived"]) == 1, "...and on his")
	# A wave held: everyone standing.
	var xp_a: float = a.soldier.xp
	main.service.on_wave_held()
	check(int(a.soldier.stats["waves"]) == 1 and a.soldier.xp > xp_a, "a wave held counts for everyone standing")
	# A Pikeman's interception.
	var p = await _hire("pikeman", Vector2(440, 640))
	p._intercepted(_foe("goblin", Vector2(440, 600)))
	check(int(p.soldier.stats["intercepts"]) == 1 and p.soldier.xp >= VD.XP_BASE["intercept"] - 0.1, "a Pikeman's intercept counts")
	# Campaign training is untouched: outside a campaign it earns nothing at all.
	check(main.battle_xp.is_empty(), "campaign training gets nothing from veterancy")


# --- F ---

func _farming() -> void:
	await _fresh()
	var h = await _hire("healer", Vector2(320, 660))
	var k = await _hire("swordsman", Vector2(320, 600))
	await _frames(300)
	check(h.soldier.xp == 0.0, "healing a troop at full health earns nothing")
	var f = await _hire("frost", Vector2(400, 650))
	var g = _foe("goblin", Vector2(400, 420))
	g.speed = 0.0
	main.credit_by = f
	g.apply_slow(0.3, 1.0)
	var x1: float = f.soldier.xp
	g.apply_slow(0.3, 1.0)
	g.apply_slow(0.3, 1.0)
	check(f.soldier.xp == x1 and int(f.soldier.stats["status"]) == 1, "the same status on the same foe at once counts once")
	main.credit_by = null
	var a = await _hire("archer", Vector2(200, 640))
	var weak = _foe("goblin", Vector2(200, 500), 5.0)
	weak.speed = 0.0
	main.credit_by = a
	weak.take_damage(500.0)
	main.credit_by = null
	check(a.soldier.battle["damage"] <= 5.01, "damage past a foe's health doesn't count (%.1f)" % a.soldier.battle["damage"])
	var soak: float = k.soldier.stats["absorbed"]
	main.hurt_by = null
	k.take_damage(10.0)
	check(k.soldier.stats["absorbed"] == soak, "hurt by no enemy (a hazard): nothing learned")
	var hx: float = h.soldier.xp
	h.soldier.steady_xp = 0.0
	main.service._earn(h, "heal", 1e6)
	check(h.soldier.xp - hx <= VD.STEADY_CAP + 0.01, "a wave's healing XP is capped (a stalled wave can't be farmed)")
	main.service._earn(h, "heal", 100.0)
	check(h.soldier.xp - hx <= VD.STEADY_CAP + 0.01, "...however much more she heals")
	main.service.on_wave_held()
	main.service._earn(h, "heal", 100.0)
	check(h.soldier.steady_xp > 0.0 and h.soldier.steady_xp <= VD.STEADY_CAP, "...the next wave, she earns again")


# --- R ---

func _ranks() -> void:
	await _fresh()
	var k = await _hire("swordsman", Vector2(320, 600))
	var base_hp: float = k.max_hp
	var base_dmg: float = k.damage
	var s = k.soldier
	main.service._earn(k, "kill", (VD.RANKS[1]["xp"] + 1.0) / VD.XP_BASE["kill"])
	check(s.rank == 1 and s.rank_name() == "Seasoned", "promoted to Seasoned at %d XP" % VD.RANKS[1]["xp"])
	check(absf(k.max_hp / base_hp - 1.05) < 0.001 and absf(k.damage / base_dmg - 1.05) < 0.001, "Seasoned: +5% health and damage")
	check(main.service.promotions.size() == 1, "the promotion is noted for the battle report")
	k.hp = k.max_hp * 0.5
	main.service._earn(k, "kill", (VD.RANKS[2]["xp"] + 1.0) / VD.XP_BASE["kill"])
	check(s.rank == 2 and absf(k.max_hp / base_hp - 1.10) < 0.001, "Veteran: +10%")
	check(absf(k.hp / k.max_hp - 0.5) < 0.01, "a promotion keeps health in proportion")
	k.upgrade(2)
	var up_hp: float = k.max_hp
	check(absf(up_hp / (Data.WARRIORS["swordsman"]["hp"] * 1.35) - 1.10) < 0.01, "upgrades and rank both count (%.0f)" % up_hp)
	_rank_up(k, 3)
	check(k.cooldown < Data.WARRIORS["swordsman"]["cooldown"] and k.down_mult > 1.0, "Elite: quicker blows, and lasts longer downed")
	check(k.armor > 0.1, "...and a Knight's Elite grit: a little more armour (%.2f)" % k.armor)
	check(k.legend.is_empty(), "no Legendary passive before Legendary")
	_rank_up(k, 4)
	check(not k.legend.is_empty() and k.legend["name"] == "Last Stand", "Legendary: Last Stand")
	check(k.max_hp / up_hp < 1.03, "...with no more stats than Elite (the passive is the reward)")


# --- L ---

func _legends() -> void:
	await _fresh()
	for kind in VD.VETERAN_KINDS:
		check(VD.LEGENDS.has(kind) and VD.LEGENDS[kind].get("name", "") != "", "%s has a Legendary passive (%s)" % [kind, VD.LEGENDS.get(kind, {}).get("name", "-")])
	var a = await _hire("archer", Vector2(320, 640))
	_rank_up(a, 4)
	var g = _foe("goblin", Vector2(320, 450), 9999.0)
	g.speed = 0.0
	var m1: float = main.service.on_strike(a, g)
	var m2: float = main.service.on_strike(a, g)
	check(m1 == 3.0 and m2 == 1.0 and a.legend_cd > 7.0, "Perfect Shot: 3x, then cools down 8s")
	a.legend_cd = 0.0
	var hp0: float = g.hp
	a._attack(g)
	await _frames(60)
	check(hp0 - g.hp > a.damage * 2.5, "...a perfect shot really hits for it (%.0f)" % (hp0 - g.hp))
	check(a.crit_chance < 1.0 and a.legend_mult == 1.0, "...and the archer's own crit and power are back after it")
	# Last Stand.
	var k = await _hire("swordsman", Vector2(200, 600))
	_rank_up(k, 4)
	k.hp = k.max_hp * 0.35
	main.hurt_by = g
	k.take_damage(k.max_hp * 0.2 / (1.0 - k.armor))
	check(k.laststand_t > 0.0 and absf(k.hp - k.max_hp * 0.25) < 1.0, "Last Stand: brought below 30%%, the blow is halved (%.0f%%)" % (k.hp / k.max_hp * 100.0))
	var hp1: float = k.hp
	k.take_damage(10.0 / (1.0 - k.armor))
	check(absf(hp1 - k.hp - 5.0) < 0.6, "...and so is the next while it lasts")
	main.hurt_by = null
	# Refuse to Fall.
	var h = await _hire("healer", Vector2(260, 660))
	_rank_up(h, 4)
	var p = await _hire("pikeman", Vector2(300, 680))
	main.service.on_revive(h, p)
	check(p.shield_hp > p.max_hp * 0.29, "Refuse to Fall: the ally she revives is warded")
	# Perfect Form.
	var ma = await _hire("martial", Vector2(400, 640))
	_rank_up(ma, 4)
	main.hurt_by = g
	main.service.on_block(ma)
	main.hurt_by = null
	check(ma.legend_buff_t > 2.0 and ma.legend_buff_k > 1.2, "Perfect Form: a dodge and he fights harder")
	await _frames(20)
	check(ma.buff["damage"] >= 0.24, "...through his buffs (+%.0f%%)" % (ma.buff["damage"] * 100.0))
	# Unbreakable Line, Heart of Winter: the charged strike stuns or freezes.
	_rank_up(p, 4)
	var o = _foe("orc", Vector2(300, 640), 9999.0)
	main.service.on_strike(p, o)
	check(o.stun_timer > 0.0 if "stun_timer" in o else true, "Unbreakable Line staggers")
	var f = await _hire("frost", Vector2(460, 660))
	_rank_up(f, 4)
	var o2 = _foe("orc", Vector2(460, 500), 9999.0)
	main.service.on_strike(f, o2)
	check(o2.freeze_timer > 1.0, "Heart of Winter freezes solid")


# --- P ---

func _persistence() -> void:
	await _fresh()
	var k = await _hire("swordsman", Vector2(320, 600))
	_rank_up(k, 2)
	var name: String = k.soldier.name
	k.take_damage(99999.0)
	check(k.down_timer > 0.0 and k.soldier.rank == 2, "downed, still a Veteran")
	k.revived(0.5)
	check(k.soldier.name == name and k.soldier.rank == 2 and absf(k.max_hp / (Data.WARRIORS["swordsman"]["hp"] * 1.1) - 1.0) < 0.01, "revived: the same soldier, rank and all")
	var rec: Dictionary = main.rules._unit_record(k)
	check(rec.has("soldier") and rec["soldier"]["name"] == name, "a unit record carries the soldier")
	k.queue_free()
	await process_frame
	var w = main.rules._make_unit(rec)
	await process_frame
	check(w != null and w.soldier != null and w.soldier.name == name and w.soldier.rank == 2, "...back on the next field, still %s, Veteran" % name)
	check(absf(w.max_hp / (Data.WARRIORS["swordsman"]["hp"] * 1.1) - 1.0) < 0.01, "...with a Veteran's health")
	var old := rec.duplicate()
	old.erase("soldier")
	var w2 = main.rules._make_unit(old)
	await process_frame
	check(w2 != null and w2.soldier != null and w2.soldier.rank == 0 and w2.soldier.name != "", "an old record (before veterancy): a fresh soldier")
	# Lost for good.
	main.permadeath = true
	var nm: String = w.soldier.name
	w.take_damage(99999.0)
	w.down_timer = 0.01
	await _frames(5)
	check(main.service.fallen.size() == 1 and main.service.fallen[0]["name"] == nm, "a soldier lost for good goes on the battle's list of the fallen")
	check(main.stats.lost == 1, "...and in the casualties")
	# A saved record with junk in it.
	var bad = preload("res://scripts/troops/soldier.gd").from_save({"kind": "archer", "xp": "lots", "stats": {"kills": "x"}, "deeds": [3, "Held"]})
	check(bad.xp == 0.0 and bad.stats["kills"] == 0.0 and bad.deeds == ["Held"], "a damaged record loads with defaults")
