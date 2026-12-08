extends Node2D
## Phase 4 in battle: what the allied peoples bring (alliance_data.gd).
##   Reinforcements: each joined faction's call for help (REINFORCEMENTS), in campaign
##   battles only, from the bar under the castle's abilities, while a wave is on. Limited
##   uses a battle and a cooldown; the troops they bring are temporary (called_left on the
##   Warrior): they leave when their time's up, the wave ends or they're downed, and never
##   count as losses.
##   Champions: one named leader a campaign battle (CHAMPIONS), sent out from the same row,
##   with their own ability; downed, they're carried back to the castle and can be sent out
##   again later: never lost. The campaign keeps what they've done (Campaign.champions).
## Classic, Freeplay, the Tutorial and Battle Modes have none of it (available() is empty).

const AD = preload("res://scripts/data/alliance_data.gd")
const CD = preload("res://scripts/data/campaign_data.gd")
const Data = preload("res://scripts/data/data.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")

const SPOT_STEP := 34.0   # how far apart the troops a call brings are posted
const TOP_ANYWHERE := 40.0   # how far up the field "anywhere" troops can be posted (behind enemy lines)

var main
var used := {}        # key -> calls used this battle
var cooldown := {}    # key -> seconds before it can be called again
var aiming := ""      # a "target" call waiting for a click on the field
var called := []      # the troops reinforcements brought, still on the field
var shield_left := 0.0   # Emergency Fortification: seconds of the castle's shield left
var blizzard_left := 0.0 # Winter's Wrath: seconds left
var blizzard_tick := 0.0
var nexuses := []     # Arcane Convergence: {"at", "left", "tick"}
var flakes := []      # the blizzard's snow (drawn)
var t := 0.0
# Champions
var champion_id := ""    # the champion leading this battle ("" until one is sent out)
var champ = null         # their Warrior on the field (null while carried back)
var champ_cd := 0.0      # seconds until their ability is ready
var back_in := 0.0       # seconds until a champion carried off can go out again
var downs := 0           # times the champion was carried off this battle
var rally_left := 0.0    # a champion's ability buff: seconds left, and on whom
var rallied := []
const CHAMPION_BACK := 45.0   # how long a champion carried off needs before going out again


static func info(key: String) -> Dictionary:
	return AD.REINFORCEMENTS[key]


## The reinforcements this battle can call on: those of every faction in the Line, in a
## campaign battle (a mission can say "no_reinforcements": true).
func available() -> Array:
	if main == null or not main.campaign or main.mission.get("no_reinforcements", false):
		return []
	return AD.REINFORCEMENTS.keys().filter(func(k): return Campaign.allied(info(k)["faction"]))


func uses_left(key: String) -> int:
	return maxi(int(info(key)["uses"]) - int(used.get(key, 0)), 0)


func ready_in(key: String) -> float:
	return cooldown.get(key, 0.0)


## Why `key` can't be called right now ("" if it can).
func problem(key: String) -> String:
	if not available().has(key):
		return "Not in the Line yet"
	if uses_left(key) <= 0:
		return "Used up this battle"
	if ready_in(key) > 0.0:
		return "Ready in %ds" % ceili(ready_in(key))
	if main.game_over or not main.started or not main.wave_active:
		return "Only during a wave"
	return ""


## Pressing a reinforcement: instant ones answer at once; targeted ones start aiming
## (pressing again stops aiming).
func trigger(key: String) -> void:
	if key.begins_with("champion:"):
		trigger_champion(key.trim_prefix("champion:"))
		return
	var why := problem(key)
	if why != "":
		main.hud.show_message("%s: %s" % [info(key)["name"], why.to_lower()])
		return
	if info(key)["cast"] == "target":
		aiming = "" if aiming == key else key
		if aiming != "":
			main.placing_type = ""
			main.wall_start = null
			main.powers.aiming = ""
		return
	call_in(key, Vector2.INF)


## A click on the field while aiming. Returns whether it was used.
func aim_click(p: Vector2) -> bool:
	if aiming == "":
		return false
	var key := aiming
	if key.begins_with("champion:"):
		var id := key.trim_prefix("champion:")
		aiming = ""
		if champion_problem(id) == "":
			var spot := spots_near(p, 1)
			if spot.is_empty():
				main.hud.show_message("No room there")
				aiming = key
			else:
				deploy(id, spot[0])
		return true
	if problem(key) != "":
		aiming = ""
		return true
	if call_in(key, p):
		aiming = ""
	return true


