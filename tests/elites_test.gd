extends SceneTree
## Elite modifiers (scripts/enemies/elites.gd, scripts/data/elites_data.gd). Run from the
## project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/elites_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## K  compatibility: no bosses or tier 5+, nothing an elite rules out, "blows" elites only on
##    fighters; standard play keeps to one; an elite has more health and bounty, its name and
##    its card, and its arrival is told
## B  Berserk: as it's hurt it hits harder, quicker, and comes on faster
## R  Runebound: its runes take blows first, break, and come back when it's left alone
## M  Commander: the foes round it hit harder and go for its mark; kill it and they're free
## V  Vampiric: its blows heal it; not while it burns
## U  Unyielding: stuns and knocks barely hold it; it can't be pinned
## C  Cursed: dying, it leaves a curse hurting troops in it (not those outside), then gone
## F  Frenzied: quicker, rushes a troop near its way, takes more
## W  custom waves: an entry's elite saved and read back (older entries read plain), and sent

const Data = preload("res://scripts/data/data.gd")
const ED = preload("res://scripts/data/elites_data.gd")
const Elites = preload("res://scripts/enemies/elites.gd")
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
	root.get_node("Campaign").save_path = "user://elites_test.cfg"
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
	if _on("K"):
		await _compat()
	if _on("B"):
		await _berserk()
	if _on("R"):
		await _runebound()
	if _on("M"):
		await _commander()
	if _on("V"):
		await _vampiric()
	if _on("U"):
		await _unyielding()
	if _on("C"):
		await _cursed()
	if _on("F"):
		await _frenzied()
	if _on("W"):
		await _custom()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://elites_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://elites_test.cfg"))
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
	main.setup.choose_mode("freeplay")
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


func _foe(kind: String, at: Vector2, elite := []):
	main.waves._spawn_enemy(kind, 1, at, -1, elite)
	return main.enemy_layer.get_child(main.enemy_layer.get_child_count() - 1)


# --- K ---

func _compat() -> void:
	check(not Elites.compatible("ogre_king", Data.ENEMIES["ogre_king"], "berserk"), "K  no elite on a boss (the Ogre King)")
	check(not Elites.compatible("warlord", Data.ENEMIES["warlord"], "commander") and not Elites.compatible("wyvern", Data.ENEMIES["wyvern"], "runebound"), "K  ...nor on the Warlord or the Wyvern (tier 5)")
	check(not Elites.compatible("wolf", Data.ENEMIES["wolf"], "vampiric") and not Elites.compatible("drummer", Data.ENEMIES["drummer"], "berserk"), "K  blow-elites only on foes that fight for damage (not a wolf, not a drummer)")
	check(not Elites.compatible("slime", Data.ENEMIES["slime"], "runebound") and not Elites.compatible("sapper", Data.ENEMIES["sapper"], "cursed"), "K  ...nor what an elite rules out (Runebound slime, Cursed sapper)")
	check(Elites.compatible("orc", Data.ENEMIES["orc"], "berserk") and Elites.compatible("bat", Data.ENEMIES["bat"], "unyielding"), "K  ...but a Berserk Orc, an Unyielding Bat are fine")
	var every := true
	for id in ED.ELITES:
		every = every and Elites.compatible("goblin", Data.ENEMIES["goblin"], id)
	check(every, "K  a goblin can take any of the seven")
	check(Elites.allowed("orc", ["berserk", "runebound"]) == ["berserk"], "K  standard play: one at most")
	check(Elites.allowed("wolf", ["berserk", "unyielding"], 2) == ["unyielding"], "K  ...and the unsuitable left off")
	await _fresh()
	var told := []
	main.events.on("elite_arrived", func(d): told.append(d))
	var plain = _foe("orc", Vector2(200, 200))
	var e = _foe("orc", Vector2(400, 200), ["berserk"])
	check(absf(e.max_hp - plain.max_hp * ED.ELITE_HP) < 0.5 and e.bounty == roundi(plain.bounty * ED.ELITE_BOUNTY), "K  an elite has more health (%.0f) and bounty (%d)" % [e.max_hp, e.bounty])
	check(Elites.title(e) == "Berserk Orc" and e.has_meta("elite"), "K  ...is named for it (%s)" % Elites.title(e))
	var c: Array = Elites.card(e)
	check(c[0] == "Berserk Orc" and "harder" in str(c[3]), "K  ...has a card saying what it does")
	check(told.size() == 1 and str(told[0].get("title", "")) == "Berserk Orc", "K  ...and its arrival is told")
	var bad = _foe("ogre_king", Vector2(320, 100), ["berserk"])
	check(bad.elites.is_empty(), "K  asking for one on a boss gives none")
	bad.queue_free()


