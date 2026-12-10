extends SceneTree
## Beacon Towers, concealment and detection, and Runic Gateways (game/beacons.gd,
## game/detection.gd, game/gateways.gd).
## Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/beacon_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## U  Unlocks: in the campaign the Gateway comes with the Mage Conclave, the Beacon with
##    Sable Crossing secured; since Phase 7 both are open in Classic and Freeplay (placeable,
##    hotkeys 9 and 0), but not in the Tutorial
## H  Hidden foes: can't be targeted until found; found by a troop close by, by being
##    struck, by attacking, in a Beacon's light (a deeper one needs Piercing Light) and
##    always in the Light of the Dawn; drawn faint while hidden
## B  Beacon: Revealing Beacon Marks foes in its light; Farsight sharpens the scout report
##    (two beacons don't add up); Rallying Flame; Eternal Flame hallows ground
## G  Gateway: auto-link, crossing (post moved, out of reach on the way), no crossing back
##    at once, a gateway broken mid-crossing lets troops out where they went in, transit
##    mending once in a while, Eternal Gate holds once, Displacement spares bosses
## X  Phase 2 balance fixes: damage cuts stack only to Warrior.DEFENSE_CAP (one statue's
##    unchanged); Guiding Light helps only troops posted in the beacon's radius; the
##    Gateway's repel keeps its own 5s beat once Forced Displacement is bought

const Data = preload("res://scripts/data/data.gd")
const CD = preload("res://scripts/data/campaign_data.gd")
const Detection = preload("res://scripts/game/detection.gd")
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
	root.get_node("Campaign").save_path = "user://beacon_test.cfg"
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		only = args[0]
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _secs(s: float) -> void:
	await _frames(int(s * 60.0))


func _on(s: String) -> bool:
	return only == "" or s in only


func _run() -> void:
	seed(7)
	if _on("U"):
		await _unlocks()
	if _on("H"):
		await _hidden()
	if _on("B"):
		await _beacon()
	if _on("G"):
		await _gateway()
	if _on("X"):
		await _fixes()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://beacon_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://beacon_test.cfg"))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _fresh(open := true) -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	main.expansion_open = open
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("normal")
	main.gold = 99999
	await _frames(2)


func _hire(kind: String, at: Vector2, tiers := [0, 0, 0, 0]):
	main.placing_type = kind
	main.hiring.hire_at(at)
	main.placing_type = ""
	main.selected = null
	var all: Array = main.battlefield.get_warriors().filter(func(w): return w.kind == kind)
	if all.is_empty():
		return null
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


func _hide(e, level := 1) -> void:
	e.concealed = true
	e.conceal_level = level
	e.revealed_t = 0.0


# --- U ---

func _unlocks() -> void:
	await _fresh(false)
	check(main.missions.allowed("beacon") and main.missions.allowed("gateway"), "Classic: the Beacon Tower and the Runic Gateway are open (Phase 7)")
	check(main.missions.allowed("tower"), "...the old emplacements as before")
	main.placing_type = "beacon"
	main.hiring.hire_at(Vector2(300, 600))
	main.placing_type = ""
	check(main.battlefield.get_warriors().filter(func(w): return w.kind == "beacon").size() == 1, "...and a Beacon can be placed")
	main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("freeplay")
	await _frames(2)
	check(main.missions.allowed("beacon") and main.missions.allowed("gateway"), "Freeplay: both open")
	main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("tutorial")
	await _frames(2)
	check(not main.missions.allowed("beacon") and not main.missions.allowed("gateway") and main.missions.lock_note("beacon") == "Not in the Tutorial",
			"the Tutorial: neither, so it teaches as before")
	check((CD.FACTIONS["spires"]["unlocks"] as Array).has("gateway"), "the Mage Conclave brings the Runic Gateway")
	check(CD.MILESTONE_UNLOCKS.get("beacon", "") == "sable", "the Beacon Tower comes with Sable Crossing secured")
	var c = root.get_node("Campaign")
	check(c.lock_reason("beacon").contains("Sable"), "...and its lock says so (%s)" % c.lock_reason("beacon"))
	check(not c._earned("beacon"), "...not earned on a new campaign")