## Answers call `key` (at p for a targeted one). Returns whether it went off: a call that
## finds no room for its troops is not spent.
func call_in(key: String, p: Vector2) -> bool:
	var d := info(key)
	var placed := []
	if d.has("troops"):
		var at: Vector2 = p if p != Vector2.INF else _gate_spot()
		var n := 0
		for row in d["troops"]:
			n += int(row[1])
		var emplacement: bool = (d["troops"] as Array).any(func(r): return Data.WARRIORS[r[0]].get("emplacement", false))
		var spots := spots_near(at, n, d.get("anywhere", false), emplacement)
		if spots.is_empty():
			main.hud.show_message("No room for them there")
			return false
		var i := 0
		for row in d["troops"]:
			for c in int(row[1]):
				if i >= spots.size():
					break
				placed.append(_bring(row[0], row[2], spots[i], d, p == Vector2.INF))
				i += 1
	used[key] = int(used.get(key, 0)) + 1
	cooldown[key] = float(d["cooldown"])
	main.events.emit("reinforcement", {"key": key, "faction": d["faction"]})
	match key:
		"fortify":
			_fortify(d)
		"mercy":
			_mercy(d)
		"winter":
			blizzard_left = d["duration"]
			blizzard_tick = 0.0
			main.effects.sfx("frost", 0.6)
		"convergence":
			nexuses.append({"at": p, "left": float(d["duration"]), "tick": 0.0})
			main.effects.sfx("zap", 0.7)
			main.effects.spawn_flash(p, 40.0)
	if not placed.is_empty():
		main.effects.sfx("horn", 1.2)
	main.hud.show_message("%s answers: %s!" % [CD.FACTIONS[d["faction"]]["name"], d["name"]])
	return true


## Up to n free spots round p for reinforcements, nearest first: on the field, on open
## ground troops can stand on, clear of other troops' posts and of walls. `anywhere`: past
## the deploy line too (behind enemy lines). Never in the castle or off the field.
func spots_near(p: Vector2, n: int, anywhere := false, emplacement := false) -> Array:
	var out := []
	var r := Warrior.RADIUS
	var top: float = TOP_ANYWHERE if anywhere else float(main.DEPLOY_TOP)
	for ring in 5:
		var rad := ring * SPOT_STEP
		var steps := 1 if ring == 0 else int(TAU * rad / SPOT_STEP)
		for i in steps:
			var q := (p + Vector2.from_angle(i * TAU / steps + PI / 2.0) * rad).clamp(
					Vector2(r, top), Vector2(main.FIELD_W - r, main.CASTLE_Y - r))
			if not spot_ok(q, top, emplacement):
				continue
			if out.any(func(o): return o.distance_to(q) < main.MIN_POST_GAP + 1.0):
				continue
			out.append(q)
			if out.size() >= n:
				return out
	return out


func spot_ok(q: Vector2, top: float, emplacement := false) -> bool:
	if q.x < 0.0 or q.x > main.FIELD_W or q.y < top or q.y > main.CASTLE_Y:
		return false
	if main.hiring.ground_problem(q) != "":
		return false
	if emplacement and main.hazards.on_thin_ice(q):
		return false
	for w in main.battlefield.get_warriors():
		if w.post.distance_to(q) < main.MIN_POST_GAP:
			return false
	for b in main.battlefield.get_barricades():
		if b.gap_from(q) < Warrior.RADIUS:
			return false
	return true


## In front of the gate (where the Sanctuary's sisters come out).
func _gate_spot() -> Vector2:
	var p := Vector2(main.FIELD_W / 2.0, main.CASTLE_Y - 70.0)
	return main.paths.open_spot(p) if main.paths.has_terrain() else p


