extends SceneTree
## Phase 3's new foes (docs/expansion_roadmap.md). Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/foes3_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## S  Shadowstalker: comes on hidden (troops can't pick it out); slips past a troop that
##    isn't close to its way, to the Healer behind; its first blow on its prey is an
##    ambush (hits harder) and shows it; a troop right in its way finds it, and then it
##    has to fight through; a Beacon's light shows it; with no support near it marches on
## O  Oathbreaker: rings a spot (the telegraph) before anything happens; then the troops in the
##    ring are sundered: a Bard's song off them, a ward muted (kept, not broken), healing
##    halved; it wears off, and can't be put back on at once; stepping out of the ring
##    escapes it; a stun breaks the rite off; with nothing to cut it doesn't cast
## B  Burrower: digs in past its mark, goes under (untargetable, untouchable) past a wall and
##    a line of troops, the ground heaves before it comes up behind them, then it's dazed and
##    takes more; a troop on its mound digs it out early
## H  Beast Handler: wolves near it fight (they only run past otherwise), go after the troop
##    it marks (the cut-off, worn-down one), run quicker; kill it and they're wild and scattered
## G  Runestone Golem: magic mostly turned aside, blasts bite more; its quake is ringed before
##    it lands; it catches and throws troops in the ring; then its runes lie open (it stands,
##    and magic and all bite more); troops out of the ring are spared
## C  Siege Crew: stops short of the castle and builds (hits set it back); then lobs stones,
##    each landing ringed first, at a wall in range before the castle; the castle when nothing
##    else is; it runs out of stones and comes on; killing it while building stops the engine