# --- H ---

func _hidden() -> void:
	await _fresh()
	var archer = _hire("swordsman", Vector2(120, 700))
	archer.reserve = true   # (stays put: a shot landing on it would find it)
	var e = _foe("orc", Vector2(120, 470))
	_hide(e)
	await _secs(0.5)
	check(Detection.hidden(e), "a concealed foe far from everyone stays hidden")
	check(not archer._is_valid(e), "...and can't be targeted")
	check(e.modulate.a < 0.5, "...drawn faint (%.2f)" % e.modulate.a)
	var sw = _hire("swordsman", Vector2(120, 520))
	sw.reserve = true
	await _secs(0.5)
	check(not Detection.hidden(e), "a troop close by finds it")
	check(archer._is_valid(e), "...and then it can be targeted")
	check(is_equal_approx(e.modulate.a, 1.0), "...drawn plain again")
	sw.queue_free()
	await _secs(2.5)
	check(Detection.hidden(e), "out of sight again, it hides again")
	e.take_damage(1.0)
	check(not Detection.hidden(e), "struck, it's found")
	await _secs(2.5)
	e.last_foe_t = 2.0   # (busy with a troop: committed to an attack)
	await _secs(0.3)
	check(not Detection.hidden(e), "attacking, it's found")
	e.fighting = false
	await _secs(2.5)
	# A Beacon's light.
	var b = _hire("beacon", Vector2(300, 640))
	var f = _foe("orc", Vector2(300, 520))
	_hide(f, 2)
	await _secs(0.6)
	check(Detection.hidden(f), "a deep concealment hides from a plain Beacon")
	b.tiers = [2, 0, 0, 0]
	b._apply_upgrades()
	await _secs(0.6)
	check(not Detection.hidden(f), "...Piercing Light finds it")
	check(f.revealed_t > Detection.FOUND, "...and keeps it found longer (%.1fs)" % f.revealed_t)
	var g = _foe("orc", Vector2(300, 540))
	_hide(g, 9)
	b.tiers = [4, 0, 0, 0]
	b._apply_upgrades()
	await _secs(0.6)
	check(main.beacons.dawn_at(g.position), "Light of the Dawn reaches it")
	check(not Detection.hidden(g), "...and nothing hides in it, however deep")


# --- B ---

func _beacon() -> void:
	await _fresh()
	main.wave_active = true   # (its light Marks foes in a wave)
	var b = _hire("beacon", Vector2(300, 640), [3, 0, 0, 0])
	var e = _foe("orc", Vector2(300, 540))
	await _secs(0.6)
	check(e.mark > 0.0 and e.mark_t > 0.0, "Revealing Beacon Marks a foe in its light (%.2f)" % e.mark)
	var hp0: float = e.hp
	var sw = _hire("swordsman", Vector2(300, 570))
	await _secs(1.0)
	check(e.hp < hp0, "...troops strike the Marked foe")
	var far = _foe("orc", Vector2(300, 640 - b.attack_range - 140))
	await _secs(0.6)
	check(far.mark_t <= 0.0, "...not one out of its light")
	# Farsight.
	b.tiers = [0, 2, 0, 0]
	b._apply_upgrades()
	var b2 = _hire("beacon", Vector2(500, 640), [0, 2, 0, 0])
	await _secs(0.6)
	check(int(main.intel.bonus_sources.get("beacon", 0)) == 2, "Farsight sharpens the scout report, two beacons not adding up (%s)" % main.intel.bonus_sources.get("beacon"))
	b2.queue_free()
	b.tiers = [0, 0, 2, 0]
	b._apply_upgrades()
	await _secs(0.6)
	check(main.beacons.reform_k([sw]) > 1.0, "Rallying Flame: formations in its radius re-form sooner (x%.1f)" % main.beacons.reform_k([sw]))
	b.tiers = [0, 0, 0, 4]
	b._apply_upgrades()
	await _secs(0.6)
	check(main.beacons.hallowed(b.position + Vector2(0, -40)), "Eternal Flame hallows the ground in its light")
	check(not main.beacons.hallowed(b.position + Vector2(0, -b.attack_range - 120)), "...not beyond it")


