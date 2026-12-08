extends SceneTree
## Phase 3's regional minibosses (docs/expansion_roadmap.md, spec section 13). Run from the
## project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/minibosses_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## N  All five: bosses (the boss bar shows), their intro is said as they come on, none takes
##    an elite modifier, and the Ogre King and Ash Marshal are untouched
## F  The Hollowfang: hunts the cut-off troop, not the knot of them; its howl rears back
##    first, then wolves come in at the field's edges; it slips out of sight (hidden, faint,
##    quicker) to stalk its mark; its pounce line shows before it lands, then troops on the
##    line are hit and thrown; a Beacon's light (being revealed) breaks the stalk
## I  The Iron Butcher: his armour turns most of a blow and wears; blasts and acid wear it
##    faster; broken, blows land whole; it's hammered back (half) after a while; his
##    Hammerfall rings the ground first, then troops in it are hit and thrown apart and a wall
##    in it is smashed, and he's open (armour no use) for a moment; troops out of it are
##    spared; he goes for walls; he calls up engines
## M  The Mourning Hand: its blight rings a Healer before the knot of troops; nothing yet,
##    then the patch rots: troops in it hurt, healing on them turns to harm (never killing);
##    its knell drains the downed near it (permadeath: lost sooner; otherwise up later),
##    not the downed far off
## P  The Pale Colossus: frost rings where troops crowd; nothing yet; then they're hurt and
##    stunned and the ground freezes (slowed in it); a lone troop away is spared; it calls the
##    winter down (a gust warned of); walking on thin ice cracks it, and its stomp cracks ice
##    in reach
## G  The Forsaken Magister: casts fire, lightning, arcane in that order, round again; drained
##    after three (stands, takes 60% more); the arcane beam strips wards round its mark;
##    pressed by a blade it blinks away (rune circle first) to the spot furthest from troops

const Data = preload("res://scripts/data/data.gd")
const Detection = preload("res://scripts/game/detection.gd")
const Elites = preload("res://scripts/enemies/elites.gd")
const MINIS := ["hollowfang", "iron_butcher", "mourning_hand", "pale_colossus", "forsaken_magister"]
const SAVE := "user://minibosses_test.cfg"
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
	seed(11)
	if _on("N"):
		await _common()
	if _on("F"):
		await _hollowfang()
	if _on("I"):
		await _butcher()
	if _on("M"):
		await _mourning()
	if _on("P"):
		await _colossus()
	if _on("G"):
		await _magister()
	if main != null:
		main.free()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _fresh(map := {}) -> void:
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
	main.spawn_queue.clear()
	if not map.is_empty():
		main.paths.set_map(map)
		main.hazards.setup(main, map, {})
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
	w.position = at
	w.post = at
	w.hp = w.max_hp
	w.move_mode = "hold"
	return w


func _foe(kind: String, at: Vector2):
	main.waves._spawn_enemy(kind, 1, at)
	var e = main.enemy_layer.get_child(main.enemy_layer.get_child_count() - 1)
	e.position = at
	return e


## Every move's timer set far off but the one named (ready now).
func _only_move(e, move: String) -> void:
	for k in e.mb_cd:
		e.mb_cd[k] = 999.0
	if move != "":
		e.mb_cd[move] = 0.0


func _count(kind: String) -> int:
	return main.battlefield.get_enemies().filter(func(x): return x.kind == kind and not x.dead).size()


# --- N ---

func _common() -> void:
	for k in MINIS:
		await _fresh()
		var e = _foe(k, Vector2(320, 200))
		await _frames(3)
		check(e.boss and not e.mini.is_empty() and main.hud.boss_bar.visible, "N  %s is a boss (the boss bar shows)" % Data.ENEMIES[k]["name"])
		check(main.hud.message_label.text == Data.ENEMIES[k]["intro"], "N  ...and its intro is said as it comes on")
		check(Elites.allowed(k, preload("res://scripts/data/elites_data.gd").ELITES.keys()).is_empty(), "N  ...no elite modifier can go on it")
		check(Data.ENEMIES[k].has("region") and int(Data.ENEMIES[k]["tier"]) == 6, "N  ...tier 6, with a region (%s)" % Data.ENEMIES[k]["region"])
	check(not Data.ENEMIES["ogre_king"].has("mini") and not Data.ENEMIES["ogre_king"].has("intro"), "N  the Ogre King is untouched")
	if Data.ENEMIES.has("ash_marshal"):
		check(not Data.ENEMIES["ash_marshal"].has("mini"), "N  the Ash Marshal is untouched")


