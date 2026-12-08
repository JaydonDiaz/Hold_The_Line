extends SceneTree
## Phase 3's regional terrain (docs/expansion_roadmap.md, spec section 14;
## scripts/field/terrain.gd, scripts/data/terrain_data.gd). Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/regions_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## N  Off by default: Classic's meadow and a campaign map without terrain_open have none;
##    every map's features load with it on, and every lane still reaches the castle
## A  Ashwatch: a burning foe lights the grass; it spreads (smouldering first); flames hurt
##    troops and set foes burning; troops step out; frost puts it out; the brazier fires the
##    far field once a wave, only in a wave
## S  Stonehollow: the boulders block the west way; no rockfall while they stand; blasts
##    break them, or charges (paid, ringed) do; then rocks fall (shown first, troops step
##    out), block a while and clear; never both ways at once
## G  Greenwood: a foe in a thicket is hidden till found; a troop in one can't be picked out
##    from afar (but can close by) and strikes harder
## M  Mercy Vale: sacred ground heals, lifts healing, slows a downed troop's death; foes
##    defile it (undead faster): then it hurts and healing's halved; a Healer cleanses it
## D  Deepdelve: the lever sends a cart (rails glow first): foes on the rails hit and thrown,
##    troops step off; a powder seam fizzes, blows and leaves rubble a while
## F  Sable Crossing: the floodgate lever floods the ford after a warning (foes in it swept
##    back, troops step out); then nothing crosses there; it drains; it has to refill
## L  The Monastery: ledges (harder blows, softer blows taken); knocked back on the steps a
##    foe tumbles; at a chasm's edge it goes over (a boss clambers back)
## C  The Free Cities: the winch raises the drawbridge (shown, then blocked) and lowers it;
##    the street gate shuts; nothing may close the last way through
## R  The Arcane Spires: a rift swirls, opens and carries a foe across (not a boss); unstable
##    ground crackles then flares (both sides hurt, hidden foes shown); a surge lifts
##    spellcasters; on the dead stone no spell starts
## W  Dawnspire: a broken tower worn by blasts cracks (its fall shown), comes down (hurting
##    those under it) and leaves rubble; a stomp shakes it; corrupted ground saps troops and
##    hurries foes; the walls' stones are ringed before they land
## X  Freeplay's Sandbox: its Battlefield choice puts the field on a region's map with its
##    terrain on (troops moved off blocked ground), and back on the open meadow; a new
##    battle afterwards has none

const Data = preload("res://scripts/data/data.gd")
const TD = preload("res://scripts/data/terrain_data.gd")
const Maps = preload("res://scripts/campaign/maps.gd")
const Detection = preload("res://scripts/game/detection.gd")
const SAVE := "user://regions_test.cfg"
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


func _secs(s: float) -> void:
	await _frames(int(s * 60.0))


func _on(s: String) -> bool:
	return only == "" or s in only


func _run() -> void:
	seed(5)
	for s in ["N", "A", "S", "G", "M", "D", "F", "L", "C", "R", "W", "X"]:
		if _on(s):
			await call("_" + s.to_lower())
	if main != null:
		main.free()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## A battle on `map_id` with its terrain on (or off).
func _fresh(map_id := "", on := true) -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("normal")
	main.gold = 99999
	main.wave_active = true
	main.wave = 1
	main.spawn_queue.clear()
	main.terrain_open = on
	main.map_id = map_id
	var map: Dictionary = Maps.get_map(map_id)
	main.paths.set_map(map)
	main.hazards.setup(main, map, {})
	# A foe standing far off, so the wave doesn't end with the field empty.
	var keep = _foe("orc", Vector2(main.FIELD_W * 0.5, 40))
	keep.max_hp = 1e7
	keep.hp = 1e7
	main.terrain.setup(main, map_id)
	await _frames(2)


func P(x: float, y: float) -> Vector2:
	return main.terrain._p([x, y])


func _hire(kind: String, at: Vector2):
	main.placing_type = kind
	main.hiring.hire_at(at)
	main.placing_type = ""
	main.selected = null
	var all: Array = main.battlefield.get_warriors().filter(func(w): return w.kind == kind)
	if all.is_empty():
		return null
	var w = all[all.size() - 1]
	w.build_left = 0.0
	w.position = at
	w.post = at
	w.hp = w.max_hp
	w.move_mode = "hold"
	return w