# --- G ---

func _gateway() -> void:
	await _fresh()
	var a = _hire("gateway", Vector2(150, 700))
	var c = _hire("gateway", Vector2(500, 560))
	await _secs(0.3)
	check(main.gateways.linked(a) == c and main.gateways.linked(c) == a, "two gateways link up on their own")
	var sw = _hire("swordsman", Vector2(200, 720))
	sw.hp = sw.max_hp * 0.5
	main.orders.disengage([sw])
	check(main.gateways.send([sw]) == 1, "Through Gateway: off it goes")
	var seen_out := false
	for i in 240:
		await process_frame
		if sw.in_transit:
			seen_out = true
			check(not sw.is_active() and not sw.visible, "...out of the fight while it crosses")
			break
	check(seen_out, "...it reaches the gateway and crosses")
	await _secs(2.0)
	check(not sw.in_transit and sw.position.distance_to(c.position) < 90.0, "...and steps out by the other one (%.0f away)" % sw.position.distance_to(c.position))
	check(sw.post.distance_to(sw.position) < 1.0, "...its post moved there")
	check(main.hiring._clamp_post(sw.position) == sw.position, "...inside the deployment area")
	# No crossing straight back.
	main.gateways.send([sw])
	await _secs(1.0)
	check(not sw.in_transit and main.gateways.busy(sw), "no crossing straight back (waits out the cooldown)")
	await _secs(6.0)
	check(sw.position.distance_to(a.position) < 90.0, "...then it can (%.0f from the first)" % sw.position.distance_to(a.position))
	# Broken mid-crossing.
	c.tiers = [0, 0, 0, 0]
	a.ext["prep"] = 10.0
	main.gateways.send([sw])
	for i in 300:
		await process_frame
		if sw.in_transit:
			break
	c.take_damage(99999.0)
	await _secs(0.3)
	check(not sw.in_transit and sw.visible and sw.position.distance_to(a.position) < 90.0, "a gateway broken mid-crossing lets the troop out where it went in")
	# Mending, once in a while.
	await _fresh()
	a = _hire("gateway", Vector2(150, 700), [0, 0, 3, 0])
	c = _hire("gateway", Vector2(500, 560), [0, 0, 3, 0])
	sw = _hire("swordsman", Vector2(160, 730))
	sw.hp = sw.max_hp * 0.5
	await _secs(0.3)
	main.gateways.send([sw])
	await _secs(4.0)
	check(sw.hp > sw.max_hp * 0.6, "Ward III mends a troop crossing (%.0f%%)" % (sw.hp / sw.max_hp * 100.0))
	check(sw.shield_hp > 0.0, "...and the Ward path wards it on arrival")
	await _secs(6.0)
	sw.hp = sw.max_hp * 0.5
	var once: float = sw.hp
	main.gateways.send([sw])
	var crossed := false
	for i in 400:
		await process_frame
		crossed = crossed or sw.in_transit
		if crossed and not sw.in_transit:
			break
	check(crossed and sw.position.distance_to(a.position) < 90.0 and sw.hp - once < 2.0,
			"...but not again soon after (no healing loop: %.0f -> %.0f stepping out)" % [once, sw.hp])
	# Eternal Gate.
	c.tiers = [0, 4, 0, 0]
	c._apply_upgrades()
	c.take_damage(999999.0)
	check(not c.broken and c.hp >= 1.0, "Eternal Gate holds at 1 health")
	c.take_damage(999999.0)
	check(c.broken, "...but only once a while")
	# Displacement.
	main.wave_active = true
	a.tiers = [0, 0, 0, 3]
	a._apply_upgrades()
	var orc = _foe("orc", a.position + Vector2(0, -50))
	var boss = _foe("ogre", a.position + Vector2(30, -50))
	boss.boss = true
	var o0: Vector2 = orc.position
	var b0: Vector2 = boss.position
	await _secs(0.6)
	check(orc.position.distance_to(o0) > 20.0, "Forced Displacement throws a foe back (%.0f)" % orc.position.distance_to(o0))
	check(boss.position.distance_to(b0) < 1.0, "...never a boss")
	main.wave_active = false


# --- X ---

