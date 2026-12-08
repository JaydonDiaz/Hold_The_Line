extends Node2D
## An Alchemist's charge (Trapcraft), set in the enemy's way (or left behind as it dodges). Arms after a
## moment, then blows up when an enemy on foot steps on it, hurting everything in the
## blast. It stays put until something sets it off, even between waves.

const Sprites = preload("res://scripts/art/sprites.gd")
const ARM_TIME := 0.6
const TRIGGER := 12.0   # how close an enemy's edge must come to set it off

var main
var damage := 25.0
var radius := 40.0
var stun := 0.0
var slow := []      # [strength, seconds] (Crippling Charges): what the blast catches is slowed
var poison := {}    # with Alchemical Mines: the flasks' poison and acid come along
var corrode := {}
var source := 0     # instance id of the Alchemist that laid it (its poison doesn't stack with others')
var credit := ""    # campaign XP: the unit kind that laid it
var credit_by = null   # ...and the soldier (veterancy)
var t := 0.0


func _process(delta: float) -> void:
	if main.campaign:
		main.credit = credit
	main.credit_by = credit_by
	t += delta
	queue_redraw()
	if t < ARM_TIME:
		return
	for e in main.battlefield.get_enemies():
		if not e.flying and e.position.distance_to(position) <= TRIGGER + e.radius:
			_explode()
			return


func _explode() -> void:
	if is_queued_for_deletion():
		return
	var layer = instance_from_id(source) if is_instance_id_valid(source) else null
	if layer != null and not layer.synergy.is_empty():
		main.interactions.fire(layer, "trap", null, {"at": position, "trap": self})
	if main.terrain.visible:
		main.terrain.blast(position, radius, "explosive", damage)
	for e in main.battlefield.get_enemies():
		if e.flying or e.position.distance_to(position) > radius + e.radius:
			continue
		e.take_damage(damage, true, "explosive")   # (a blast: it hurts a Slime too)
		if e.dead:
			continue
		if stun > 0.0:
			e.apply_stun(stun)
		if not slow.is_empty():
			e.apply_slow(slow[0], slow[1])
		if not poison.is_empty():
			e.apply_poison(poison["dps"], poison["duration"], poison["stacks"], source)
		if not corrode.is_empty():
			e.apply_corrode(corrode["amount"], corrode["duration"])
	main.effects.spawn_burst(position, radius, Color(1.0, 0.55, 0.2))
	main.effects.spawn_burst(position, radius * 0.5, Color(1.0, 0.95, 0.6))
	main.effects.sfx("boom", 1.2)
	if not poison.is_empty():
		main.effects.spawn_burst(position, radius * 0.8, Color(0.55, 1.0, 0.3))
	queue_free()


func _draw() -> void:
	# A squat clay pot half-buried in the dirt, its fuse light blinking once armed.
	var a := minf(t / ARM_TIME, 1.0)
	draw_set_transform(Vector2(0, 3), 0, Vector2(1, 0.45))
	Sprites.disc(self, Vector2.ZERO, 8.0, Color(0, 0, 0, 0.3 * a))
	draw_set_transform(Vector2.ZERO)
	Sprites.disc(self, Vector2(0, 0), 6.0, Color(0.1, 0.07, 0.1, 0.9))
	Sprites.disc(self, Vector2(0, 0), 4.5, Color(0.55, 0.35, 0.2, 0.9) if poison.is_empty() else Color(0.4, 0.55, 0.25, 0.9))
	draw_rect(Rect2(-1.5, -8, 3, 3), Color(0.1, 0.07, 0.1, 0.9))
	if t >= ARM_TIME and int(t * 2.5) % 2 == 0:
		Sprites.disc(self, Vector2(0, -8), 2.0, Color(1.0, 0.3, 0.2))
