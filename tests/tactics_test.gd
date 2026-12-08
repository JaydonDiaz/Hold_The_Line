extends SceneTree
## Formation bonuses and the advanced orders. Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/tactics_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## B  Formation bonuses: the new layouts lay out; a bonus only once it's held (members in
##    place, the make-up it needs), only for members in place; a Shield Wall's front takes
##    less from in front, more from the side; Skirmish less from area attacks; a Square's
##    middle is covered; broken by scattering or casualties, and told; no bonus for Custom
## O  Orders: Hold in Reserve starts no fight; Focus Fire goes for the one picked; Return to
##    Post walks back after a kill; Disengage and Fall Back; Self-Preservation's threshold;
##    Intercept and Defend the Fallen priorities; Protect keeps by an ally; Flank goes round;
##    the More orders page gives them; kept in a unit's record

const Data = preload("res://scripts/data/data.gd")
const Formation = preload("res://scripts/troops/formation.gd")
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
	root.get_node("Campaign").save_path = "user://tactics_test.cfg"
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
	if _on("B"):
		await _bonuses()
	if _on("O"):
		await _orders()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://tactics_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://tactics_test.cfg"))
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
	main.formation_ctl.formations_path = ""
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


## Walks a formation's members to their places at once.
func _settle(f) -> void:
	for w in f.members():
		w.position = w.post
		w.ordered = false


## A hit on w from `from`: what it took (armour and all).
func _hit(w, from: Vector2, amount: float, area := false) -> float:
	var hp0: float = w.hp
	w.evade = 0.0
	w.block = 0.0
	main.hit_from = from
	main.hit_area = area
	w.take_damage(amount)
	main.hit_from = Vector2.INF
	main.hit_area = false
	var took: float = hp0 - w.hp
	w.hp = w.max_hp
	return took


# --- B ---

func _bonuses() -> void:
	await _fresh()
	var ks := []
	for i in 3:
		ks.append(await _hire("swordsman", Vector2(250 + i * 45, 560)))
	var a = await _hire("archer", Vector2(295, 640))
	var troops: Array = ks + [a]
	# The new layouts all lay out every troop.
	for layout in ["phalanx", "square", "skirmish", "crescent"]:
		var g = main.formation_ctl.make_formation(troops, layout)
		check(g != null and g.slots.size() == 4, "%s lays out all four" % Formation.NAMES[layout])
	var sk = main.formation_ctl.make_formation(troops, "skirmish")
	var xs: Array = sk.slots.values().map(func(v): return v.x)
	xs.sort()
	check(xs[1] - xs[0] >= Formation.ACROSS * 1.5, "a Skirmish Line spreads them out")
	var f = main.formation_ctl.make_formation(troops, "shield_wall")
	check(not f.held and ks.all(func(w): return w.form_bonus.is_empty()), "no bonus just for picking a formation")
	_settle(f)
	await _frames(20)
	check(not f.held, "...nor at once in place (it has to hold a moment)")
	await _frames(70)
	check(f.held, "held a moment in place: the Shield Wall holds")
	check(main.events.counts.get("formation_formed", 0) >= 1, "...and says so")
	var k = ks[1]
	check(not k.form_bonus.is_empty() and k.form_bonus.get("front_cut", 0.0) > 0.1, "the front gets its cover")
	check(a.form_bonus.get("front_cut", 0.0) >= 0.2, "...and the archer behind them more")
	var plain: float = 40.0 * (1.0 - k.armor)
	var front := _hit(k, k.position + Vector2(0, -100), 40.0)
	var side := _hit(k, k.position + Vector2(100, 0), 40.0)
	check(front < plain * 0.9, "a blow from in front is cut (%.1f of %.1f)" % [front, plain])
	check(side > plain * 1.05, "...one from the side lands harder (%.1f)" % side)
	check(main.stats.formations.get("shield_wall", [0.0, 0.0])[0] > 5.0 and main.stats.formations["shield_wall"][1] > 3.0, "the battle's tally: what the Shield Wall turned aside, and the extra from the flank")
	# Out of place: no bonus for that one.
	a.position += Vector2(120, 0)
	await _frames(16)
	check(a.form_bonus.is_empty() and not k.form_bonus.is_empty(), "a member out of its place loses its bonus, the rest keep theirs")
	# Broken: most of them scattered.
	for w in troops:
		w.position += Vector2(0, 140)
	await _frames(20)
	check(not f.held and k.form_bonus.is_empty(), "scattered: the formation's broken, no bonus")
	check(main.events.counts.get("formation_broken", 0) >= 1, "...and it says so")
	# Casualties: too few left for what it needs.
	_settle(f)
	await _frames(90)
	check(f.held, "back in place: held again")
	ks[0].take_damage(99999.0)
	ks[2].take_damage(99999.0)
	await _frames(20)
	check(not f.held and f.lacks() != "", "two fighters down: it lacks what it needs (%s)" % f.lacks())
	ks[0].revived(1.0)
	ks[2].revived(1.0)
	# Skirmish: area attacks cut.
	var s2 = main.formation_ctl.make_formation(troops, "skirmish")
	_settle(s2)
	await _frames(90)
	var area_hit := _hit(k, k.position + Vector2(0, -60), 40.0, true)
	check(s2.held and area_hit < plain * 0.75, "a Skirmish Line takes less from an area attack (%.1f of %.1f)" % [area_hit, plain])
	# Square: the middle's covered, area hurts more.
	var more := []
	for i in 2:
		more.append(await _hire("swordsman", Vector2(250 + i * 45, 500)))
	var sq = main.formation_ctl.make_formation(troops + more, "square")
	_settle(sq)
	await _frames(90)
	var mid_hit := _hit(a, a.position + Vector2(0, -60), 40.0)
	check(sq.held and mid_hit < 40.0 * 0.8, "the Square's middle is covered (%.1f)" % mid_hit)
	var sq_area := _hit(k, k.position + Vector2(0, -60), 40.0, true)
	check(sq_area > plain * 1.05, "...and packed close, area attacks hurt it more (%.1f)" % sq_area)
	# Phalanx: pikemen needed; slower.
	var p1 = await _hire("pikeman", Vector2(420, 700))
	var p2 = await _hire("pikeman", Vector2(470, 700))
	var ph = main.formation_ctl.make_formation([ks[0], ks[1], p1, p2], "phalanx")
	_settle(ph)
	await _frames(90)
	check(ph.held and p1.form_bonus.get("pike", 1.0) > 1.1 and p1.speed_mult() < 1.0, "a Phalanx holds: its pikes bite harder, it moves slower")
	var ph2 = main.formation_ctl.make_formation([ks[0], ks[1], ks[2]], "phalanx")
	_settle(ph2)
	await _frames(90)
	check(not ph2.held and "Pikemen" in ph2.lacks(), "a Phalanx without Pikemen gives nothing")
	# Custom: nothing.
	main.formation_ctl._slot_moved(ks[0])
	await _frames(30)
	check(not ph2.held and ks[0].form_bonus.is_empty(), "a custom shape gives no bonus")
	# The orders panel offers the new layouts, with their bonuses in the tips.
	main.selected = null
	main.group = troops.duplicate()
	main.hud.refresh(main)
	main.hud.orders_page = 0
	main.hud.toggle_orders(main)
	var ui: Dictionary = main.hud.orders_ui
	check(ui.has("formation") and ui.has("formation2") and ui["formation"].has("phalanx") and ui["formation2"].has("crescent"), "the orders panel offers all the formations")
	check("Held" in ui["formation"]["shield_wall"].tooltip_text, "...with what each gives in its tip")
	ui["formation2"]["skirmish"].emit_signal("pressed")
	check(main.formation_ctl.formation_of(a) != null and main.formation_ctl.formation_of(a).layout == "skirmish", "...and makes them")
	main.hud.toggle_orders(main)