func _foe(kind: String, at: Vector2, still := true):
	main.waves._spawn_enemy(kind, 1, at)
	var e = main.enemy_layer.get_child(main.enemy_layer.get_child_count() - 1)
	e.position = at
	if still:
		e.speed = 0.0
	return e


# --- N ---

func _n() -> void:
	await _fresh("", true)
	check(not main.terrain.active(), "N  Classic's open meadow has no regional terrain")
	await _fresh("ashwatch_ridge", false)
	check(not main.terrain.active() and not main.terrain.visible, "N  a regional map with the terrain off has none")
	var hurt := 0.0
	var e = _foe("orc", P(320, 200))
	e.max_hp = 9999.0
	e.hp = 9999.0
	e.apply_burn(10.0, 5.0)
	await _secs(1.0)
	check(main.terrain.fire.is_empty(), "N  ...a burning foe in its grass lights nothing")
	for id in TD.FIELDS:
		await _fresh(id)
		check(main.terrain.active() and main.terrain.feats.size() == (TD.FIELDS[id] as Array).size(), "N  %s: its %d features load" % [id, (TD.FIELDS[id] as Array).size()])
		check(main.terrain._way_open(), "N  ...and every lane still reaches the castle")
		check(main.hud.message_label.text == TD.NOTES[id], "N  ...its ground is explained as the battle starts (%s)" % main.hud.message_label.text.left(40))


# --- A ---

func _a() -> void:
	await _fresh("ashwatch_ridge")
	var tr = main.terrain
	check(not tr.grass.is_empty(), "A  Ashwatch Ridge has dry grass (%d patches of it)" % tr.grass.size())
	var at := P(320, 215)
	var e = _foe("orc", at)
	e.max_hp = 9999.0
	e.hp = 9999.0
	e.apply_burn(10.0, 6.0)
	await _secs(0.4)
	var cell: Vector2i = tr._cell(at)
	check(tr.fire.has(cell), "A  a burning foe in the grass sets it alight")
	await _secs(0.4)
	var n_warn := 0
	for c in tr.fire:
		if tr.fire[c]["s"] == "warn":
			n_warn += 1
	check(tr.fire[cell]["s"] == "burn" and n_warn > 0, "A  ...it spreads: the grass beside it smoulders first (%d)" % n_warn)
	await _secs(1.5)
	var burning: int = tr.fire.values().filter(func(f): return f["s"] == "burn").size()
	check(burning > 3, "A  ...then catches (%d alight)" % burning)
	var foe2 = _foe("orc", tr._centre(cell + Vector2i(1, 0)))
	foe2.max_hp = 9999.0
	foe2.hp = 9999.0
	foe2.burn_timer = 0.0
	await _secs(0.6)
	check(foe2.burn_timer > 0.0, "A  a foe in the flames is set burning")
	# A troop in it steps out.
	await _fresh("ashwatch_ridge")
	tr = main.terrain
	var spot := P(160, 475)
	var w = _hire("swordsman", spot)
	tr.ignite(spot, 30.0)
	var hp0: float = w.hp
	await _secs(1.0)
	check(w.hp < hp0, "A  flames hurt a troop in them (%.0f)" % (hp0 - w.hp))
	await _secs(2.0)
	check(not tr.burning_at(w.position), "A  ...and it steps out of them")
	# Frost puts it out.
	await _fresh("ashwatch_ridge")
	tr = main.terrain
	at = P(200, 215)
	tr.ignite(at, 30.0)
	await _secs(0.8)
	var f2 = _foe("orc", at)
	f2.max_hp = 9999.0
	f2.hp = 9999.0
	f2.apply_freeze(1.0)
	await _frames(2)
	check(not tr.burning_at(at) and tr.fire[tr._cell(at)]["s"] == "wet", "A  frost puts the fire out (and it won't burn there again)")
	# The brazier.
	await _fresh("ashwatch_ridge")
	tr = main.terrain
	var b: Dictionary = tr.feat("brazier")
	main.wave_active = false
	check(tr.click(tr._p(b["at"])) and tr.fire.is_empty(), "A  the brazier can't be fired between waves")
	main.wave_active = true
	tr.click(tr._p(b["at"]))
	await _frames(2)
	check(tr.fire.has(tr._cell(tr._p(b["aim"]))), "A  clicked in a wave, it hurls fire into the far field")
	var n0: int = tr.fire.size()
	tr.fire.clear()
	tr.click(tr._p(b["at"]))
	check(tr.fire.is_empty(), "A  ...once a wave")