## One reinforcement troop: free, trained as the call says, leaving after `lasts`.
func _bring(kind: String, tiers: Array, spot: Vector2, d: Dictionary, from_gate: bool):
	var w := Warrior.new()
	w.setup(kind, Data.WARRIORS[kind], main, spot)
	w.spent = 0
	w.tiers = tiers.duplicate()
	w._apply_upgrades()
	w.hp = w.max_hp
	w.called_left = float(d.get("lasts", 30.0))
	w.priority = Data.WARRIORS[kind].get("priority", "closest")
	if w.is_mobile_healer():
		w.priority = "revive"
	w.position = Vector2(main.FIELD_W / 2.0, main.CASTLE_Y - Warrior.RADIUS) if from_gate and not w.is_emplacement() else spot
	main.warrior_layer.add_child(w)
	called.append(w)
	main.effects.spawn_burst(spot, 26.0, CD.FACTIONS[d["faction"]]["color"])
	return w


## A reinforcement troop leaves the field (its time's up, the wave's over, or it was downed
## and is carried off).
func dismiss(w, why := "") -> void:
	called.erase(w)
	if not is_instance_valid(w) or w.is_queued_for_deletion():
		return
	main.effects.spawn_burst(w.position, 22.0, Color(0.95, 0.9, 0.7))
	if why != "":
		main.effects.spawn_text(w.position + Vector2(0, -40), why, Color(0.95, 0.9, 0.7))
	if w.garrison != null and is_instance_valid(w.garrison):
		w.leave_tower()
	if main.selected == w:
		main.selected = null
	w.queue_free()
	main.battlefield.warriors_changed()


# --- The calls' own effects -------------------------------------------------------

## Emergency Fortification: the castle and every wall patched up, and a shield on the castle.
func _fortify(d: Dictionary) -> void:
	main.effects.sfx("upgrade")
	if main.rules.has_castle():
		main.castle_hp = minf(main.castle_hp + main.castle_max * float(d["repair"]), main.castle_max)
	for b in main.battlefield.get_barricades():
		b.hp = minf(b.max_hp, b.hp + b.max_hp * float(d["walls"]))
	shield_left = d["duration"]


## How much less damage the castle takes now (waves.damage_castle).
func castle_shield() -> float:
	return float(info("fortify")["shield"]) if shield_left > 0.0 else 0.0


## Mercy's Intervention: every downed troop up, every troop healed.
func _mercy(d: Dictionary) -> void:
	main.effects.sfx("revive")
	var raised := 0
	for w in main.battlefield.get_warriors():
		if w.is_queued_for_deletion() or w.is_emplacement() or w.wall_guard:
			continue
		if w.is_active():
			w.receive_heal(w.max_hp * float(d["heal"]), [])
		elif w.down_timer > 0.0:
			w.revived(float(d["revive"]))
			raised += 1
	if raised > 0:
		main.effects.spawn_text(_gate_spot() + Vector2(0, -60), "%d back on their feet!" % raised, Color(1, 1, 0.7))


func _blizzard_pulse(d: Dictionary, step: float) -> void:
	for e in main.battlefield.get_enemies():
		e.apply_slow(float(d["slow"]), step + 0.6)
		e.take_damage(float(d["dps"]) * step * main.powers.power(), false, "ice")


func _nexus_pulse(n: Dictionary, d: Dictionary) -> void:
	var at: Vector2 = n["at"]
	var r: float = d["radius"]
	for e in main.battlefield.get_enemies():
		if e.position.distance_to(at) > r + e.radius:
			continue
		e.take_damage(float(d["damage"]) * main.powers.power(), true, "magic")
		e.apply_slow(float(d["slow"]), float(d["pulse"]) + 0.3)
		main.effects.spawn_bolt(PackedVector2Array([at + Vector2(0, -20), e.position]), Color(0.75, 0.55, 1.0))