# --- F ---

func _hollowfang() -> void:
	await _fresh()
	# A knot of three, and one off on its own.
	for x in [260, 300, 340]:
		_hire("swordsman", Vector2(x, 640))
	var lone = _hire("archer", Vector2(560, 520))
	var e = _foe("hollowfang", Vector2(320, 300))
	_only_move(e, "")
	e.mb_cd["hunt"] = 0.0
	await _frames(3)
	check(e.mb_mark == lone, "F  the Hollowfang hunts the troop off on its own")
	# Howl: a wind-up first.
	e.position = Vector2(320, 250)
	var wolves := _count("wolf")
	_only_move(e, "howl")
	await _frames(3)
	check(e.mb_state == "howl" and _count("wolf") == wolves, "F  its howl rears back first (no wolves yet)")
	await _secs(1.1)
	var new_wolves: Array = main.battlefield.get_enemies().filter(func(x): return x.kind == "wolf")
	check(new_wolves.size() == wolves + 3, "F  ...then three wolves come (%d)" % (new_wolves.size() - wolves))
	check(new_wolves.all(func(x): return x.position.x < 60.0 or x.position.x > main.FIELD_W - 60.0), "F  ...in at the field's edges")
	for x in new_wolves:
		x.free()
	# Stalk: hidden, faint, quicker.
	e.position = Vector2(320, 200)
	e.mb_mark = lone
	_only_move(e, "vanish")
	await _frames(3)
	check(e.mb_state == "stalk" and e.concealed and Detection.hidden(e), "F  it slips out of sight to stalk its mark")
	check(e.modulate.a < 0.5, "F  ...drawn faint (%.2f)" % e.modulate.a)
	var y0: float = e.position.y
	var p0: Vector2 = e.position
	await _secs(0.5)
	var moved: float = e.position.distance_to(p0)
	check(e.mb_state == "stalk" and moved > 0.0, "F  ...and comes on quicker (%.0f in 0.5 s)" % moved)
	# A Beacon's light (revealed) breaks it off.
	e.revealed_t = 2.0
	await _frames(2)
	check(e.mb_state == "" and not e.concealed and e.modulate.a > 0.9, "F  being shown (a Beacon, a scout) breaks the stalk")
	# Pounce: in range of its mark while stalking -> a line first, then it lands.
	e.position = lone.position + Vector2(-120, -40)
	e.mb_mark = lone
	_only_move(e, "vanish")
	await _frames(2)
	check(e.mb_state == "pounce_wind" and not e.concealed, "F  in reach of its mark it shows itself and marks its pounce line")
	var hp0: float = lone.hp
	await _frames(10)
	check(lone.hp == hp0, "F  ...nothing lands while the line shows")
	for i in 120:
		await process_frame
		if lone.hp < hp0:
			break
	check(lone.hp < hp0, "F  ...then it pounces down the line: the mark is hit (%.0f)" % (hp0 - lone.hp))
	await _secs(0.3)
	check(lone.dazed > 0.0 or lone.position.distance_to(lone.post) > 5.0 or lone.hp < hp0 - 30.0, "F  ...and thrown")
	# Step aside: a troop off the line is spared.
	var side = _hire("swordsman", Vector2(120, 400))
	e.position = Vector2(120, 250)
	e.mb_state = ""
	var target = _hire("archer", Vector2(240, 320))
	e.mb_mark = target
	_only_move(e, "vanish")
	await _frames(2)
	var side_hp: float = side.hp
	await _secs(1.4)
	check(side.hp == side_hp, "F  a troop off the pounce line is spared")


# --- I ---