# --- S ---

func _s() -> void:
	await _fresh("stonehollow_quarry")
	var tr = main.terrain
	var left: Dictionary = tr.feat("left")
	var right: Dictionary = tr.feat("right_fall")
	var gap: Vector2 = tr._rect(left["rect"]).get_center()
	check(main.paths.blocked(gap, 10.0), "S  the boulders block the west way")
	right["cd"] = 0.0
	await _secs(1.0)
	check(right["state"] == "", "S  ...and no rocks fall on the east way while they stand")
	tr.blast(gap, 40.0, "physical", 200.0)
	check(float(left["hp"]) == float(left["k"]["hp"]), "S  a blade or an arrow doesn't break stone")
	tr.blast(gap, 40.0, "explosive", 300.0)
	await _frames(3)
	check(left["state"] == "gone" and not main.paths.blocked(gap, 10.0), "S  blasts break them: the west way opens")
	# Charges.
	await _fresh("stonehollow_quarry")
	tr = main.terrain
	left = tr.feat("left")
	gap = tr._rect(left["rect"]).get_center()
	var e = _foe("orc", gap + Vector2(0, -40))
	var g0: int = main.gold
	tr.click(gap)
	check(main.gold == g0 - int(left["k"]["cost"]) and float(left["fuse"]) > 0.0, "S  click them: charges set (%dg), fused" % int(left["k"]["cost"]))
	var hp0: float = e.hp
	await _secs(1.0)
	check(left["state"] == "up" and e.hp == hp0, "S  ...nothing yet while the ring shows")
	await _secs(2.3)
	check(left["state"] == "gone" and e.hp < hp0, "S  ...then they go up (a foe near is hurt) and the way's clear")
	# Rockfalls, once the west way is open.
	right = tr.feat("right_fall")
	var lf: Dictionary = tr.feat("left_fall")
	lf["cd"] = 999.0
	right["cd"] = 0.0
	var r: Rect2 = tr._rect(right["rect"])
	var w = _hire("swordsman", r.get_center() + Vector2(0, 10))
	await _frames(3)
	check(right["state"] == "warn" and not main.paths.blocked(r.get_center(), 10.0), "S  rocks come down on the east way: dust and a shadow first")
	await _secs(2.6)
	check(right["state"] == "down" and main.paths.blocked(r.get_center(), 10.0), "S  ...then they block it")
	check(not r.has_point(w.position), "S  ...the troop under them stepped out in time")
	lf["cd"] = 0.0
	await _secs(0.5)
	check(lf["state"] == "", "S  ...and none fall on the west way while the east is blocked")
	right["t"] = 0.05
	lf["cd"] = 999.0
	await _frames(5)
	check(right["state"] == "" and not main.paths.blocked(r.get_center(), 10.0), "S  ...in time they're cleared")


# --- G ---

func _g() -> void:
	await _fresh("greenwood_roads")
	var tr = main.terrain
	var th: Rect2 = tr._rect(tr.feat("mid")["rect"])
	var e = _foe("orc", th.get_center())
	await _secs(0.5)
	check(e.concealed and Detection.hidden(e), "G  a foe in a thicket is hidden")
	e.position = th.get_center() + Vector2(0, th.size.y)
	await _secs(0.5)
	check(not e.concealed, "G  ...and seen again once out of it")
	var low: Rect2 = tr._rect(tr.feat("low_w")["rect"])
	var w = _hire("archer", low.get_center())
	var far = _foe("skeleton_archer", low.get_center() + Vector2(0, -160))
	var near = _foe("orc", low.get_center() + Vector2(40, -20))
	check(w.unseen_by(far, 300.0) and not w.unseen_by(near, 300.0), "G  a troop in a thicket can't be picked out from afar, only close by")
	check(main.terrain.power_k(w) > 1.15, "G  ...and strikes harder from cover (x%.2f)" % main.terrain.power_k(w))
	var out = _hire("archer", P(320, 660))
	check(not out.unseen_by(far, 300.0) and main.terrain.power_k(out) == 1.0, "G  out of the thicket, nothing")


