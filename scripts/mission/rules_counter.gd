extends "res://scripts/mission/rules_pass.gd"
## Counteroffensive (spec section 19): defend, then strike back, field by field. It starts as
## a defence of your camp at the bottom (enemies getting past count, as in Hold the Pass).
## After each wave there's an opening: the next enemy-held position up the field (a
## crossroads, a farm, a ridge) can be taken, its garrison beaten and the ground held for a
## moment, before the opening closes. Take it and it becomes your new line: the enemy's next
## wave is a counterattack on it, and if they win it back you're pushed back to the line
## before. Miss the opening and you hold where you are for another wave. Take the last
## position and hold it through one more counterattack to win. It rewards reserves, mobile
## troops and moving groups in formation.
##
## Mission data: "type": "counter", "limit" (as Hold the Pass), "counter": {"positions":
##   [{"name", "at", "radius", "garrison": [kinds]}] bottom to top, "opening": seconds to take
##   one (default 40), "take": seconds of holding it unopposed to take it (default 10)}

const Objective = preload("res://scripts/mission/objective.gd")

var zones: Array = []     # the positions, bottom to top (Objective zones)
var held := -1            # the position that's your line (-1: the camp)
var phase := "defend"     # "defend": a wave on your line; "opening": time to take the next
var open_left := 0.0
var taken_count := 0
var pushed_back := 0
var won_it := false


func _c() -> Dictionary:
	return mission.get("counter", {})


func start() -> void:
	for p in _c().get("positions", []):
		var z := Objective.new()
		z.setup(main, {"id": p.get("name", "position"), "kind": "zone", "name": p.get("name", "the position"), "at": p.get("at", Vector2(320, 400)),
				"radius": p.get("radius", 70.0)})
		main.waves.add_objective(z)
		zones.append(z)


func objectives() -> Array:
	return zones


func followable() -> Array:
	return []


func guards() -> bool:
	return held >= 0


## The position up for taking now (null: none, or no opening).
func target_zone():
	if phase != "opening" or held + 1 >= zones.size():
		return null
	return zones[held + 1]


## The enemy goes for your line (the position you hold, if any); before you hold one, for
## the camp at the bottom, as in Hold the Pass.
func enemy_goal(_e):
	if held >= 0 and held < zones.size():
		return zones[held]
	return null


func objective_only() -> bool:
	return held >= 0


## No new wave while an opening's being fought for.
func holds_waves() -> bool:
	return phase == "opening"


func wave_cleared(_n: int) -> bool:
	if won_it:
		return not endless()
	if held == zones.size() - 1 and held >= 0:
		# The last position held through its counterattack: the push is done.
		if endless():
			_new_push()
			return false
		won_it = true
		return true
	if not endless() and main.missions.scripted() and _n >= main.missions.last_wave():
		main.hud.show_message("The push has run out of time.")
		main.modes.call_deferred("_finish", false)   # (the last wave, and the positions not all taken)
		return false
	_open()
	return false


## The wave's beaten back: an opening to take the next position, garrison and all.
func _open() -> void:
	if held + 1 >= zones.size():
		return
	phase = "opening"
	open_left = float(_c().get("opening", 40.0))
	var z = zones[held + 1]
	z.progress = 0.0
	var spec: Dictionary = _c().get("positions", [])[held + 1]
	var n := 0
	for kind in spec.get("garrison", ["goblin", "goblin", "orc"]):
		var at: Vector2 = z.position + Vector2.from_angle(n * 2.1) * z.zone_r * 0.5
		main.waves._spawn_enemy(kind, main.missions.wave_level(maxi(main.wave, 1)), main.paths.open_spot(at))
		n += 1
	main.effects.sfx("horn")
	main.hud.show_message("An opening! Take %s within %ds: beat its garrison and hold the ground." % [z.label, ceili(open_left)])


## Endless: a fresh push from the camp, the positions back in enemy hands.
func _new_push() -> void:
	held = -1
	for z in zones:
		z.progress = 0.0
	main.gold += 150
	main.hud.show_message("The push is done: +150 gold. They've regrouped up the field: again!")
	_open()