func _butcher() -> void:
	await _fresh()
	var e = _foe("iron_butcher", Vector2(320, 200))
	e.speed = 0.0
	_only_move(e, "")
	await _frames(2)
	var a: Dictionary = e.mini["armor"]
	check(e.mb_armor == float(a["hp"]), "I  the Iron Butcher comes on in full plate (%.0f)" % e.mb_armor)
	var hp0: float = e.hp
	e.take_damage(100.0, false)
	var took: float = hp0 - e.hp
	check(took < 50.0 and took > 0.0, "I  his armour turns most of a blow (%.0f of 100)" % took)
	var wear_plain: float = float(a["hp"]) - e.mb_armor
	check(wear_plain > 0.0, "I  ...and wears (%.0f)" % wear_plain)
	var ar: float = e.mb_armor
	e.take_damage(100.0, false, "explosive")
	var wear_blast: float = ar - e.mb_armor
	check(wear_blast > wear_plain * 1.5, "I  a blast wears it faster (%.0f vs %.0f)" % [wear_blast, wear_plain])
	ar = e.mb_armor
	e.apply_corrode(0.0, 5.0)
	e.take_damage(100.0, false)
	var wear_acid: float = ar - e.mb_armor
	check(wear_acid > wear_plain * 1.2, "I  ...and acid on it faster still (%.0f)" % wear_acid)
	e.corrode_timer = 0.0
	while e.mb_armor > 0.0:
		e.take_damage(200.0, false, "explosive")
	check(e.mb_armor == 0.0 and e.mb_cd.has("reforge"), "I  enough of it and the armour breaks")
	hp0 = e.hp
	e.take_damage(100.0, false)
	check(hp0 - e.hp >= 90.0, "I  ...then blows land whole (%.0f of 100)" % (hp0 - e.hp))
	e.mb_cd["reforge"] = 0.05
	await _frames(6)
	check(absf(e.mb_armor - float(a["hp"]) * float(a["back"])) < 0.1, "I  left alone, it's hammered back together (half: %.0f)" % e.mb_armor)
	# Hammerfall.
	await _fresh()
	e = _foe("iron_butcher", Vector2(320, 400))
	e.speed = 0.0
	var near = _hire("swordsman", Vector2(320, 455))
	var far = _hire("swordsman", Vector2(520, 560))
	_only_move(e, "hammer")
	await _frames(3)
	check(e.mb_state == "hammer", "I  his Hammerfall rings the ground first")
	var n0: float = near.hp
	var f0: float = far.hp
	var at0: Vector2 = near.position
	await _secs(0.6)
	check(near.hp == n0, "I  ...nothing lands while it shows")
	await _secs(0.8)
	check(near.hp < n0, "I  ...then troops in it are hit (%.0f)" % (n0 - near.hp))
	await _frames(10)
	check(near.position.distance_to(at0) > 15.0 or near.dazed > 0.0, "I  ...and thrown apart")
	check(far.hp == f0, "I  a troop out of the ring is spared")
	check(e.mb_exposed > 0.0, "I  he's left open after it")
	hp0 = e.hp
	e.take_damage(100.0, false)
	check(hp0 - e.hp >= 90.0, "I  ...and blows land whole while he is (%.0f)" % (hp0 - e.hp))
	# Walls.
	await _fresh()
	e = _foe("iron_butcher", Vector2(320, 380))
	e.speed = 0.0
	_only_move(e, "fort")
	main.placing_type = "barricade"
	main.wall_start = null
	main.hiring.hire_at(Vector2(220, 440))
	main.hiring.hire_at(Vector2(420, 440))
	main.placing_type = ""
	main.battlefield.walls_changed()
	var walls: Array = main.battlefield.get_barricades()
	var trooper = _hire("swordsman", Vector2(460, 420))
	await _frames(3)
	if walls.is_empty():
		check(false, "I  (a wall to test with)")
	else:
		var wall = walls[-1]
		wall.build_left = 0.0
		check(e.mb_mark == wall, "I  he goes for a wall in reach before troops")
		var w0: float = wall.hp
		e.mb_cd["hammer"] = 0.0
		await _secs(1.5)
		check(wall.hp < w0 - 150.0 or not wall.is_active(), "I  ...and his Hammerfall smashes it (%.0f)" % (w0 - wall.hp))
	# Engines.
	var crews := _count("siege_crew")
	var sappers := _count("sapper")
	e.mb_cd["engines"] = 0.0
	await _frames(3)
	check(_count("siege_crew") == crews + 1 and _count("sapper") == sappers + 2, "I  he calls up a siege crew and sappers")


# --- M ---