# --- M ---

func _m() -> void:
	await _fresh("mercy_fields")
	var tr = main.terrain
	var sh: Dictionary = tr.feat("west")
	var at: Vector2 = tr._p(sh["at"])
	var w = _hire("swordsman", at)
	w.hp = w.max_hp * 0.5
	var h0: float = w.hp
	await _secs(1.0)
	check(w.hp > h0 + 2.0, "M  sacred ground heals a troop on it (%.1f a second)" % (w.hp - h0))
	check(absf(tr.heal_k(w) - 1.3) < 0.01, "M  ...healing on it goes 30% further")
	main.permadeath = true
	var d = _hire("swordsman", at + Vector2(20, 0))
	var far = _hire("swordsman", P(320, 660))
	d.take_damage(99999.0)
	far.take_damage(99999.0)
	await _frames(2)
	var d0: float = d.down_timer
	var f0: float = far.down_timer
	await _secs(2.0)
	check((d0 - d.down_timer) < (f0 - far.down_timer) * 0.7, "M  ...and a downed troop on it slips away slower (%.1f s vs %.1f s)" % [d0 - d.down_timer, f0 - far.down_timer])
	# Defiled.
	var foes := []
	for i in 3:
		var e = _foe("skeleton_archer", at + Vector2(-20 + i * 20, -10))
		e.ranged = {}
		e.max_hp = 9999.0
		e.hp = 9999.0
		foes.append(e)
	await _secs(1.0)
	check(float(sh["foul"]) > 20.0 and float(sh["bad"]) == 0.0, "M  undead on it defile it (%.0f%%), shown creeping round its edge" % float(sh["foul"]))
	for i in 240:
		await process_frame
		if float(sh["bad"]) > 0.0:
			break
	check(float(sh["bad"]) > 0.0, "M  ...till it's defiled")
	for e in foes:
		e.free()
	w = _hire("swordsman", at + Vector2(-12, 6))
	w.hp = 50.0
	await _secs(2.0)
	check(w.hp < 50.0 and tr.heal_k(w) == 0.5, "M  then the troops on it lose ground even resting (%.1f), and healing's halved" % (w.hp - 50.0))
	var healer = _hire("healer", P(440, 680))
	healer.position = at + Vector2(14, -14)
	healer.post = healer.position
	for i in 360:
		await process_frame
		if float(sh["bad"]) <= 0.0:
			break
	check(float(sh["bad"]) <= 0.0, "M  a Healer standing in it cleanses it")


# --- D ---

func _d() -> void:
	await _fresh("deepdelve_switchbacks")
	var tr = main.terrain
	var tk: Dictionary = tr.feat("track")
	tk["cd"] = 999.0
	var a: Vector2 = tr._p(tk["from"])
	var b: Vector2 = tr._p(tk["to"])
	var mid := a.lerp(b, 0.5)
	var e = _foe("orc", mid)
	e.max_hp = 9999.0
	e.hp = 9999.0
	var w = _hire("swordsman", a.lerp(b, 0.7))
	var wh: float = w.hp
	check(tr.click(tr._p(tk["lever"])) and tk["state"] == "warn", "D  pulling the lever sends a cart: the rails glow first")
	var hp0: float = e.hp
	await _secs(0.5)
	check(e.hp == hp0, "D  ...nothing hit yet")
	for i in 180:
		await process_frame
		if e.hp < hp0:
			break
	check(e.hp < hp0, "D  ...then a foe on the rails is hit (%.0f)" % (hp0 - e.hp))
	await _frames(12)
	check(absf(e.position.y - mid.y) > 10.0, "D  ...and thrown off them")
	await _secs(1.5)
	check(w.hp == wh, "D  the troop on the rails stepped off in time")
	tk["state"] = ""
	check(tr.click(tr._p(tk["lever"])) and tk["state"] == "", "D  the next cart takes a while to load")
	# Powder.
	var dep: Dictionary = tr.feat("low")
	var at: Vector2 = tr._p(dep["at"])
	var f = _foe("orc", at + Vector2(30, 0))
	hp0 = f.hp
	tr.click(at)
	check(dep["state"] == "fuse" and f.hp == hp0, "D  a powder seam clicked fizzes first (its blast ringed)")
	await _secs(1.4)
	check(not is_instance_valid(f) or f.dead or f.hp < hp0, "D  ...then blows")
	check(dep["state"] == "rubble" and main.paths.blocked(at, 6.0), "D  ...and the roof comes down there")
	dep["t"] = 0.05
	await _frames(4)
	check(dep["state"] == "spent" and not main.paths.blocked(at, 6.0), "D  ...cleared in time")
	var hi: Dictionary = tr.feat("high")
	tr.blast(tr._p(hi["at"]), 30.0, "explosive")
	check(hi["state"] == "fuse", "D  a blast sets a seam off too")


