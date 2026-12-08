extends "res://scripts/mission/rules.gd"
## Encirclement (spec section 19): a position in the middle of the field (a hill fort) is
## surrounded, and the enemy comes at it from every side: over the top as ever, and round
## the flanks and from behind. Each wave has its heaviest side (said when it starts, and on
## the status line), so the defence has to shift with it; there's never enough to cover
## everything at once. Every few waves a reserve can be called in (the Call the reserve order,
## key Y): fresh troops at the fort, to send where they're needed. No castle: the fort
## falling loses. Clear the last wave with it standing to win.
##
## Mission data: "type": "encircle", "encircle": {"at", "hp", "name": the fort,
##   "sides": the sides they come from (of "north", "east", "west", "south"; default all),
##   "heavy": share of a wave from its heaviest side (default 0.5),
##   "reserve": {"every": waves between reserves, "troops": [[kind, n, tiers]...]}}

const Objective = preload("res://scripts/mission/objective.gd")
const Data = preload("res://scripts/data/data.gd")
const SIDE_NAMES := {"north": "the north", "east": "the east", "west": "the west", "south": "behind"}

var fort
var heavy_side := "north"
var seen_wave := 0
var reserve_ready := false
var reserves_called := 0
var rng := RandomNumberGenerator.new()


func _e() -> Dictionary:
	return mission.get("encircle", {})


func has_castle() -> bool:
	return false


func show_camp() -> bool:
	return false


func sides() -> Array:
	return _e().get("sides", ["north", "east", "west", "south"])


func start() -> void:
	fort = Objective.new()
	fort.setup(main, {"id": "fort", "kind": "watchtower", "name": _e().get("name", "The hill fort"), "at": _e().get("at", Vector2(320, 430)),
			"hp": _e().get("hp", 1500)})
	main.waves.add_objective(fort)
	fort.destroyed.connect(on_objective_lost)
	main.paths.set_objectives([fort])
	rng.seed = hash(str(mission.get("name", "encircle")))


func objectives() -> Array:
	return [fort] if fort != null else []


func followable() -> Array:
	return []


func guards() -> bool:
	return true


func objective_only() -> bool:
	return true


func enemy_goal(_e_):
	return fort if fort != null and not fort.dead else null


func on_reached_bottom(_e_) -> bool:
	return true   # (nothing down there for them: they've wandered off)


func on_objective_lost(_o) -> void:
	if not main.game_over:
		main.modes.call_deferred("_finish", false)


## Where the next enemy comes in: from the wave's heaviest side about `heavy` of the time,
## otherwise from any of the others.
func spawn_point(r: float) -> Vector2:
	var side := heavy_side
	if rng.randf() >= float(_e().get("heavy", 0.5)):
		side = sides().pick_random()
	var w: float = main.FIELD_W
	var p := Vector2.INF
	match side:
		"north":
			return Vector2.INF   # (by the field's lanes, as ever)
		"east":
			p = Vector2(w - r - 6.0, rng.randf_range(170.0, main.CASTLE_Y - 80.0))
		"west":
			p = Vector2(r + 6.0, rng.randf_range(170.0, main.CASTLE_Y - 80.0))
		"south":
			p = Vector2(rng.randf_range(w * 0.15, w * 0.85), main.CASTLE_Y - r - 10.0)
	return main.paths.open_spot(p)


func process(_delta: float) -> void:
	if main.game_over:
		return
	if main.wave != seen_wave and main.wave_active:
		seen_wave = main.wave
		_new_wave()


## A wave starts: its heaviest side, said aloud; a reserve now and then.
func _new_wave() -> void:
	var s := sides()
	var before := heavy_side
	heavy_side = s[rng.randi() % s.size()]
	if s.size() > 1 and heavy_side == before:
		heavy_side = s[(s.find(heavy_side) + 1) % s.size()]   # (the weight shifts every wave)
	main.hud.show_message("The heaviest attack comes from %s!" % SIDE_NAMES.get(heavy_side, heavy_side))
	main.effects.sfx("horn")
	var every := int(_e().get("reserve", {}).get("every", 0))
	if every > 0 and seen_wave > 1 and (seen_wave - 1) % every == 0 and not reserve_ready:
		reserve_ready = true
		main.hud.show_message("A reserve is ready at the fort: call it in [Y]")


func action_label() -> String:
	return "Call the reserve [Y]" if reserve_ready and not main.game_over else ""


## The reserve comes out of the fort: fresh troops, posted round it, the player's to send.
func action() -> void:
	if not reserve_ready or main.game_over:
		return
	reserve_ready = false
	reserves_called += 1
	var at: Vector2 = fort.position + Vector2(0, 60)
	var n := 0
	for row in _e().get("reserve", {}).get("troops", []):
		for i in int(row[1]):
			var spot: Vector2 = main.paths.open_spot(main.hiring._clamp_post(at + Vector2.from_angle(n * 1.3) * (30.0 + 8.0 * n)))
			var w = Warrior_.new()
			w.setup(row[0], Data.WARRIORS[row[0]], main, spot)
			w.spent = 0
			if row.size() > 2:
				w.tiers = (row[2] as Array).duplicate()
				w._apply_upgrades()
				w.hp = w.max_hp
			w.position = fort.position
			main.warrior_layer.add_child(w)
			main.missions.temp_allies.append(w)
			n += 1
	main.effects.spawn_burst(fort.position, 50.0, Color(0.9, 0.85, 0.6))
	main.effects.sfx("horn", 1.2)
	main.hud.show_message("The reserve is out: %d troops at the fort. Send them where they're needed!" % n)


func wave_text() -> String:
	return "Wave %d" % main.wave if endless() else "Wave %d/%d" % [main.wave, main.missions.last_wave()]


func status() -> String:
	if fort == null:
		return ""
	var s := "%s: %d%%" % [fort.label, roundi(100.0 * fort.hp / maxf(fort.max_hp, 1.0))]
	if main.wave_active:
		s += "  ·  heaviest from %s" % SIDE_NAMES.get(heavy_side, heavy_side)
	if reserve_ready:
		s += "  ·  reserve ready [Y]"
	return s


func panel_status() -> String:
	return "Fort %d%%" % roundi(100.0 * fort.hp / maxf(fort.max_hp, 1.0)) if fort != null else ""


func score() -> int:
	return main.wave if endless() else roundi(100.0 * fort.hp / maxf(fort.max_hp, 1.0))


func score_text(s: int) -> String:
	return "%d waves" % s if endless() else "the fort at %d%%" % s


func summary(won: bool) -> String:
	if won:
		return "%s held on every side, at %d%% (%d reserve%s called)." % [fort.label, roundi(100.0 * fort.hp / maxf(fort.max_hp, 1.0)),
				reserves_called, "" if reserves_called == 1 else "s"]
	return "%s fell to the encirclement on wave %d." % [fort.label, main.wave]