func _mourning() -> void:
	await _fresh()
	var e = _foe("mourning_hand", Vector2(320, 300))
	e.speed = 0.0
	e.necro = {}
	for x in [200, 230, 260]:
		_hire("swordsman", Vector2(x, 520))
	var healer = _hire("healer", Vector2(480, 560))
	_only_move(e, "blight")
	await _frames(3)
	check(e.mb_state == "blight" and e.mb_at.distance_to(healer.position) < 5.0, "M  the Mourning Hand rings its blight on the Healer, not the knot of troops")
	var h0: float = healer.hp
	await _secs(0.8)
	check(healer.hp == h0, "M  ...nothing yet while it shows")
	await _secs(0.8)
	var zone = null
	for c in main.corpse_layer.get_children():
		if c.get("dealt") != null and c.get("radius") != null and c.position.distance_to(healer.position) < 5.0:
			zone = c
	check(zone != null, "M  ...then the ground there rots")
	await _secs(1.0)
	check(zone != null and zone.dealt > 0.0, "M  ...troops in it are hurt (%.1f)" % (zone.dealt if zone else 0.0))
	check(healer.blight_t > 0.0, "M  ...and blighted")
	healer.hp = 50.0
	healer._mend(20.0)
	check(healer.hp < 50.0, "M  healing on a blighted troop turns to harm (50 -> %.0f)" % healer.hp)
	healer.hp = 1.0
	healer._mend(40.0)
	check(healer.hp >= 1.0, "M  ...though it never kills")
	# Away from it, healing heals.
	var out = _hire("swordsman", Vector2(820, 700))
	await _secs(0.5)
	out.hp = 50.0
	out._mend(20.0)
	check(out.hp == 70.0, "M  a troop out of the rot heals as ever")
	# The knell.
	await _fresh()
	main.permadeath = true
	e = _foe("mourning_hand", Vector2(320, 300))
	e.speed = 0.0
	e.necro = {}
	_only_move(e, "")
	var close = _hire("swordsman", Vector2(320, 450))
	var away = _hire("swordsman", Vector2(820, 700))
	close.take_damage(99999.0)
	away.take_damage(99999.0)
	await _frames(2)
	var c0: float = close.down_timer
	var a0: float = away.down_timer
	await _secs(2.0)
	check(c0 > 0.0 and a0 > 0.0, "M  (two troops downed)")
	check((c0 - close.down_timer) > (a0 - away.down_timer) + 1.5, "M  its knell drains a downed troop near it: lost sooner (%.1f s vs %.1f s)" % [c0 - close.down_timer, a0 - away.down_timer])
	check(close != away, "M  (one near it, one far off)")
	check(e.mb_knelled.has(close) and not e.mb_knelled.has(away), "M  ...tethered to it (the one near, not the one far off)")
	main.permadeath = false
	var c1: float = close.down_timer
	var a1: float = away.down_timer
	await _secs(2.0)
	check((c1 - close.down_timer) < (a1 - away.down_timer) - 0.5, "M  without permadeath it keeps them down longer instead")


# --- P ---

const ICE_MAP := {"name": "Colossus test", "biome": "snow", "lanes": [[40, 600]], "castle": "keep",
	"terrain": [
		{"kind": "thin_ice", "poly": [Vector2(200, 300), Vector2(440, 300), Vector2(440, 420), Vector2(200, 420)]},
		{"kind": "thin_ice", "poly": [Vector2(470, 150), Vector2(600, 150), Vector2(600, 260), Vector2(470, 260)]},
		{"kind": "thin_ice", "poly": [Vector2(20, 480), Vector2(170, 480), Vector2(170, 580), Vector2(20, 580)]}],
	"no_build": []}