func process(delta: float) -> void:
	if main.game_over or main.deploying:
		return
	# Your line: if they drive you off it (only they on it, long enough), you're pushed back.
	if held >= 0 and phase == "defend":
		var z = zones[held]
		var counts := _counts(z)
		if counts[1] > 0 and counts[0] == 0:
			z.progress = maxf(z.progress - delta / float(_c().get("take", 10.0)) * 0.5, 0.0)
			if z.progress <= 0.0:
				_pushed_back()
		elif counts[0] > 0 and counts[1] == 0:
			z.progress = minf(z.progress + delta / float(_c().get("take", 10.0)), 1.0)
	if phase != "opening":
		return
	var t = target_zone()
	if t == null:
		phase = "defend"
		return
	open_left -= delta
	var c := _counts(t)
	t.contested = c[0] > 0 and c[1] > 0
	if c[0] > 0 and c[1] == 0:
		t.progress = minf(t.progress + delta / float(_c().get("take", 10.0)), 1.0)
	elif c[1] > 0 and c[0] == 0:
		t.progress = maxf(t.progress - delta / float(_c().get("take", 10.0)), 0.0)
	if t.progress >= 1.0:
		_taken()
	elif open_left <= 0.0:
		phase = "defend"
		t.progress = 0.0
		main.hud.show_message("The opening's closed. Hold where you are: they're coming again.")
		main.effects.sfx("horn")


## [yours, theirs] in zone z.
func _counts(z) -> Array:
	var mine := 0
	var theirs := 0
	for w in main.battlefield.get_warriors():
		if w.is_active() and not w.is_emplacement() and w.position.distance_to(z.position) <= z.zone_r:
			mine += 1
	for e in main.battlefield.enemies_near(z.position, z.zone_r + 30.0):
		if not e.dead and not e.flying and e.position.distance_to(z.position) <= z.zone_r:
			theirs += 1
	return [mine, theirs]


## Position taken: it's your new line. Dig in: the counterattack comes for it.
func _taken() -> void:
	held += 1
	taken_count += 1
	phase = "defend"
	main.gold += 60 + 20 * held
	main.effects.sfx("fanfare")
	var z = zones[held]
	main.effects.spawn_burst(z.position, z.zone_r, Color(1.0, 0.9, 0.5))
	if held == zones.size() - 1:
		main.hud.show_message("%s is ours, the last of them! Hold it through their counterattack." % z.label.capitalize())
	else:
		main.hud.show_message("%s is ours: our new line. Dig in, they'll counterattack!" % z.label.capitalize())
	main.events.emit("position_taken", {"name": z.label})
	for e in main.battlefield.get_enemies():
		e.goal = z   # (everything left turns on it)


func _pushed_back() -> void:
	var z = zones[held]
	z.progress = 0.0
	held -= 1
	pushed_back += 1
	spoil("They took a position back")
	main.effects.sfx("horn")
	main.hud.show_message("They've taken %s back! We're pushed back to %s." % [z.label, zones[held].label if held >= 0 else "the camp"])
	for e in main.battlefield.get_enemies():
		e.goal = enemy_goal(e)


func wave_text() -> String:
	return "Wave %d" % main.wave


func status() -> String:
	var line: String = zones[held].label if held >= 0 else "the camp"
	if phase == "opening" and target_zone() != null:
		var t = target_zone()
		return "Take %s: %d%%%s  ·  %ds  ·  past %d of %d" % [t.label, roundi(t.progress * 100.0), "  ·  contested" if t.contested else "",
				ceili(open_left), through, limit()]
	return "Hold %s  ·  positions %d of %d  ·  past %d of %d" % [line, held + 1, zones.size(), through, limit()]


func panel_status() -> String:
	return "Line %d/%d" % [held + 1, zones.size()]


func score() -> int:
	return taken_count if endless() else (zones.size() * 10 - pushed_back * 5 + (limit() - through))


func score_text(s: int) -> String:
	return "%d positions taken" % s if endless() else "%d points" % s


func summary(won: bool) -> String:
	if won:
		return "Every position taken and held (pushed back %d time%s)." % [pushed_back, "" if pushed_back == 1 else "s"]
	if through > limit():
		return "Too many broke through (%d, with %d allowed) with %d of %d positions taken." % [through, limit(), held + 1, zones.size()]
	return "The push stalled at %d of %d positions." % [held + 1, zones.size()]
