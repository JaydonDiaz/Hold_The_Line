extends RefCounted
## Upgrade presets: a troop's build (the order its upgrades were bought in) saved per kind,
## in two slots, and put on other troops of that kind: the next steps of it are bought, in
## order, as far as the gold goes and the usual limits allow (six upgrades, Tier IV, the
## campaign's training). Kept in user://presets.cfg ("" in tests: kept only for the battle).
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const VERSION := 1
const SLOTS := ["A", "B"]

var main
var path := "user://presets.cfg"
var _mem := {}   # kind:slot -> build, when there's no file


func _init(m) -> void:
	main = m
	if not Campaign.base_path == "user://campaign.cfg":
		path = ""   # (a test, on a save of its own: the player's presets are left alone)


## The order w's upgrades were bought in (an old troop with no log: path by path).
static func build_of(w) -> Array:
	if not w.upgrade_log.is_empty():
		return w.upgrade_log.duplicate()
	var out := []
	for p in w.tiers.size():
		for i in w.tiers[p]:
			out.append(p)
	return out


func save(w, slot: String) -> bool:
	var b := build_of(w)
	if b.is_empty():
		main.hud.show_message("Upgrade it first: its build is what's saved")
		return false
	_mem["%s:%s" % [w.kind, slot]] = b
	if path != "":
		var cf := ConfigFile.new()
		cf.load(path)
		cf.set_value("meta", "version", VERSION)
		cf.set_value(w.kind, slot, b)
		cf.save(path)
	main.effects.spawn_text(w.position + Vector2(0, -50), "Build %s saved" % slot, Color(0.75, 0.9, 1.0))
	return true


func get_build(kind: String, slot: String) -> Array:
	if path != "" and FileAccess.file_exists(path):
		var cf := ConfigFile.new()
		if cf.load(path) == OK and cf.has_section_key(kind, slot):
			var v = cf.get_value(kind, slot)
			if v is Array:
				return v.filter(func(p): return (p is int or p is float) and int(p) >= 0 and int(p) < 4).map(func(p): return int(p))
	return _mem.get("%s:%s" % [kind, slot], [])


## Puts build `slot` on these troops (each of its own kind's build). Returns upgrades bought.
func apply(units: Array, slot: String) -> int:
	var bought := 0
	var short := false
	for w in units:
		if not is_instance_valid(w) or w.summoned or w.clone_of != null or w.broken:
			continue
		var b := get_build(w.kind, slot)
		if b.is_empty():
			continue
		# Where it is on the way: the steps it already has are skipped (by count per path).
		var have := {}
		for i in b.size():
			var p: int = b[i]
			have[p] = int(have.get(p, 0)) + 1
			if w.tiers[p] >= have[p]:
				continue
			if w.tiers[p] != have[p] - 1 or w.path_state(p) != "ok":
				break   # (a build that doesn't fit what it has: stop there)
			var cost: int = w.upgrade_cost(p)
			if main.gold < cost:
				short = true
				break
			main.gold -= cost
			w.upgrade(p)
			bought += 1
	if bought > 0:
		main.effects.sfx("upgrade")
	main.hud.show_message(("%d upgrade%s bought" % [bought, "" if bought == 1 else "s"]) + (" (not enough gold for the rest)" if short else "") if bought > 0 or short else "No saved build %s for these, or nothing left to buy" % slot)
	return bought