const Detection = preload("res://scripts/game/detection.gd")
const Data = preload("res://scripts/data/data.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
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
	root.get_node("Campaign").save_path = "user://foes3_test.cfg"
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
	if _on("S"):
		await _stalker()
	if _on("O"):
		await _oathbreaker()
	if _on("B"):
		await _burrower()
	if _on("H"):
		await _handler()
	if _on("G"):
		await _golem()
	if _on("C"):
		await _siege()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://foes3_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://foes3_test.cfg"))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _fresh() -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	main.expansion_open = true
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("normal")
	main.gold = 99999
	main.wave_active = true
	await _frames(2)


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
	w.position = w.post
	w.hp = w.max_hp
	w.move_mode = "hold"
	return w


func _foe(kind: String, at: Vector2):
	main.waves._spawn_enemy(kind, 1, at)
	var e = main.enemy_layer.get_child(main.enemy_layer.get_child_count() - 1)
	return e


# --- S ---

func _stalker() -> void:
	await _fresh()
	var healer = _hire("healer", Vector2(320, 700))
	var knight = _hire("swordsman", Vector2(200, 560))   # off to the side of its way
	var archer = _hire("archer", Vector2(460, 690))
	var s = _foe("shadowstalker", Vector2(320, 380))
	await _frames(2)
	check(s.concealed and Detection.hidden(s), "a Shadowstalker comes on hidden")
	await _secs(0.5)
	check(archer.target != s, "...troops can't pick it out (the Archer doesn't shoot it)")
	check(s.modulate.a < 0.5, "...and it's drawn faint (%.2f)" % s.modulate.a)
	for i in 240:
		await process_frame
		if s.prey != null:
			break
	check(s.prey == healer, "...it hunts the Healer behind the line once it's near (%.0f away)" % s.position.distance_to(healer.position))
	var k_hp: float = knight.hp
	var h_hp: float = healer.hp
	var first := -1.0
	for i in 600:
		await process_frame
		if healer.hp < h_hp and first < 0.0:
			first = h_hp - healer.hp
			break
	check(first > 0.0, "...it slips past to the Healer and strikes")
	check(knight.hp >= k_hp, "...without stopping to fight the Knight")
	var plain: float = s.damage * s._hit_mult()
	check(first >= plain * 2.0, "its first blow on its prey is an ambush (%.0f, a plain blow %.0f)" % [first, plain])
	check(not Detection.hidden(s), "...and the blow shows it")
	# A troop right in its way finds it, and it has to fight through.
	await _fresh()
	healer = _hire("healer", Vector2(320, 700))
	knight = _hire("swordsman", Vector2(320, 560))
	s = _foe("shadowstalker", Vector2(320, 420))
	var caught := false
	for i in 360:
		await process_frame
		if not is_instance_valid(s) or s.dead:
			break
		if not Detection.hidden(s) and s.position.y < 620.0:
			caught = true
			break
	check(caught, "a troop in its way finds it before it gets through")
	await _secs(1.0)
	check(is_instance_valid(s) and not s.dead and s.position.y < 640.0, "...and it's held there (fighting, not slipping by)")
	# A Beacon's light shows it.
	await _fresh()
	var b = _hire("beacon", Vector2(320, 600))
	s = _foe("shadowstalker", Vector2(320, 520))
	s.speed = 0.0
	await _secs(0.6)
	check(not Detection.hidden(s), "a Beacon's light shows it")
	b.queue_free()
	# No support near: it marches on like any other.
	await _fresh()
	_hire("swordsman", Vector2(120, 700))
	s = _foe("shadowstalker", Vector2(500, 300))
	var y0: float = s.position.y
	await _secs(2.0)
	check(s.prey == null and s.position.y > y0 + 40.0, "with no support in reach it marches on down the field (%.0f)" % (s.position.y - y0))


# --- O ---

func _oath(at: Vector2):
	var o = _foe("oathbreaker", at)
	o.speed = 0.0
	o.max_hp = 5000.0
	o.hp = 5000.0
	o.sunder_cd = 0.0
	return o


func _oathbreaker() -> void:
	await _fresh()
	var bard = _hire("bard", Vector2(320, 700))
	bard.aura = {"rate": 0.15, "damage": 0.1}   # (a Battle Hymn)
	var knight = _hire("swordsman", Vector2(320, 650))
	await _secs(0.5)
	var lent: float = knight.buff["damage"]
	check(lent > 0.0, "(the Knight has the Bard's song: +%d%% damage)" % roundi(lent * 100))
	var o = _oath(Vector2(320, 500))
	for i in 60:
		await process_frame
		if o.sunder_wind > 0.0:
			break
	check(o.sunder_wind > 0.0 and o.sunder_at.distance_to(knight.position) <= float(o.sunder["radius"]), "an Oathbreaker rings the spot where the song is")
	check(knight.sunder_left <= 0.0 and bard.sunder_left <= 0.0, "...and nothing happens yet (the telegraph comes first)")
	knight.shield_hp = 40.0
	knight.shield_max = 40.0
	knight.shield_left = 30.0
	await _secs(float(o.sunder["wind"]) + 0.3)
	check(knight.sunder_left > 0.0 and o.last_sundered >= 2, "then the rite lands: the troops in the ring are sundered (%d)" % o.last_sundered)
	check(knight.buff["damage"] <= 0.0, "...the Bard's song is off the Knight (%.2f)" % knight.buff["damage"])
	var hp0: float = knight.hp
	knight.take_damage(20.0)
	check(knight.shield_hp >= 40.0 and knight.hp < hp0, "...its ward is muted: the blow gets through, the ward isn't spent (%.0f left)" % knight.shield_hp)
	knight.hp = 50.0
	var got: float = knight.receive_heal(20.0, [])
	check(absf(got - 10.0) < 0.5, "...healing on it is halved (%.1f of 20)" % got)
	o.sunder_cd = 999.0
	await _secs(float(o.sunder["time"]) + 0.5)
	check(knight.sunder_left <= 0.0 and knight.buff["damage"] > 0.0, "it wears off: the song's back (+%d%%)" % roundi(knight.buff["damage"] * 100))
	hp0 = knight.hp
	var sh: float = knight.shield_hp
	knight.take_damage(10.0)
	check(knight.shield_hp < sh, "...and the ward works again")
	check(not knight.sunder_for(5.0), "...and it can't be sundered again straight away")
	await _secs(Warrior.SUNDER_GRACE + 0.3)
	check(knight.sunder_open(), "...only after a grace of %.0f s" % Warrior.SUNDER_GRACE)
	# Stepping out of the ring escapes it.
	await _fresh()
	bard = _hire("bard", Vector2(320, 700))
	bard.aura = {"rate": 0.15, "damage": 0.1}   # (a Battle Hymn)
	knight = _hire("swordsman", Vector2(320, 650))
	await _secs(0.5)
	o = _oath(Vector2(320, 500))
	for i in 60:
		await process_frame
		if o.sunder_wind > 0.0:
			break
	var ring: Vector2 = o.sunder_at
	knight.position = ring + Vector2(float(o.sunder["radius"]) + 40.0, 0)
	knight.post = knight.position
	bard.position = ring + Vector2(-float(o.sunder["radius"]) - 40.0, 0)
	bard.post = bard.position
	await _secs(float(o.sunder["wind"]) + 0.3)
	check(knight.sunder_left <= 0.0 and bard.sunder_left <= 0.0, "troops who step out of the ring in time aren't sundered")
	# A stun breaks the rite off.
	await _fresh()
	bard = _hire("bard", Vector2(320, 700))
	bard.aura = {"rate": 0.15, "damage": 0.1}   # (a Battle Hymn)
	knight = _hire("swordsman", Vector2(320, 650))
	await _secs(0.5)
	o = _oath(Vector2(320, 500))
	for i in 60:
		await process_frame
		if o.sunder_wind > 0.0:
			break
	o.stun_timer = 1.0
	await _secs(float(o.sunder["wind"]) + 0.3)
	check(knight.sunder_left <= 0.0 and o.sunder_wind <= 0.0 and o.sunder_cd > 0.0, "a stun breaks the rite off (and it has to wait to try again)")
	# Nothing to cut: it doesn't cast.
	await _fresh()
	knight = _hire("swordsman", Vector2(320, 650))
	o = _oath(Vector2(320, 520))
	var wound := false
	for i in 180:
		await process_frame
		wound = wound or o.sunder_wind > 0.0
	check(not wound, "with nothing to cut (no songs, wards or heals) it doesn't cast")


func _wall(a: Vector2, b: Vector2):
	main.placing_type = "barricade"
	main.wall_start = null
	main.hiring.hire_at(a)
	main.hiring.hire_at(b)
	main.placing_type = ""
	main.battlefield.walls_changed()
	var walls: Array = main.battlefield.get_barricades()
	var w = walls[walls.size() - 1]
	w.build_left = 0.0
	return w


# --- B ---

func _burrower() -> void:
	await _fresh()
	var wall = _wall(Vector2(200, 420), Vector2(440, 420))
	for x in [260, 320, 380]:
		_hire("swordsman", Vector2(x, 460))
	var archer = _hire("archer", Vector2(420, 600))
	var b = _foe("burrower", Vector2(320, 60))
	var saw := {}
	var dmg_under := 0.0
	for i in 60 * 14:
		await process_frame
		if not is_instance_valid(b) or b.dead:
			break
		saw[b.burrow_state] = true
		if b.under and not saw.has("probed"):
			saw["probed"] = true
			var hp0: float = b.hp
			b.take_damage(50.0)
			dmg_under = hp0 - b.hp
			check(b.burrow_to.y > 560.0, "a Burrower digs in and makes for a spot behind your lines (y %.0f)" % b.burrow_to.y)
		if b.under and archer.target == b:
			saw["targeted"] = true
		if b.burrow_state == "dazed":
			break
	check(saw.has("dig") and saw.has("under"), "it goes down (digging first, then under)")
	check(dmg_under == 0.0 and not saw.has("targeted"), "...under the field nothing can touch it or pick it out")
	check(saw.has("rise"), "...the ground heaves where it'll come up before it does (the warning)")
	check(is_instance_valid(b) and b.position.y > 520.0 and wall.is_active(), "it comes up past the wall and the line, the wall untouched (y %.0f)" % (b.position.y if is_instance_valid(b) else -1.0))
	var hp1: float = b.hp
	b.take_damage(10.0)
	check(absf((hp1 - b.hp) - 10.0 * (1.0 + float(b.burrow["vuln"]))) < 0.5, "...dazed, it takes more (%.0f from a 10 blow)" % (hp1 - b.hp))
	# A troop sent onto its mound digs it out early.
	await _fresh()
	var k = _hire("swordsman", Vector2(500, 400))
	k.move_mode = "free"
	b = _foe("burrower", Vector2(320, 60))
	for i in 60 * 10:
		await process_frame
		if b.under and i % 10 == 0:
			k.post = b.position + Vector2(0, 20)   # (sent after the churned earth)
		if b.burrow_state == "dazed":
			break
	check(b.burrow_state == "dazed" and not b.under and b.position.y < 520.0, "a troop sent onto its mound digs it out early (up at y %.0f)" % b.position.y)


# --- H ---

func _handler() -> void:
	await _fresh()
	var near = _hire("swordsman", Vector2(160, 520))
	var lone = _hire("swordsman", Vector2(480, 480))
	lone.hp = lone.max_hp * 0.5
	for x in [130, 190]:
		_hire("swordsman", Vector2(x, 560))
	var h = _foe("beast_handler", Vector2(330, 260))
	h.speed = 0.0
	h.max_hp = 9999.0
	h.hp = 9999.0
	var wolves := []
	for i in 3:
		wolves.append(_foe("wolf", Vector2(300 + i * 30, 300)))
	await _secs(1.3)
	check(h.hunt_mark == lone, "a Beast Handler marks the troop that's cut off and worn down (%s)" % ("the lone one" if h.hunt_mark == lone else str(h.hunt_mark.position) if h.hunt_mark != null else "none"))
	check(wolves.all(func(w): return w.handled_t > 0.0 and w.fights), "...the wolves round it are in hand (they fight)")
	var lone_hp: float = lone.hp
	await _secs(4.0)
	check(lone.hp < lone_hp and near.hp >= near.max_hp, "...they run the marked troop down together (%.0f lost), the others left alone" % (lone_hp - lone.hp))
	var paced: float = wolves[0]._pace()
	h.take_damage(99999.0)
	await _secs(0.3)
	var wild_ok: bool = wolves.all(func(w): return not is_instance_valid(w) or w.dead or (w.handled_t <= 0.0 and not w.fights and w.scatter_t > 0.0))
	check(wild_ok, "kill the handler: the wolves are wild again, and scattered%s" % ("" if wild_ok else " " + str(wolves.map(func(w): return [w.handled_t, w.fights, w.scatter_t] if is_instance_valid(w) else "gone"))))
	var alive: Array = wolves.filter(func(w): return is_instance_valid(w) and not w.dead)
	check(alive.is_empty() or alive[0]._pace() < paced, "...slower for a while, no pack (x%.2f from x%.2f)" % [alive[0]._pace() if not alive.is_empty() else 0.0, paced])


# --- G ---

func _golem() -> void:
	await _fresh()
	var g = _foe("runestone_golem", Vector2(320, 300))
	g.speed = 0.0
	var hp0: float = g.hp
	g.take_damage(100.0, true, "magic")
	var magic: float = hp0 - g.hp
	hp0 = g.hp
	g.take_damage(100.0, true, "physical")
	var phys: float = hp0 - g.hp
	hp0 = g.hp
	g.take_damage(100.0, true, "explosive")
	var blast: float = hp0 - g.hp
	check(magic < 40.0 and absf(phys - 100.0) < 0.5 and blast > 110.0, "a Runestone Golem turns magic aside (%.0f of 100), not blades (%.0f) or blasts (%.0f)" % [magic, phys, blast])
	g.hp = g.max_hp
	var close = _hire("swordsman", Vector2(320, 350))
	var far = _hire("swordsman", Vector2(470, 300))
	g.quake_cd = 0.0
	var wound := false
	for i in 60:
		await process_frame
		if g.quake_wind > 0.0:
			wound = true
			break
	check(wound and close.hp >= close.max_hp, "with a troop close it rears up for a quake (ringed on the ground), nothing hit yet")
	var c_hp: float = close.hp
	await _secs(float(g.golem["quake"]["wind"]) + 0.1)
	check(close.hp < c_hp and g.last_quake >= 1, "...then it lands on the troop in the ring (%.0f)" % (c_hp - close.hp))
	check(far.hp >= far.max_hp, "...a troop out of the ring is spared")
	check(g.runes_t > 0.0, "...and its runes lie open")
	hp0 = g.hp
	g.take_damage(100.0, true, "magic")
	check(hp0 - g.hp > 120.0, "...open, magic bites it hard (%.0f of 100)" % (hp0 - g.hp))
	var y0: float = g.position.y
	g.speed = 20.0
	await _secs(1.0)
	check(g.runes_t > 0.0 and absf(g.position.y - y0) < 2.0 or g.runes_t <= 0.0, "...and it stands while they are")


# --- C ---

func _siege() -> void:
	await _fresh()
	var wall = _wall(Vector2(240, 520), Vector2(400, 520))
	var c = _foe("siege_crew", Vector2(320, 300))
	c.max_hp = 9999.0
	c.hp = 9999.0
	for i in 60 * 6:
		await process_frame
		if c.siege_state == "build":
			break
	check(c.siege_state == "build" and c.position.y >= main.CASTLE_Y - float(c.siege["stand"]) - 2.0 and c.position.y < main.CASTLE_Y - 250.0, "a Siege Crew stops well short of the castle and builds (y %.0f)" % c.position.y)
	await _secs(1.0)
	var p0: float = c.build_p
	c.take_damage(5.0)
	check(c.build_p < p0, "...a hit sets the work back (%.1f to %.1f)" % [p0, c.build_p])
	for i in 60 * 8:
		await process_frame
		if c.siege_state == "ready":
			break
	check(c.siege_state == "ready", "...then its engine is up")
	var w_hp: float = wall.hp
	var castle0: float = main.castle_hp
	var ringed := false
	for i in 60 * 6:
		await process_frame
		ringed = ringed or not c.shells.is_empty()
		if wall.hp < w_hp:
			break
	check(ringed and wall.hp < w_hp, "...it lobs stones at your wall (each landing ringed first: %.0f off it)" % (w_hp - wall.hp))
	check(main.castle_hp >= castle0, "...the wall first, while it stands")
	wall.take_damage(99999.0)
	await _secs(1.0)
	castle0 = main.castle_hp
	await _secs(float(c.siege["every"]) + float(c.siege["flight"]) + 0.5)
	check(main.castle_hp < castle0, "with nothing else in range it bombards the castle (%.0f)" % (castle0 - main.castle_hp))
	c.shots_left = 0
	c.shells.clear()
	await _secs(0.2)
	var y0: float = c.position.y
	await _secs(1.5)
	check(c.siege_state == "spent" and c.position.y > y0 + 10.0, "out of stones, it leaves the engine and comes on")
	# Killed while building: no engine.
	await _fresh()
	c = _foe("siege_crew", Vector2(320, 380))
	for i in 60 * 4:
		await process_frame
		if c.siege_state == "build":
			break
	c.take_damage(99999.0)
	await _frames(2)
	check(not is_instance_valid(c) or c.dead, "killing it while it builds ends the threat")
