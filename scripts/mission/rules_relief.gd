extends "res://scripts/mission/rules.gd"
## Relief Force (spec section 19): an allied town up the field is under siege, and your army
## starts at the bottom, at its camp, with the road between. The town's own defenders hold
## it as best they can, fighting on their own (you can't give them orders yet), and the
## longer you take the more of them fall and the more the town is battered. Raiders come down
## the road at you as you go. Reach the town (any of your troops at its walls, with the
## besiegers there beaten back) and it's relieved: its surviving defenders join your army,
## the town pays what it can, and from then on it's a defence of the town together, against
## everything the enemy has left. The town falling loses.
##
## Mission data: "type": "relief", "relief": {"town": {"at", "hp", "name"}, "radius": how near
##   is "at its walls" (default 130), "defenders": [{"kind", "at", "tiers"}], "besiegers":
##   [[kind, at]...] (already at the walls at the start), "raid": one wave enemy in this many
##   comes down the road at you before the town is relieved (default 2), "gold": paid when
##   it's relieved (default 150)}

const Objective = preload("res://scripts/mission/objective.gd")
const Data = preload("res://scripts/data/data.gd")

var town
var defenders: Array = []
var relieved := false
var relieved_at := 0.0
var elapsed := 0.0
var spawned := 0
var raided := 0      # raiders that got down to the camp
var seeding := false # the besiegers being put at the walls (they're there for the town)


func _r() -> Dictionary:
	return mission.get("relief", {})


func has_castle() -> bool:
	return false


func radius() -> float:
	return float(_r().get("radius", 130.0))


func start() -> void:
	var t: Dictionary = _r().get("town", {})
	town = Objective.new()
	town.setup(main, {"id": "town", "kind": "exchange" if t.get("grand", false) else "workshop", "name": t.get("name", "The town"),
			"at": t.get("at", Vector2(320, 200)), "hp": t.get("hp", 1600)})
	main.waves.add_objective(town)
	town.destroyed.connect(on_objective_lost)
	main.paths.set_objectives([town])
	var k: float = main.FIELD_W / 640.0
	for d in _r().get("defenders", []):
		var at: Vector2 = d["at"]
		var w = Warrior_.new()
		w.setup(d["kind"], Data.WARRIORS[d["kind"]], main, main.paths.open_spot(Vector2(at.x * k, at.y)))
		w.spent = 0
		if d.has("tiers"):
			w.tiers = (d["tiers"] as Array).duplicate()
			w._apply_upgrades()
			w.hp = w.max_hp
		w.independent = true   # (the town's own: not yours to order until it's relieved)
		w.move_mode = "guard"
		w.guard_around(radius())
		w.position = w.post
		main.warrior_layer.add_child(w)
		main.missions.temp_allies.append(w)
		defenders.append(w)
	seeding = true
	for b in _r().get("besiegers", []):
		var at: Vector2 = b[1]
		main.waves._spawn_enemy(b[0], main.missions.wave_level(1), main.paths.open_spot(Vector2(at.x * k, at.y)))
	seeding = false


func objectives() -> Array:
	return [town] if town != null else []


func followable() -> Array:
	return []


func guards() -> bool:
	return relieved


## Before the town's relieved, some of every wave comes down the road for your army (null:
## the bottom of the field, where your camp is); the rest, and everything after, for the town.
func enemy_goal(_e):
	if town == null or town.dead:
		return null
	if not relieved and not seeding:
		spawned += 1
		if spawned % int(_r().get("raid", 2)) == 0:
			return null
	return town


func on_reached_bottom(e) -> bool:
	raided += 1
	spoil("Raiders reached the camp")
	var lost := mini(main.gold, 15)
	main.gold -= lost
	main.effects.spawn_text(Vector2(e.position.x, main.CASTLE_Y - 20), "Raided! -%dg" % lost, Color(1, 0.4, 0.3))
	return true


func on_objective_lost(_o) -> void:
	if not main.game_over:
		main.modes.call_deferred("_finish", false)


func process(delta: float) -> void:
	if main.game_over or relieved or town == null or main.deploying:
		return
	elapsed += delta
	# At its walls: any of yours there, and the besiegers beaten back from it.
	var here := false
	for w in main.battlefield.get_warriors():
		if w.is_active() and not w.independent and not w.is_emplacement() and w.position.distance_to(town.position) <= radius():
			here = true
			break
	if not here:
		return
	for e in main.battlefield.enemies_near(town.position, radius()):
		if not e.dead and not e.flying:
			return
	_relieve()


## The town is relieved: its defenders are yours now, and it pays what it can.
func _relieve() -> void:
	relieved = true
	relieved_at = elapsed
	var alive := 0
	for w in defenders:
		if is_instance_valid(w) and not w.is_queued_for_deletion():
			w.independent = false
			alive += 1
	var pay := int(_r().get("gold", 150))
	main.gold += pay
	main.effects.sfx("fanfare")
	main.effects.spawn_burst(town.position, 60.0, Color(1.0, 0.9, 0.5))
	main.hud.show_message("%s is relieved! %d of its defenders join you, +%d gold. Now hold it together." % [town.label, alive, pay])
	main.events.emit("relieved", {"defenders": alive, "time": elapsed})
	# Enemies sent at the camp turn on the town.
	for e in main.battlefield.get_enemies():
		if e.goal == null:
			e.goal = town


func status() -> String:
	if town == null:
		return ""
	var hp := roundi(100.0 * town.hp / maxf(town.max_hp, 1.0))
	var standing := defenders.filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion() and w.is_active()).size()
	if relieved:
		return "Hold %s together: %d%%" % [town.label, hp]
	return "Relieve %s: %d%%, %d defenders standing  ·  %ds on the road" % [town.label, hp, standing, floori(elapsed)]


func panel_status() -> String:
	return "Town %d%%" % roundi(100.0 * town.hp / maxf(town.max_hp, 1.0)) if town != null else ""


## The town must be relieved to win: clearing the last wave before that doesn't count.
func wave_cleared(n: int) -> bool:
	if not relieved:
		return false
	return super.wave_cleared(n)


func score() -> int:
	return main.wave if endless() else roundi(100.0 * town.hp / maxf(town.max_hp, 1.0))


func score_text(s: int) -> String:
	return "%d waves" % s if endless() else "the town at %d%%" % s


func summary(won: bool) -> String:
	if won:
		return "%s held, relieved after %ds on the road, at %d%%." % [town.label, floori(relieved_at), roundi(100.0 * town.hp / maxf(town.max_hp, 1.0))]
	if not relieved:
		return "%s fell before the relief force reached it." % town.label
	return "%s fell after it was relieved." % town.label


func save_state(troops: Array) -> Dictionary:
	var d := super(troops)
	d["defenders"] = defenders.filter(func(w): return is_instance_valid(w) and troops.has(w)).map(func(w): return troops.find(w))
	return d


func load_state(d: Dictionary, troops: Array) -> void:
	super(d, troops)
	defenders = (d.get("defenders", []) as Array).filter(func(i): return i < troops.size() and troops[i] != null).map(func(i): return troops[i])