func _process(delta: float) -> void:
	if main == null:
		return
	t += delta
	main.credit = ""   # (the allies' own doing: it trains no one)
	main.credit_by = null
	if main.game_over:
		aiming = ""
	elif aiming != "" and not aiming.begins_with("champion:") and problem(aiming) != "":
		aiming = ""
	for key in cooldown:
		cooldown[key] = maxf(cooldown[key] - delta, 0.0)
	shield_left = maxf(shield_left - delta, 0.0)
	for w in called.duplicate():
		if not is_instance_valid(w) or w.is_queued_for_deletion():
			called.erase(w)
			continue
		w.called_left = maxf(w.called_left - delta, 0.01)   # (above 0 until it's gone: it's still a reinforcement)
		if not w.is_active() and w.down_timer > 0.0:
			dismiss(w, "Carried off")
		elif w.called_left <= 0.01:
			dismiss(w, "Off they go")
		elif not main.wave_active or main.game_over:
			dismiss(w)
	if blizzard_left > 0.0:
		blizzard_left = maxf(blizzard_left - delta, 0.0)
		blizzard_tick -= delta
		if blizzard_tick <= 0.0:
			blizzard_tick = 0.5
			_blizzard_pulse(info("winter"), 0.5)
	for n in nexuses.duplicate():
		n["left"] -= delta
		n["tick"] -= delta
		if n["tick"] <= 0.0:
			n["tick"] = float(info("convergence")["pulse"])
			_nexus_pulse(n, info("convergence"))
		if n["left"] <= 0.0:
			nexuses.erase(n)
	if not main.wave_active:
		blizzard_left = 0.0
		nexuses.clear()
	_champion_tick(delta)
	if blizzard_left > 0.0 or not nexuses.is_empty() or shield_left > 0.0 or not flakes.is_empty():
		queue_redraw()
	elif t - floorf(t) < delta:
		queue_redraw()


# --- Champions ---------------------------------------------------------------

static func champ_info(id: String) -> Dictionary:
	return AD.CHAMPIONS[id]


func champion_name(id: String) -> String:
	return CD.SPEAKERS[champ_info(id)["speaker"]]["name"]


func champion_color(id: String) -> Color:
	return CD.SPEAKERS[champ_info(id)["speaker"]]["color"]


## The champions who could lead this battle: in a campaign battle, those whose people are in
## the Line (Captain Hale from the start); a mission can say "no_champions": true. Once one
## has gone out, only they.
func champions_open() -> Array:
	if main == null or not main.campaign or main.mission.get("no_champions", false):
		return []
	if champion_id != "":
		return [champion_id]
	return AD.CHAMPIONS.keys().filter(func(id): return champ_info(id)["needs"] == "" or Campaign.allied(champ_info(id)["needs"]))


func champion_on_field() -> bool:
	return champ != null and is_instance_valid(champ) and not champ.is_queued_for_deletion()


## Why champion `id`'s button does nothing now ("" if it does something: sends them out,
## or, once they're out, uses their ability).
func champion_problem(id: String) -> String:
	if not champions_open().has(id):
		return "Another champion leads this battle" if champion_id != "" else "Not in the Line yet"
	if main.game_over or not main.started:
		return "Not now"
	if champion_on_field():
		if champ_cd > 0.0:
			return "Ready in %ds" % ceili(champ_cd)
		if not main.wave_active:
			return "Only during a wave"
		if not champ.is_active():
			return "Down"
		return ""
	if back_in > 0.0:
		return "Back in %ds" % ceili(back_in)
	return ""


## A champion's button: sends them out (a click on the field says where), or uses their
## ability once they're out.
func trigger_champion(id: String) -> void:
	var why := champion_problem(id)
	if why != "":
		main.hud.show_message("%s: %s" % [champion_name(id), why.to_lower()])
		return
	if champion_on_field():
		use_ability()
		return
	var key := "champion:" + id
	aiming = "" if aiming == key else key
	if aiming != "":
		main.placing_type = ""
		main.wall_start = null
		main.powers.aiming = ""


## Champion `id` takes the field at `spot`, walking out from the gate.
func deploy(id: String, spot: Vector2):
	var c := champ_info(id)
	var kind: String = c["kind"]
	var d: Dictionary = Data.WARRIORS[kind].duplicate(true)
	d["name"] = champion_name(id)
	d["hp"] = float(d["hp"]) * float(c["hp"])
	d["damage"] = float(d.get("damage", 0.0)) * float(c["damage"])
	d["desc"] = c["desc"]
	var w := Warrior.new()
	w.setup(kind, d, main, spot)
	w.champion = id
	w.spent = 0
	w.tiers = (c["tiers"] as Array).duplicate()
	w._apply_upgrades()
	w.hp = w.max_hp
	w.priority = "revive" if w.is_mobile_healer() else d.get("priority", "closest")
	w.position = Vector2(main.FIELD_W / 2.0, main.CASTLE_Y - Warrior.RADIUS) if main.rules.has_castle() else spot
	main.warrior_layer.add_child(w)
	champ = w
	if champion_id == "":
		champion_id = id
		main.events.emit("champion", {"id": id})
	main.effects.spawn_burst(spot, 30.0, champion_color(id))
	main.effects.sfx("horn", 0.9)
	_say(id, "back" if downs > 0 else "deploy")
	return w