# --- B ---

func _berserk() -> void:
	await _fresh()
	var e = _foe("orc", Vector2(320, 200), ["berserk"])
	var h0: float = e._hit_mult()
	var cd0: float = e._attack_cd()
	var p0: float = e._pace()
	e.hp = e.max_hp * 0.1
	check(absf(h0 - 1.0) < 0.01, "B  a Berserk foe unhurt hits as ever")
	check(e._hit_mult() > 1.65 and e._attack_cd() < cd0 * 0.75 and e._pace() > p0 * 1.18, "B  near death it hits harder (x%.2f), quicker (%.2fs from %.2fs), faster (x%.2f)" % [e._hit_mult(), e._attack_cd(), cd0, e._pace() / p0])


# --- R ---

func _runebound() -> void:
	await _fresh()
	var e = _foe("orc", Vector2(320, 200), ["runebound"])
	e.speed = 0.0
	var hp0: float = e.hp
	e.take_damage(20.0)
	check(e.hp == hp0 and absf(e.rune_hp - (e.rune_max - 20.0)) < 0.5, "R  Runebound: its runes take the blow (%.0f of %.0f left), not it" % [e.rune_hp, e.rune_max])
	e.take_damage(e.rune_max)
	check(e.rune_hp <= 0.0 and e.hp < hp0, "R  ...a hard enough blow breaks them and gets through")
	await _secs(float(ED.ELITES["runebound"]["wait"]) * 0.5)
	check(e.rune_hp <= 0.0, "R  ...they don't come back while it's still being hit about")
	await _secs(float(ED.ELITES["runebound"]["wait"]) * 0.5 + 2.0)
	check(e.rune_hp > e.rune_max * 0.3, "R  ...left alone, they come back (%.0f)" % e.rune_hp)


# --- M ---

func _commander() -> void:
	await _fresh()
	var near = _hire("swordsman", Vector2(470, 330))
	var other = _hire("swordsman", Vector2(150, 330))
	var cmd = _foe("orc", Vector2(400, 250), ["commander"])
	cmd.speed = 0.0
	cmd.max_hp = 99999.0
	cmd.hp = 99999.0
	var gobs := []
	other.position = Vector2(300, 330)
	other.post = other.position
	for x in [330, 360]:
		var g = _foe("goblin", Vector2(x, 250))
		gobs.append(g)
	await _secs(0.7)
	check(gobs.all(func(g): return g.commanded_t > 0.0), "M  Commander: the goblins round it are under its command")
	check(absf(Elites.hit_mult(gobs[0]) - (1.0 + float(ED.ELITES["commander"]["damage"]))) < 0.01, "M  ...they hit harder (x%.2f)" % Elites.hit_mult(gobs[0]))
	check(cmd.command_mark == near, "M  ...its mark is the troop nearest it")
	await _secs(0.5)
	check(gobs.all(func(g): return g.aggro == near), "M  ...and they go for its mark, past the troop nearer them")
	cmd.take_damage(999999.0)
	await _secs(1.2)
	check(gobs.all(func(g): return not is_instance_valid(g) or g.dead or (g.commanded_t <= 0.0 and absf(Elites.hit_mult(g) - 1.0) < 0.01)), "M  kill it, and they're on their own")


# --- V ---

func _vampiric() -> void:
	await _fresh()
	var k = _hire("swordsman", Vector2(320, 300))
	k.max_hp = 99999.0
	k.hp = 99999.0
	k.damage = 0.0
	var e = _foe("orc", Vector2(320, 260), ["vampiric"])
	e.hp = e.max_hp * 0.5
	var hp0: float = e.hp
	await _secs(3.0)
	check(e.drank > 0.0 and e.hp > hp0, "V  Vampiric: its blows heal it (%.0f drunk)" % e.drank)
	var drank0: float = e.drank
	e.apply_burn(0.01, 5.0)
	await _secs(3.0)
	check(e.drank == drank0, "V  ...not while it burns")


# --- U ---