func _colossus() -> void:
	await _fresh()
	var e = _foe("pale_colossus", Vector2(320, 300))
	e.speed = 0.0
	e.stomp = {}
	var knot := []
	for x in [280, 310, 340]:
		knot.append(_hire("swordsman", Vector2(x, 560)))
	var lone = _hire("swordsman", Vector2(560, 640))
	_only_move(e, "frost")
	await _frames(3)
	check(e.mb_state == "frost" and e.mb_spots.size() >= 1 and e.mb_spots[0].distance_to(Vector2(310, 560)) < 40.0, "P  the Pale Colossus rings frost where troops crowd")
	var k0: float = knot[1].hp
	var l0: float = lone.hp
	await _secs(1.0)
	check(knot[1].hp == k0, "P  ...nothing yet while it shows")
	await _secs(0.5)
	check(knot[1].hp < k0 and knot[1].dazed > 0.0, "P  ...then they're hurt and stunned (%.0f)" % (k0 - knot[1].hp))
	await _secs(0.3)
	check(knot[1].goo_timer > 0.0 and knot[1].goo_slow >= 0.4, "P  ...and the ground freezes: slowed in it (%.0f%%)" % (knot[1].goo_slow * 100.0))
	if e.mb_spots.size() < 2 or e.mb_spots[1].distance_to(lone.position) > 60.0:
		check(lone.hp == l0, "P  the troop away from the crowd is spared")
	# Winter.
	main.hazards.gust_in = 0.0
	e.mb_cd["winter"] = 0.0
	await _frames(2)
	check(not main.hazards.blizzard.is_empty() and main.hazards.gust_in > 0.0 and main.hazards.gust_in <= 3.0, "P  it calls the winter down: a gust coming in %.1f s" % main.hazards.gust_in)
	check("winter" in main.hud.message_label.text, "P  ...warned of")
	# Ice.
	await _fresh(ICE_MAP)
	e = _foe("pale_colossus", Vector2(450, 360))   # (on patch A: the map is fitted to the field, x by FIELD_W / 600)
	e.speed = 0.0
	_only_move(e, "")
	await _frames(20)
	check(main.hazards.ice[0]["state"] != "whole" and main.hazards.ice[0]["by"] == "pale_colossus", "P  walking on thin ice cracks it")
	var n: int = main.hazards.crack_near(Vector2(850, 320), 90.0, "pale_colossus")
	check(n == 1 and main.hazards.ice[1]["state"] != "whole" and main.hazards.ice[2]["state"] == "whole", "P  its stomp cracks the ice in reach (and only that)")


# --- G ---

func _magister() -> void:
	await _fresh()
	var e = _foe("forsaken_magister", Vector2(320, 300))
	e.speed = 0.0
	_only_move(e, "")
	var knight = _hire("swordsman", Vector2(320, 500))
	knight.move_mode = "hold"
	knight.max_hp = 9999.0
	knight.hp = 9999.0
	var spells := []
	var last := ""
	var spent_seen := false
	var spent_mult := 0.0
	for i in 60 * 30:
		await process_frame
		if e.cast_state == "charge" and e.cast_spell != last:
			last = e.cast_spell
			spells.append(last)
		if e.cast_state == "" and e.cast_spell != "" and spells.size() > 0:
			pass
		if e.mb_state == "spent" and not spent_seen:
			spent_seen = true
			check(spells.size() == 3, "G  drained after three spells (%d)" % spells.size())
			var h0: float = e.hp
			e.take_damage(100.0, false)
			spent_mult = (h0 - e.hp) / 100.0
			e.hp = h0
			check(e.cast_state == "", "G  ...it stands (no casting)")
		if spells.size() >= 6:
			break
		last = e.cast_spell if e.cast_state == "charge" else ""
	check(spells.slice(0, 6) == ["fire", "lightning", "arcane", "fire", "lightning", "arcane"], "G  the Forsaken Magister casts fire, lightning, arcane, in turn, round again (%s)" % str(spells))
	check(spent_seen, "G  it's drained")
	check(spent_mult > 1.4, "G  ...and takes more while it is (x%.2f)" % spent_mult)
	# Dispel.
	await _fresh()
	e = _foe("forsaken_magister", Vector2(320, 300))
	e.speed = 0.0
	_only_move(e, "")
	var a = _hire("swordsman", Vector2(320, 480))
	var b = _hire("swordsman", Vector2(360, 480))
	var c = _hire("swordsman", Vector2(820, 700))
	a.shield_hp = 50.0
	b.shield_hp = 50.0
	c.shield_hp = 50.0
	e.last_arcane = a
	await _frames(2)
	check(a.shield_hp == 0.0 and b.shield_hp == 0.0, "G  its arcane beam strips the wards round its mark")
	check(c.shield_hp == 50.0, "G  ...not those far off")
	# Blink.
	await _fresh()
	e = _foe("forsaken_magister", Vector2(320, 300))
	e.speed = 0.0
	e.cast = {}
	_only_move(e, "")
	e.mb_cd["blink"] = 3.0
	var blade = _hire("swordsman", Vector2(320, 330))
	var p0: Vector2 = e.position
	await _frames(3)
	check(e.mb_state == "blink", "G  pressed by a blade it readies a blink (its rune circle shows)")
	var to: Vector2 = e.mb_at
	check(e.position == p0, "G  ...and is still there while it shows")
	await _secs(1.0)
	check(e.position.distance_to(p0) > 60.0 and e.position == to, "G  ...then it's gone to the other spot (%.0f away)" % e.position.distance_to(p0))
	check(e.position.distance_to(blade.position) > 150.0, "G  ...one well away from the troops")