func _say(id: String, line: String) -> void:
	main.hud.show_message("%s: \"%s\"" % [champion_name(id), champ_info(id)["lines"][line]])


## For the inspect panel.
func champion_text(id: String) -> String:
	var c := champ_info(id)
	var ready := "ready" if champ_cd <= 0.0 else "ready in %ds" % ceili(champ_cd)
	return "Champion. %s (%s). %s  Downed, they're carried back to the castle, never lost." % [c["ability"], ready, c["desc"]]


## What champion buffs give `w` for stat `key` (warrior.gd adds it to its other buffs): the
## aura round them, and their ability's rally on those it caught.
func champion_buff(w, key: String) -> float:
	if not champion_on_field() or not champ.is_active() or w == champ:
		return 0.0
	var c := champ_info(champ.champion)
	var out := 0.0
	var kinds: Array = c["for"]
	if (kinds.is_empty() or kinds.has(w.kind)) and w.position.distance_to(champ.position) <= float(c["aura_r"]):
		out += float(c["aura"].get(key, 0.0))
	if rally_left > 0.0 and rallied.has(w):
		out += float(c.get("buff", {}).get(key, 0.0))
	return out


## The champion's own ability, by who they are.
func use_ability() -> void:
	if not champion_on_field() or champion_problem(champ.champion) != "":
		return
	var id: String = champ.champion
	var c := champ_info(id)
	champ_cd = float(c["cooldown"])
	var at: Vector2 = champ.position
	var r: float = c.get("radius", 200.0)
	main.events.emit("champion_ability", {"id": id})
	_say(id, "ability")
	main.effects.spawn_burst(at, r * 0.5, champion_color(id))
	match id:
		"hale":
			main.effects.sfx("horn")
			rallied = main.battlefield.get_warriors().filter(func(w): return (c["for"] as Array).has(w.kind) and w.position.distance_to(at) <= r)
			rally_left = c["duration"]
			for w in rallied:
				if not w.is_active() and w.down_timer > 0.0:
					w.revived(float(c["revive"]))
		"dagna":
			main.effects.sfx("upgrade")
			rallied = []
			for w in main.battlefield.get_warriors():
				if not w.is_emplacement() or w.broken or w.build_left > 0.0 or w.position.distance_to(at) > r:
					continue
				w.hp = minf(w.max_hp, w.hp + w.max_hp * float(c["repair"]))
				rallied.append(w)
			for b in main.battlefield.get_barricades():
				if b.position.distance_to(at) <= r + b.length() / 2.0:
					b.hp = minf(b.max_hp, b.hp + b.max_hp * float(c["repair"]))
			rally_left = c["duration"]
		"ilse":
			main.effects.sfx("revive")
			for w in main.battlefield.get_warriors():
				if w.is_emplacement() or w.wall_guard or w.is_queued_for_deletion():
					continue
				if w.is_active():
					w.receive_heal(w.max_hp * float(c["heal"]), [])
				elif w.down_timer > 0.0 and w.position.distance_to(at) <= r:
					w.revived(float(c["revive"]))
		"kaito":
			main.effects.sfx("boom", 1.4)
			for e in main.battlefield.get_enemies():
				if e.position.distance_to(at) <= r + e.radius:
					e.take_damage(float(c["damage_hit"]) * main.powers.power(), true)
					e.apply_stun(float(c["stun"]))
		"thorne":
			main.effects.sfx("bow")
			var foes: Array = main.battlefield.get_enemies().filter(func(e): return e.position.distance_to(at) <= r)
			foes.sort_custom(func(a, b): return a.position.distance_to(at) < b.position.distance_to(at))
			for e in foes.slice(0, int(c["arrows"])):
				main.effects.spawn_bolt(PackedVector2Array([at + Vector2(0, -20), e.position]), champion_color(id))
				e.take_damage(float(c["damage_hit"]) * main.powers.power(), true)
		"ysra":
			main.effects.sfx("frost", 0.6)
			for e in main.battlefield.get_enemies():
				if e.position.distance_to(at) <= r + e.radius:
					e.apply_freeze(float(c["freeze"]))
					e.take_damage(float(c["damage_hit"]) * main.powers.power(), true, "ice")