func _unyielding() -> void:
	await _fresh()
	var plain = _foe("orc", Vector2(200, 200))
	var e = _foe("orc", Vector2(420, 200), ["unyielding"])
	plain.apply_stun(2.0)
	e.apply_stun(2.0)
	check(e.stun_timer < plain.stun_timer * 0.5, "U  Unyielding: a stun barely holds it (%.1fs to %.1fs)" % [e.stun_timer, plain.stun_timer])
	check(e.knock_mult < plain.knock_mult * 0.5, "U  ...knocks barely move it")
	var speed0: float = e.slow_factor
	e.pin(3.0)
	check(e.slow_factor == speed0 and e.root_timer <= 0.0, "U  ...and it can't be pinned")


# --- C ---

func _cursed() -> void:
	await _fresh()
	var inside = _hire("swordsman", Vector2(320, 330))
	var outside = _hire("swordsman", Vector2(470, 330))
	inside.damage = 0.0
	outside.damage = 0.0
	var dummy = _foe("goblin", Vector2(400, 250))   # (something for the troops to face: no resting, no mending)
	dummy.speed = 0.0
	dummy.damage = 0.0
	dummy.max_hp = 99999.0
	dummy.hp = 99999.0
	var e = _foe("orc", Vector2(320, 300), ["cursed"])
	e.speed = 0.0
	e.take_damage(99999.0)
	await _frames(3)
	var zones: Array = main.corpse_layer.get_children().filter(func(n): return n is Elites.CurseZone)
	check(zones.size() == 1, "C  Cursed: dying, it leaves a curse on the ground")
	var o0: float = outside.hp
	await _secs(2.0)
	check(zones[0].dealt >= float(ED.ELITES["cursed"]["dps"]) * 1.5 and outside.hp >= o0, "C  ...hurting a troop in it (%.0f in 2s), not one outside" % zones[0].dealt)
	await _secs(float(ED.ELITES["cursed"]["time"]))
	zones = main.corpse_layer.get_children().filter(func(n): return n is Elites.CurseZone)
	check(zones.is_empty(), "C  ...and it fades")


# --- F ---

func _frenzied() -> void:
	await _fresh()
	var plain = _foe("orc", Vector2(160, 150))
	var e = _foe("orc", Vector2(440, 150), ["frenzied"])
	check(e.speed > plain.speed * 1.15 and e._attack_cd() < plain._attack_cd(), "F  Frenzied: quicker (%.0f to %.0f), and quicker to strike" % [e.speed, plain.speed])
	var hp0: float = e.hp
	e.take_damage(10.0)
	check(absf((hp0 - e.hp) - 10.0 * (1.0 + float(ED.ELITES["frenzied"]["vuln"]))) < 0.2, "F  ...takes more (%.0f from 10)" % (hp0 - e.hp))
	var k1 = _hire("swordsman", Vector2(310, 270))
	var k2 = _hire("swordsman", Vector2(20, 300))
	await _secs(1.0)
	check(e.aggro == k1, "F  ...and it rushes a troop near its way")
	check(plain.aggro == null, "F  ...where a plain one marches on")


# --- W ---

func _custom() -> void:
	await _fresh()
	var c = main.custom
	c.set_config({"entries": [{"kind": "orc", "count": 1, "level": 3, "at": "centre", "elite": "vampiric"},
			{"kind": "goblin", "count": 1, "level": 3, "at": "left"},
			{"kind": "goblin", "count": 1, "level": 3, "at": "right", "elite": "nonsense"}]})
	check(c.entries[0]["elite"] == "vampiric" and c.entries[1]["elite"] == "" and c.entries[2]["elite"] == "", "W  custom waves: an entry's elite is kept; an older entry (or a wrong one) reads plain")
	var again: Dictionary = c.config()
	c.set_config(again)
	check(c.entries[0]["elite"] == "vampiric", "W  ...and survives saving and reading back")
	c.send()
	await _secs(2.0)
	var orcs: Array = main.battlefield.get_enemies().filter(func(e): return e.kind == "orc")
	var gobs: Array = main.battlefield.get_enemies().filter(func(e): return e.kind == "goblin")
	check(orcs.size() == 1 and orcs[0].elites == ["vampiric"] and gobs.all(func(g): return g.elites.is_empty()), "W  ...and sent: a Vampiric Orc, plain goblins")