# --- F ---

func _f() -> void:
	await _fresh("sable_crossing")
	var tr = main.terrain
	var fg: Dictionary = tr.feat("ford")
	var r: Rect2 = tr._rect(fg["rect"])
	var e = _foe("orc", r.get_center())
	e.max_hp = 9999.0
	e.hp = 9999.0
	var w = _hire("swordsman", r.get_center() + Vector2(0, 20))
	check(not main.paths.blocked(r.get_center(), 10.0), "F  the ford can be crossed")
	tr.click(tr._p(fg["lever"]))
	check(fg["state"] == "warn" and not main.paths.blocked(r.get_center(), 10.0), "F  the floodgate lever: rising water first")
	var y0: float = e.position.y
	var hp0: float = e.hp
	await _secs(2.3)
	check(fg["state"] == "flood" and main.paths.blocked(r.get_center(), 10.0), "F  ...then the ford is flooded: nothing crosses")
	check(e.hp < hp0 and e.position.y < y0, "F  ...a foe in it is swept back and hurt")
	check(not r.has_point(w.position), "F  ...the troop in it got out in time")
	tr.click(tr._p(fg["lever"]))
	check(fg["state"] == "flood", "F  pulling it again does nothing yet")
	fg["t"] = 0.05
	await _frames(4)
	check(fg["state"] == "" and not main.paths.blocked(r.get_center(), 10.0), "F  ...it drains in time")
	tr.click(tr._p(fg["lever"]))
	check(fg["state"] == "", "F  ...and the sluices have to refill before it opens again")


# --- L ---

func _l() -> void:
	await _fresh("monastery_steps")
	var tr = main.terrain
	var ledge: Rect2 = tr._rect(tr.feat("low_w")["rect"])
	var w = _hire("archer", ledge.get_center())
	var off = _hire("archer", P(320, 660))
	check(tr.power_k(w) > 1.1 and tr.guard_k(w) < 0.9, "L  troops on a ledge hit harder and take less")
	check(tr.power_k(off) == 1.0 and tr.guard_k(off) == 1.0, "L  ...off it, as ever")
	var hp0: float = off.hp
	w.take_damage(20.0)
	off.take_damage(20.0)
	check(w.max_hp - w.hp < hp0 - off.hp, "L  ...(a blow on it: %.0f vs %.0f)" % [w.max_hp - w.hp, hp0 - off.hp])
	# Tumbling on the steps.
	var steps := P(240, 540)
	var e = _foe("orc", steps)
	e.max_hp = 9999.0
	e.hp = 9999.0
	hp0 = e.hp
	e.apply_knockback(Vector2(0, -30))
	check(e.stun_timer > 0.0 and e.hp < hp0, "L  a foe knocked back on the steps tumbles")
	# Over the edge.
	var ch = _foe("orc", P(230, 375))
	ch.apply_knockback(Vector2(0, 30))
	check(ch.dead, "L  knocked at a chasm's edge, a foe goes over")
	var boss = _foe("hollowfang", P(420, 375))
	var bh: float = boss.hp
	boss.apply_knockback(Vector2(0, 30))
	check(not boss.dead and boss.hp < bh, "L  ...a boss clambers back, hurt")


