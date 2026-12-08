extends RefCounted
## Stat modifiers on a unit, from anything that isn't an upgrade: veterancy now; elite foes'
## modifiers and relics later. Each is a named set of multipliers kept on the unit
## (`w.mods`: id -> {stat: value}); the id is its stacking key, so the same effect given
## twice replaces itself rather than stacking. Applied in one place, at the end of
## warrior._apply_upgrades(), after the upgrade paths, in id order (so it's repeatable).
##
## Stats: "hp", "damage", "speed", "range", "splash", "song_radius", "slow_time", "freeze_time" multiply;
## "rate" multiplies the attack cooldown (below 1 is quicker); "armor" adds (capped);
## "down" multiplies how long a downed troop lasts before it's lost.

const ARMOR_CAP := 0.75
const MULT_STATS := {"hp": "max_hp", "damage": "damage", "speed": "move_speed", "range": "attack_range",
		"splash": "splash", "song_radius": "song_radius", "slow_time": "slow_time", "rate": "cooldown", "freeze_time": "freeze_time"}


static func set_mod(w, id: String, mod: Dictionary) -> void:
	if mod.is_empty():
		w.mods.erase(id)
	else:
		w.mods[id] = mod


## Puts every modifier on `w` (its stats freshly rebuilt from data and upgrades).
static func apply(w) -> void:
	w.down_mult = 1.0
	if w.mods.is_empty():
		return
	var ids: Array = w.mods.keys()
	ids.sort()
	for id in ids:
		var m: Dictionary = w.mods[id]
		for k in m:
			if MULT_STATS.has(k):
				var field: String = MULT_STATS[k]
				w.set(field, float(w.get(field)) * float(m[k]))
			elif k == "armor":
				w.armor = minf(float(w.armor) + float(m[k]), maxf(float(w.armor), ARMOR_CAP))
			elif k == "down":
				w.down_mult *= float(m[k])