# --- O ---

func _orders() -> void:
	await _fresh()
	main.wave_active = true
	var a = await _hire("archer", Vector2(320, 640))
	var g = _foe("goblin", Vector2(320, 520))
	g.speed = 0.0
	main.orders.give_order("reserve", true, [a])
	await _frames(60)
	check(a.reserve and a.target == null and g.hp == g.max_hp, "Hold in Reserve: an enemy in reach, and it starts nothing")
	main.orders.release([a])
	await _frames(60)
	check(not a.reserve and g.hp < g.max_hp, "...sent in, it fights")
	# Focus fire.
	var near = _foe("goblin", Vector2(320, 560))
	var far = _foe("goblin", Vector2(420, 500))
	near.speed = 0.0
	far.speed = 0.0
	main.orders.focus_fire(far, [a])
	await _frames(30)
	check(a.target == far, "Focus Fire: it goes for the one picked, not the nearest")
	# Through the click, as the player does it.
	main.selected = a
	main.orders.start_pick("focus")
	check(main.orders.pick_mode == "focus", "...picked with a click: waiting for it")
	main.input.pointer_down(near.position, MOUSE_BUTTON_LEFT)
	check(a.focus == near and main.orders.pick_mode == "", "...the enemy clicked is its focus")
	main.selected = null
	for e in [g, near, far]:
		if is_instance_valid(e):
			e.queue_free()
	await _frames(5)
	# Return to post.
	a.queue_free()
	var k = await _hire("swordsman", Vector2(320, 600))
	k.move_mode = "free"
	main.orders.give_order("return_post", true, [k])
	var o = _foe("goblin", Vector2(320, 430), 30.0)
	o.speed = 0.0
	for i in 400:
		await process_frame
		if not is_instance_valid(o):
			break
	check(not is_instance_valid(o), "a Knight on Free went and killed it")
	await _frames(2)
	check(k.returning or k.position.distance_to(k.post) < 20.0, "Return to Post: back to his post first")
	var o2 = _foe("goblin", Vector2(320, 520), 9999.0)
	o2.speed = 0.0
	await _frames(10)
	check(k.returning == false or k.target == null, "...and picks nothing on the way back")
	for i in 300:
		await process_frame
		if not k.returning:
			break
	check(not k.returning and k.position.distance_to(k.post) < 30.0, "...then he's home")
	o2.queue_free()
	# Disengage and Fall Back.
	var o3 = _foe("orc", k.position + Vector2(0, -20), 9999.0)
	o3.speed = 0.0
	await _frames(30)
	var post0: Vector2 = k.post
	main.orders.disengage([k])
	check(k.ordered and k.target == null, "Disengage: off at once, after no one")
	main.orders.fall_back([k])
	check(k.post.y > post0.y + 100.0 and k.ordered, "Fall Back with no point set: back behind his post")
	main.orders.start_pick("fallback", [k])
	main.input.pointer_down(Vector2(150, 680), MOUSE_BUTTON_LEFT)
	main.orders.fall_back([k])
	check(k.post.distance_to(Vector2(150, 680)) < 40.0, "...and to the fall-back point picked")
	o3.queue_free()
	# Self-preservation.
	var h = await _hire("swordsman", Vector2(200, 600))
	main.orders.give_order("retreat_at", 0.6, [h])
	check(h.danger_mode == "fall_back" and h.retreat_at == 0.6, "Self-Preservation: a threshold of 60%")
	h.hp = h.max_hp * 0.5
	h.danger_t = 2.0
	await _frames(3)
	check(h.retreating, "...at half health, under attack, he falls back")
	main.orders.give_order("retreat_at", 0.0, [h])
	check(h.danger_mode == "fight" and not h.retreating, "...Never: he fights on")
	# Intercept and Defend the Fallen.
	var w2 = await _hire("archer", Vector2(450, 640))
	main.orders.give_order("priority", "intercept", [w2])
	var deep = _foe("goblin", Vector2(470, 560))
	var high = _foe("goblin", Vector2(450, 470))
	deep.speed = 0.0
	high.speed = 0.0
	check(w2._priority_score(deep) > w2._priority_score(high), "Intercept: what's at its post first")
	var downed = await _hire("swordsman", Vector2(560, 560))
	downed.position = Vector2(600, 420)
	downed.take_damage(99999.0)
	main.orders.give_order("priority", "fallen", [w2])
	var over = _foe("goblin", Vector2(600, 400))
	over.speed = 0.0
	await process_frame
	check(w2._priority_score(over) > w2._priority_score(deep), "Defend the Fallen: whoever's over a downed ally first")
	for e in [deep, high, over]:
		e.queue_free()
	# Protect.
	var guard = await _hire("swordsman", Vector2(260, 560))
	var ward = await _hire("healer", Vector2(380, 660))
	main.orders.protect_unit(ward, [guard])
	check(guard.priority == "protect" and guard.protect == ward and guard.anchor == ward, "Protect: he keeps by the Healer and guards her")
	var at_ward = _foe("goblin", ward.position + Vector2(30, -20))
	var at_him = _foe("goblin", guard.position + Vector2(0, -20))
	check(guard._priority_score(at_ward) > guard._priority_score(at_him), "...whatever comes at her first")
	at_ward.queue_free()
	at_him.queue_free()
	# Flank.
	main.orders.give_order("flank", true, [guard, w2])
	check(guard.flank and not w2.flank, "Flank: for blades (an Archer doesn't)")
	var foe = _foe("orc", guard.position + Vector2(0, -150), 9999.0)
	foe.speed = 0.0
	foe.heading = Vector2.DOWN
	var spot: Vector2 = guard._flank_spot(foe)
	check(absf(spot.x - foe.position.x) > 10.0 and spot.y < foe.position.y + 5.0, "...he aims at its side, not its face")
	foe.queue_free()
	# The More page.
	main.selected = guard
	main.hud.refresh(main)
	main.hud.orders_page = 1
	main.hud.toggle_orders(main)
	var ui: Dictionary = main.hud.orders_ui
	check(ui.has("stance") and ui.has("retreat_at") and ui.has("return_post") and ui.has("cmd"), "the More page has Stance, Retreat at, After a kill, Orders")
	ui["stance"]["reserve"].emit_signal("pressed")
	check(guard.reserve and ui["stance"]["reserve"].button_pressed, "...Reserve from the panel")
	ui["retreat_at"][0.4].emit_signal("pressed")
	check(guard.danger_mode == "fall_back" and absf(guard.retreat_at - 0.4) < 0.01, "...Retreat at 40%")
	main.hud.toggle_orders(main)
	main.hud.orders_page = 0
	# Kept in a record.
	var rec: Dictionary = main.rules._unit_record(guard)
	var back = main.rules._make_unit(rec)
	check(back.reserve and absf(back.retreat_at - 0.4) < 0.01 and back.danger_mode == "fall_back" and back.flank, "the advanced orders are kept in a unit's record")