# --- C ---

func _c() -> void:
	await _fresh("city_market")
	var tr = main.terrain
	var db: Dictionary = tr.feat("mid")
	var r: Rect2 = tr._rect(db["rect"])
	check(not main.paths.blocked(r.get_center(), 10.0), "C  the drawbridge is down: it can be crossed")
	var w = _hire("swordsman", r.get_center())
	tr.click(tr._p(db["winch"]))
	check(db["state"] == "moving" and not main.paths.blocked(r.get_center(), 10.0), "C  its winch raises it: it lifts first (shown)")
	await _secs(2.2)
	check(db["state"] == "shut" and main.paths.blocked(r.get_center(), 10.0), "C  ...then nothing crosses there")
	check(not r.has_point(w.position), "C  ...the troop on it got off")
	check(main.terrain._way_open(), "C  ...and the foes still have the other bridges")
	tr.click(tr._p(db["winch"]))
	await _secs(2.2)
	check(db["state"] == "open" and not main.paths.blocked(r.get_center(), 10.0), "C  lowered again, it's a way across")
	var gt: Dictionary = tr.feat("lane")
	tr.click(tr._p(gt["winch"]))
	await _secs(1.7)
	check(gt["state"] == "shut" and main.paths.blocked(tr._rect(gt["rect"]).get_center(), 6.0), "C  the street gate shuts")
	check(not tr.try_block("wall", PackedVector2Array([Vector2(0, 600), Vector2(640, 600), Vector2(640, 640), Vector2(0, 640)])) and not tr.blockers.has("wall"),
			"C  nothing may close the last way through")


# --- R ---

func _r() -> void:
	await _fresh("spires_circle")
	var tr = main.terrain
	var rf: Dictionary = tr.feat("west")
	tr.feat("east")["cd"] = 999.0
	tr.feat("ground")["cd"] = 999.0
	tr.feat("surge")["cd"] = 999.0
	var a: Vector2 = tr._p(rf["a"])
	var b: Vector2 = tr._p(rf["b"])
	rf["cd"] = 0.0
	await _frames(2)
	check(rf["state"] == "warn", "R  a rift swirls before it opens")
	var e = _foe("orc", a)
	var boss = _foe("hollowfang", a + Vector2(42, 0))
	boss.mini = {}
	await _frames(10)
	check(e.position.distance_to(a) < 24.0, "R  ...nothing goes through yet")
	await _secs(2.6)
	check(rf["state"] == "open" and e.position.distance_to(b) < 50.0, "R  open, it carries a foe across")
	check(boss.position.distance_to(a) < 60.0, "R  ...not a boss")
	# Unstable ground.
	var un: Dictionary = tr.feat("ground")
	var s: Array = un["spots"][0]
	var at: Vector2 = tr._p(s)
	var f = _foe("shadowstalker", at)
	f.max_hp = 9999.0
	f.hp = 9999.0
	var w = _hire("swordsman", P(320, 640))
	w.position = at + Vector2(30, 10)
	w.post = w.position
	w.held = true   # (held in place: it doesn't step out of the flare)
	var fh: float = f.hp
	var wh: float = w.hp
	un["cd"] = 0.0
	await _frames(2)
	check(un["state"] == "warn", "R  unstable ground crackles first")
	fh = f.hp
	wh = w.hp
	await _secs(1.7)
	check(f.hp < fh and w.hp < wh, "R  ...then flares: everyone on it hurt")
	check(not Detection.hidden(f), "R  ...and a hidden foe shown")
	# Surge.
	var mage = _hire("mage", P(320, 640))
	var k0: float = tr.power_k(mage)
	var sg: Dictionary = tr.feat("surge")
	sg["cd"] = 0.0
	await _frames(2)
	check(tr.surging() and tr.power_k(mage) > k0 * 1.25, "R  a surge lifts your spellcasters (x%.2f)" % tr.power_k(mage))
	var sword = _hire("swordsman", P(200, 640))
	check(tr.power_k(sword) == 1.0, "R  ...not the rest")
	# Dead stone.
	var dead: Dictionary = tr.feat("dead")
	var hm = _foe("warmage", tr._p(dead["at"]))
	var target = _hire("swordsman", tr._p(dead["at"]) + Vector2(0, 150))
	var cast := false
	for i in 240:
		await process_frame
		cast = cast or hm.cast_state != ""
	check(not cast, "R  on the dead stone a caster can't start a spell")