func _fixes() -> void:
	await _fresh()
	var Warrior = load("res://scripts/troops/warrior.gd")
	# Damage cuts: a statue alone keeps its value; statue + beacon + gateway + a guard
	# would go past the cap, and don't.
	var sw = _hire("swordsman", Vector2(300, 650))
	var st = _hire("statue", Vector2(330, 660), [0, 0, 4, 0])
	sw._update_buffs()
	var alone: float = sw.buff["defense"]
	check(is_equal_approx(alone, 0.24), "one War Statue's cut is unchanged (%.2f)" % alone)
	var bc = _hire("beacon", Vector2(270, 660))
	var gt = _hire("gateway", Vector2(300, 690))
	bc.aura["defense"] = 0.1
	gt.aura["defense"] = 0.1
	sw.syn_boost["guard"] = [0.7, 5.0]
	sw._update_buffs()
	var raw: float = (1.0 - 0.44) * 0.7
	check(sw.buff["defense"] <= Warrior.DEFENSE_CAP + 0.001 and is_equal_approx(sw.cut_taken(), 1.0 - Warrior.DEFENSE_CAP),
			"stacked cuts stop at %d%% (%.0f%% would get through uncapped, %.0f%% does)" % [roundi(Warrior.DEFENSE_CAP * 100), raw * 100, sw.cut_taken() * 100])
	sw.syn_boost.erase("guard")
	st.queue_free()
	bc.queue_free()
	gt.queue_free()
	# Guiding Light: only troops posted in the beacon's radius.
	await _fresh()
	main.wave_active = true
	var b = _hire("beacon", Vector2(300, 640), [3, 0, 3, 0])
	check(main.interactions.has(b, "guiding_light"), "Revealing III + Rallying III wakes Guiding Light")
	var e = _foe("orc", Vector2(300, 560))
	var near = _hire("swordsman", Vector2(310, 600))
	_hire("swordsman", Vector2(450, 700))
	var far = main.battlefield.get_warriors().filter(func(w): return w.kind == "swordsman" and w != near)[0]
	far.set_post(b.position + Vector2(b.attack_range + 120.0, 0))
	far.position = e.position + Vector2(0, 30)   # (fighting it, but posted far away)
	await _secs(0.6)
	check(e.mark_t > 0.0 and e.mark_guide, "...the beacon Marks the foe as guided")
	main.credit_by = near
	var hit_near: float = main.interactions.react_hit(e, 100.0, "physical")
	main.credit_by = far
	var hit_far: float = main.interactions.react_hit(e, 100.0, "physical")
	main.credit_by = null
	var plain: float = 100.0 * (1.0 + e.mark)
	check(is_equal_approx(hit_near, plain * 1.1), "...a troop posted in its radius hits 10%% harder (%.1f)" % hit_near)
	check(is_equal_approx(hit_far, plain), "...one posted outside it gets only the Mark (%.1f)" % hit_far)
	main.wave_active = false
	# Gateway: Spatial Distortion's repel keeps its 5s beat with Forced Displacement.
	await _fresh()
	main.wave_active = true
	var g = _hire("gateway", Vector2(300, 640), [0, 0, 0, 3])
	check(g.ext.has("repel") and g.ext.has("displace"), "Displacement III keeps the Tier II repel")
	var foe = _foe("orc", g.position + Vector2(0, -40))
	var repels := 0
	var displaces := 0
	var gid: int = g.get_instance_id()
	var last_r := 0.0
	var last_d := 0.0
	for i in int(10.5 * 60.0):
		await process_frame
		if foe.position.distance_to(g.position) > 40.0:
			foe.position = g.position + Vector2(0, -40)   # (back in reach for the next beat)
		var r: float = float(main.gateways._repel_t.get(gid, 0.0))
		var d: float = float(main.gateways._push_t.get(gid, 0.0))
		if r > last_r + 1.0:
			repels += 1
		if d > last_d + 1.0:
			displaces += 1
		last_r = r
		last_d = d
	check(repels >= 2 and displaces == 2, "...it repels every 5s (%d times in 10.5s) beside the 10s displace (%d)" % [repels, displaces])
	main.wave_active = false
