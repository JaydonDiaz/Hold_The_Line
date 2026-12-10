extends RefCounted
## The relics carried into this battle (scripts/data/relics_data.gd), and what they do in it.
## Empty in every battle but an Expedition's, where every multiplier below is 1.0 and nothing
## is connected: Classic, Freeplay, the Tutorial, the campaign and Battle Modes are untouched.
## Troops get their relics as modifiers ("relic:<id>", see modifiers.gd) as they come onto
## the field; the rest are read where the game works the number out (mult(key)).
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const RD = preload("res://scripts/data/relics_data.gd")
const Modifiers = preload("res://scripts/game/modifiers.gd")

var main
var owned: Array = []     # relic ids, in the order they were found
var oath_used := false    # the Banner of the First Oath, spent for this wave
var warded := {}          # troop -> seconds left of the Bell of Mercy's ward


func _init(m) -> void:
	main = m


func has(id: String) -> bool:
	return owned.has(id)


## The product of every carried relic's `key` effect (1.0 with none).
func mult(key: String) -> float:
	var out := 1.0
	for id in owned:
		var fx: Dictionary = RD.RELICS[id]["effect"]
		if fx.has(key) and fx[key] is float:
			out *= float(fx[key])
	if key == "ability_cd":
		out = maxf(out, 0.5)   # (never below half a cooldown)
	if key == "bounty" or key == "sell":
		out = minf(out, 1.5)   # (gold relics stay a share of what's earned)
	return out


## Takes up `ids` for this battle: the castle's health, and the events the relics answer.
func start(ids: Array) -> void:
	owned = ids.filter(func(id): return RD.RELICS.has(id))
	if owned.is_empty():
		return
	var c := mult("castle")
	if c != 1.0:
		main.castle_base *= c
		main.castle_max *= c
		main.castle_hp = main.castle_max
	main.warrior_layer.child_entered_tree.connect(_on_unit)
	main.wall_layer.child_entered_tree.connect(_on_unit)
	for w in main.warrior_layer.get_children() + main.wall_layer.get_children():
		_on_unit(w)
	main.events.on("troop_down", _on_down)
	main.events.on("wave_started", func(_d): oath_used = false)


## A unit on the field: its relics' modifiers, its health kept in proportion.
func _on_unit(w) -> void:
	if not (w is Warrior):
		return
	var changed := false
	for id in owned:
		var fx: Dictionary = RD.RELICS[id]["effect"]
		var mod := {}
		if fx.has("mods"):
			var kinds: Array = fx["mods"]["kinds"]
			if kinds.has("all") and not w.is_emplacement() or kinds.has(w.kind):
				mod = (fx["mods"]["mod"] as Dictionary).duplicate()
		if fx.has("wall_hp") and w.kind == "barricade":
			mod["hp"] = fx["wall_hp"]
		if fx.has("freeze") and (w.kind == "frost" or w.kind == "mage"):
			mod["freeze_time"] = fx["freeze"]
			mod["slow_time"] = fx["freeze"]
		if not mod.is_empty() and w.mods.get("relic:" + id, {}) != mod:
			Modifiers.set_mod(w, "relic:" + id, mod)
			changed = true
	if changed:
		var share: float = w.hp / maxf(w.max_hp, 1.0)
		w._apply_upgrades()
		w.hp = w.max_hp * share


## The Banner of the First Oath: the first troop downed each wave gets straight back up.
func _on_down(d: Dictionary) -> void:
	var w = d.get("unit")
	if oath_used or not has("first_oath") or w == null or not is_instance_valid(w) or w.from_allies():
		return
	oath_used = true
	(func():
		if is_instance_valid(w) and not w.is_active() and w.hp <= 0.0 and not main.game_over:
			w.revived(0.5)
			_shown(w, "first_oath")
			main.hud.show_message("The Banner of the First Oath: %s rises again!" % w.label)).call_deferred()


## The Bell of Mercy: a troop healed is warded a moment.
func on_heal(w) -> void:
	if not has("bell_of_mercy") or w.is_emplacement():
		return
	var fx: Array = RD.RELICS["bell_of_mercy"]["effect"]["ward"]
	if not warded.has(w):
		_shown(w, "bell_of_mercy")
		Modifiers.set_mod(w, "relic:bell_ward", {"armor": float(fx[0])})
		var share: float = w.hp / maxf(w.max_hp, 1.0)
		w._apply_upgrades()
		w.hp = w.max_hp * share
	warded[w] = float(fx[1])


func process(delta: float) -> void:
	if warded.is_empty():
		return
	for w in warded.keys():
		warded[w] -= delta
		if warded[w] <= 0.0 or not is_instance_valid(w):
			warded.erase(w)
			if is_instance_valid(w):
				Modifiers.set_mod(w, "relic:bell_ward", {})
				var share: float = w.hp / maxf(w.max_hp, 1.0)
				w._apply_upgrades()
				w.hp = w.max_hp * share


## A foe as it comes on (the Broken Crown's price).
func on_enemy(e) -> void:
	var m := mult("foe_hp")
	if m != 1.0:
		e.max_hp *= m
		e.hp = e.max_hp


const Warrior = preload("res://scripts/troops/warrior.gd")
const SHOWN := {   # a relic going off on the field: its colour, and the word over the troop
	"first_oath": [Color(1.0, 0.85, 0.35), "First Oath!", 36.0],
	"bell_of_mercy": [Color(0.7, 0.9, 1.0), "Bell of Mercy", 0.0],
}


## A relic's moment on the field: a flash of its colour round the troop and its name (the
## Bell's only now and then: it rings on every heal), told on the event bus too.
func _shown(w, id: String) -> void:
	var s: Array = SHOWN[id]
	if float(s[2]) > 0.0:
		main.effects.spawn_burst(w.position, float(s[2]), s[0])
		main.effects.spawn_sparkle(w.position, s[0])
	else:
		main.effects.spawn_note(w.position + Vector2(0, -20), s[0])
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_told.get(id, -99.0)) > 6.0:
		_told[id] = now
		main.effects.spawn_text(w.position + Vector2(0, -54), str(s[1]), s[0])
	main.events.emit("relic", {"id": id, "unit": w})
var _told := {}   # relic -> when its name last floated up