# --- W ---

func _w() -> void:
	await _fresh("ds_approach")
	var tr = main.terrain
	tr.feat("walls")["cd"] = 999.0
	var tw: Dictionary = tr.feat("tower_w")
	var r: Rect2 = tr._rect(tw["rect"])
	check(main.paths.blocked(r.get_center(), 6.0), "W  a broken tower stands (solid)")
	tr.blast(r.get_center(), 40.0, "explosive", 250.0)
	await _frames(2)
	check(tw["state"] == "warn", "W  blasts wear it till it cracks: its fall is shown first")
	var z: Rect2 = tr._fall_zone(tw)
	var under := Vector2((z.position.x + z.size.x * 0.5) * tr._s(), z.end.y - 20.0)
	var e = _foe("orc", under)
	e.max_hp = 9999.0
	e.hp = 9999.0
	var hp0: float = e.hp
	await _secs(2.6)
	check(tw["state"] == "fallen" and e.hp < hp0, "W  ...then it comes down on those under it")
	check(main.paths.blocked(under, 6.0) or tw.get("rubble_free", false), "W  ...leaving rubble where it fell")
	check(main.terrain._way_open(), "W  ...with a way still through")
	var te: Dictionary = tr.feat("tower_e")
	var king = _foe("ogre_king", tr._rect(te["rect"]).get_center() + Vector2(0, 80))
	var th: float = te["hp"]
	tr.on_stomp(king)
	check(float(te["hp"]) < th, "W  a boss's stomp shakes a tower")
	king.free()
	# Corruption.
	var sc: Dictionary = tr.feat("scar")
	var at: Vector2 = tr._p(sc["at"])
	var w = _hire("swordsman", at)
	w.hp = w.max_hp * 0.8
	var wh: float = w.hp
	await _secs(2.0)
	check(w.hp < wh and tr.power_k(w) < 1.0 and tr.heal_k(w) == 0.5, "W  corrupted ground saps a troop on it (losing ground resting, weaker, healed less)")
	var f = _foe("orc", at)
	check(tr.pace_k(f) > 1.0, "W  ...and hurries the foes on it")
	# The barrage.
	var br: Dictionary = tr.feat("walls")
	br["cd"] = 0.0
	await _frames(2)
	check(br["state"] == "warn" and br["at"] is Vector2, "W  a stone from the walls is ringed first")
	var landing: Vector2 = br["at"]
	await _secs(1.8)
	check(br["state"] == "", "W  ...then lands")


# --- X ---

func _x() -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("freeplay")
	await _frames(3)
	check(not main.terrain.active() and main.custom.field == "", "X  Freeplay starts on the open meadow, no regional terrain")
	var w = _hire("swordsman", Vector2(main.FIELD_W * 0.25, 380))
	main.custom.set_field("stonehollow_quarry")
	await _frames(3)
	check(main.map_id == "stonehollow_quarry" and main.terrain.active() and main.paths.has_terrain(), "X  the Sandbox's Battlefield puts it on the Stonehollow quarry, its terrain on")
	check(main.paths.troop_can_stand(w.position), "X  ...a troop where the rock now is is moved onto open ground")
	main.custom.set_field("")
	await _frames(3)
	check(main.map_id == "" and not main.terrain.active() and not main.paths.has_terrain() and not main.terrain_open, "X  ...and back to the open meadow")
	var names: Array = main.custom.fields().map(func(f): return f[1])
	check(names.size() == TD.FIELDS.size() + 1 and names.has("Ashwatch Ridge"), "X  it offers every region's map (%d)" % (names.size() - 1))
	main.custom.set_field("ashwatch_ridge")
	await _frames(2)
	main.setup.choose_mode("normal")
	await _frames(3)
	check(not main.terrain_open and not main.terrain.active() and main.custom.field == "", "X  a new battle after it has no regional terrain (Classic as ever)")