func _champion_tick(delta: float) -> void:
	champ_cd = maxf(champ_cd - delta, 0.0)
	back_in = maxf(back_in - delta, 0.0)
	rally_left = maxf(rally_left - delta, 0.0)
	if rally_left <= 0.0:
		rallied.clear()
	if champ != null and (not is_instance_valid(champ) or champ.is_queued_for_deletion()):
		champ = null
	if champion_on_field() and not champ.is_active() and champ.down_timer > 0.0:
		# Downed: carried back to the castle, to go out again later. Never lost.
		var id: String = champ.champion
		downs += 1
		back_in = CHAMPION_BACK
		_say(id, "down")
		main.effects.spawn_burst(champ.position, 24.0, champion_color(id))
		if main.selected == champ:
			main.selected = null
		champ.queue_free()
		champ = null
		main.battlefield.warriors_changed()


## The battle's over: the campaign remembers the champion's part (modes.gd).
func on_battle_over(won: bool) -> void:
	if not main.campaign or main.mission.is_empty():
		return
	if champion_id != "":
		Campaign.note_champion(champion_id, won, downs)
	var deeds := {"calls": int(main.events.counts.get("reinforcement", 0)), "commanders": int(main.events.counts.get("boss_down", 0))}
	if "saved" in main.rules and main.rules.get("saved") is int:
		deeds["civilians"] = int(main.rules.get("saved"))   # (an evacuation's villagers brought out)
	if won:
		deeds["battles_won"] = 1
		deeds["allies_saved"] = main.missions._mission_flags().size()   # (the allies a mission asks to keep alive)
		if main.rules.has_castle() or main.mission.get("type", "castle") == "protect":
			deeds["settlements"] = 1
	Campaign.remember(str(main.mission.get("name", Campaign.mission_id)), main.service.fallen, deeds)


func _draw() -> void:
	# Winter's Wrath: a pale wash and driving snow over the whole field.
	if blizzard_left > 0.0:
		var fade := clampf(blizzard_left, 0.0, 1.0)
		draw_rect(Rect2(0, 0, main.FIELD_W, main.CASTLE_Y), Color(0.85, 0.93, 1.0, 0.12 * fade))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 90:
			var x := fmod(rng.randf() * main.FIELD_W + t * (60.0 + rng.randf() * 40.0), main.FIELD_W)
			var y := fmod(rng.randf() * main.CASTLE_Y + t * (140.0 + rng.randf() * 80.0), float(main.CASTLE_Y))
			draw_rect(Rect2(x, y, 2, 2), Color(1, 1, 1, 0.8 * fade))
	# Arcane Convergence: the nexus, a ring of violet light with a bright heart.
	for n in nexuses:
		var at: Vector2 = n["at"]
		var r: float = info("convergence")["radius"]
		var pulse := 0.5 + 0.5 * sin(t * 6.0)
		draw_set_transform(at, 0, Vector2(1, 0.6))
		draw_circle(Vector2.ZERO, r, Color(0.6, 0.4, 1.0, 0.08))
		draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(0.8, 0.6, 1.0, 0.5), 2.0, true)
		draw_arc(Vector2.ZERO, r * (0.3 + 0.1 * pulse), t * 2.0, t * 2.0 + PI * 1.5, 24, Color(0.95, 0.85, 1.0, 0.8), 3.0, true)
		draw_set_transform(Vector2.ZERO)
		draw_circle(at + Vector2(0, -20), 8.0 + 3.0 * pulse, Color(0.9, 0.8, 1.0, 0.9))
	# Emergency Fortification: a faint golden line along the castle wall while it holds.
	if shield_left > 0.0:
		var a := 0.35 + 0.15 * sin(t * 4.0)
		draw_line(Vector2(0, main.CASTLE_Y + 2), Vector2(main.FIELD_W, main.CASTLE_Y + 2), Color(1.0, 0.85, 0.4, a), 4.0)
