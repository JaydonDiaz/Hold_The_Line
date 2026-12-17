extends "res://scripts/mission/rules.gd"
## Siege Defense (spec section 19): the castle stands behind rings of walls, each with its
## gates. The enemy goes for the outermost ring still standing, gate by gate; when every
## gate in a ring is down it's breached, and the next ring in is what they're after. Losing
## a ring isn't losing the battle: fall back (the Fall back order, key Y, sends every troop
## behind the next ring, keeping its place across the field) and hold there. Once every
## ring is down, the keep (the castle) is all that's left: it falling loses, as ever.
## Clear the last wave with the keep standing to win; the fewer rings lost, the better.
##
## Mission data: "type": "siege", "siege": {"layers": [{"name", "y", "gates": [{"at", "hp",
##   "name"}]}], outermost first; "mend": waves between the masons rebuilding the
##   outermost fallen ring (endless only; default 4)}
## Endless: the masons rebuild a ring now and then, and the score is the waves held.

const Objective = preload("res://scripts/mission/objective.gd")
const BEHIND := 46.0   # how far behind a ring's line its defenders take their posts

var layers: Array = []     # [{"name", "y", "gates": [Objective], "line": Objective, "down": bool}]
var ring := 0              # the outermost ring still standing (layers.size(): only the keep)
var called := true         # the Fall back order for the current ring has been given
var lost_rings := 0
var mend_in := 0


func _s() -> Dictionary:
	return mission.get("siege", {})


func start() -> void:
	for l in _s().get("layers", []):
		var entry := {"name": l.get("name", "the wall"), "y": float(l.get("y", 400)), "gates": [], "down": false}
		var line := Objective.new()
		line.setup(main, {"id": entry["name"], "kind": "line", "name": entry["name"], "at": Vector2(320, entry["y"])})
		main.waves.add_objective(line)
		entry["line"] = line
		for g in l.get("gates", []):
			var o := Objective.new()
			o.setup(main, {"id": g.get("name", "gate"), "kind": "gate", "name": g.get("name", "The gate"), "at": g.get("at", Vector2(320, entry["y"])),
					"hp": g.get("hp", 800)})
			main.waves.add_objective(o)
			o.destroyed.connect(on_objective_lost)
			entry["gates"].append(o)
		layers.append(entry)
	var all := []
	for e in layers:
		all += e["gates"]
	main.paths.set_objectives(all)
	mend_in = int(_s().get("mend", 4))


func objectives() -> Array:
	var out := []
	for e in layers:
		out += e["gates"]
		out.append(e["line"])
	return out


func followable() -> Array:
	return []


func guards() -> bool:
	return true


## The gates still standing in ring i.
func standing(i: int) -> Array:
	if i >= layers.size():
		return []
	return (layers[i]["gates"] as Array).filter(func(o): return not o.dead)


## Every enemy goes for the nearest standing gate of the outermost ring still up; with
## every ring down, the keep (null: the castle).
func enemy_goal(e):
	var gates := standing(ring)
	if gates.is_empty():
		return null
	var best = gates[0]
	for o in gates:
		if o.position.distance_to(e.position) < best.position.distance_to(e.position):
			best = o
	return best


func on_objective_lost(_o) -> void:
	if ring >= layers.size() or not standing(ring).is_empty():
		return
	# Breached: the ring is down. Not the end: there's a ring behind it, or the keep.
	layers[ring]["down"] = true
	lost_rings += 1
	spoil("A ring of the walls was breached")
	main.events.emit("breach", {"ring": ring})
	var name: String = layers[ring]["name"]
	ring += 1
	while ring < layers.size() and standing(ring).is_empty():
		layers[ring]["down"] = true
		ring += 1
	called = false
	main.effects.sfx("horn")
	if ring < layers.size():
		main.hud.show_message("The %s is breached! Fall back behind the %s [Y]" % [name.to_lower(), layers[ring]["name"].to_lower()])
	else:
		main.hud.show_message("The %s is breached! Fall back to the keep [Y]: it must not fall." % name.to_lower())


## The line troops fall back to now: behind the outermost ring still up, or before the keep.
func fallback_y() -> float:
	if ring < layers.size():
		return float(layers[ring]["y"]) + BEHIND
	return main.CASTLE_Y - 60.0


func action_label() -> String:
	return "" if called or main.game_over else "Fall back [Y]"


## Fall back: every troop takes a post behind the next ring (keeping its place across the
## field) and goes there now. Emplacements stay where they were built.
func action() -> void:
	if called or main.game_over:
		return
	called = true
	var y := fallback_y()
	for w in main.battlefield.get_warriors():
		if not w.is_active() or w.is_emplacement() or w.wall_guard or w.summoned or w.post.y >= y:
			continue
		w.anchor = null
		var p: Vector2 = main.paths.open_spot(main.hiring._clamp_post(Vector2(w.post.x, y + randf_range(-12.0, 12.0))))
		if w.guard_area.has_area():
			w.guard_area.position += p - w.post
		w.order_to(p)
		if w.move_mode == "free":
			w.move_mode = "guard"
			w.guard_around(120.0)
	main.hud.show_message("Falling back behind the %s!" % (layers[ring]["name"].to_lower() if ring < layers.size() else "keep's walls"))


func wave_cleared(n: int) -> bool:
	if endless():
		_mend()
		return false
	return super.wave_cleared(n)


## Endless: every few waves the masons put the outermost fallen ring back up.
func _mend() -> void:
	mend_in -= 1
	if mend_in > 0 or ring == 0:
		return
	mend_in = int(_s().get("mend", 4))
	ring -= 1
	layers[ring]["down"] = false
	for o in layers[ring]["gates"]:
		o.dead = false
		o.hp = o.max_hp
		o.queue_redraw()
	main.paths.invalidate()
	called = true
	main.hud.show_message("The masons have rebuilt the %s!" % layers[ring]["name"].to_lower())
	main.effects.sfx("upgrade")


func status() -> String:
	if ring >= layers.size():
		return "Every ring is down: hold the keep!  ·  rings lost %d of %d" % [lost_rings, layers.size()]
	var gates := standing(ring)
	return "Holding the %s: %d gate%s standing  ·  rings behind it %d" % [layers[ring]["name"].to_lower(), gates.size(),
			"" if gates.size() == 1 else "s", layers.size() - ring - 1]


func panel_status() -> String:
	return "Ring %d/%d" % [mini(ring + 1, layers.size()), layers.size()] if ring < layers.size() else "The keep"


func score() -> int:
	return main.wave if endless() else (layers.size() - lost_rings) * 100 + int(100.0 * main.castle_hp / maxf(main.castle_max, 1.0))


func score_text(s: int) -> String:
	return "%d waves" % s if endless() else "%d ring%s held" % [s / 100, "" if s / 100 == 1 else "s"]


func summary(won: bool) -> String:
	if won:
		return "The keep held, with %d of %d rings of the walls still standing." % [layers.size() - lost_rings, layers.size()]
	return "The keep fell after %d of %d rings were breached." % [lost_rings, layers.size()]


func save_state(troops: Array) -> Dictionary:
	var d := super(troops)
	d["down"] = layers.map(func(l): return l["down"])
	return d


func load_state(d: Dictionary, troops: Array) -> void:
	super(d, troops)
	var down: Array = d.get("down", [])
	for i in mini(down.size(), layers.size()):
		layers[i]["down"] = down[i]
