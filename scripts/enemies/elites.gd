extends RefCounted
## Elite modifiers on a foe (data and what each does: scripts/data/elites_data.gd). Static
## functions taking the enemy `e`; enemy.gd keeps the state (`elites` and the vars after it)
## and calls in from setup, _process, _hit_mult, _attack_cd, _pace, _hurt and take_damage.

const ED = preload("res://scripts/data/elites_data.gd")
const Sprites = preload("res://scripts/art/sprites.gd")


## Whether `id` can go on a foe of kind `kind` (its data `d`): no bosses or anything above
## MAX_TIER, nothing the elite rules out, and a "blows" elite only on a foe that fights hand
## to hand for damage.
static func compatible(kind: String, d: Dictionary, id: String) -> bool:
	if not ED.ELITES.has(id):
		return false
	if d.get("boss", false) or int(d.get("tier", 1)) > ED.MAX_TIER or d.has("look"):
		return false
	var el: Dictionary = ED.ELITES[id]
	if (el.get("not", []) as Array).has(kind):
		return false
	if el.get("needs", "") == "blows" and not (d.get("fights", false) and float(d.get("damage", 0.0)) > 0.0):
		return false
	return true


## The elites (of `ids`) that can go on `kind`, in the order given, at most `most`.
static func allowed(kind: String, ids: Array, most := ED.STANDARD_MAX) -> Array:
	var d: Dictionary = preload("res://scripts/data/data.gd").ENEMIES.get(kind, {})
	var out := []
	for id in ids:
		if out.size() >= most:
			break
		if not out.has(id) and compatible(kind, d, str(id)):
			out.append(str(id))
	return out


## Makes `e` (just set up) an elite with `ids` (already checked).
static func make(e, ids: Array) -> void:
	if ids.is_empty():
		return
	e.elites = ids.duplicate()
	e.set_meta("elite", true)
	e.max_hp *= ED.ELITE_HP
	e.hp = e.max_hp
	e.bounty = roundi(e.bounty * ED.ELITE_BOUNTY)
	for id in ids:
		var el: Dictionary = ED.ELITES[id]
		match id:
			"runebound":
				e.rune_max = e.max_hp * float(el["shield"])
				e.rune_hp = e.rune_max
			"unyielding":
				e.cc_mult *= float(el["cc"])
				e.knock_mult *= float(el["knock"])
			"frenzied":
				e.speed *= float(el["speed"])
				e.attack_cd *= float(el["rate"])


static func has(e, id: String) -> bool:
	return (e.elites as Array).has(id)


## "Berserk Orc", "Runebound Frenzied Goblin".
static func title(e) -> String:
	var names: Array = (e.elites as Array).map(func(id): return ED.ELITES[id]["name"])
	return " ".join(names + [foe_name(e.kind)])


static func foe_name(kind: String) -> String:
	var d: Dictionary = preload("res://scripts/data/data.gd").ENEMIES.get(kind, {})
	if d.has("name"):
		return d["name"]
	var hints: Dictionary = load("res://scripts/game/waves.gd").FOE_HINTS   # (loaded, not preloaded: waves.gd loads the foes)
	return hints[kind][0] if hints.has(kind) else kind.capitalize()


## Its hover card: [title, colour, sub, body].
static func card(e) -> Array:
	var col: Color = ED.ELITES[e.elites[0]]["color"]
	var lines := []
	for id in e.elites:
		lines.append("%s: %s" % [ED.ELITES[id]["name"], ED.ELITES[id]["desc"]])
	var sub := "Elite  -  HP %d/%d" % [ceili(e.hp), ceili(e.max_hp)]
	if e.rune_max > 0.0:
		sub += "   Runes %d/%d" % [ceili(e.rune_hp), ceili(e.rune_max)]
	return [title(e), col, sub, "\n".join(lines)]


# --- every frame ----------------------------------------------------------------------

static func tick(e, delta: float) -> void:
	if e.rune_max > 0.0:
		e.rune_wait = maxf(e.rune_wait - delta, 0.0)
		if e.rune_wait <= 0.0 and e.rune_hp < e.rune_max:
			var was: bool = e.rune_hp <= 0.0
			e.rune_hp = minf(e.rune_max, e.rune_hp + e.rune_max * float(ED.ELITES["runebound"]["regen"]) * delta)
			if was:
				e.main.effects.spawn_text(e.position + Vector2(0, -40), "Runes return", Color(0.55, 0.8, 1.0))
	if has(e, "commander"):
		e.command_t -= delta
		if e.command_t <= 0.0:
			e.command_t = 0.5
			_command(e)
	if e.commanded_t > 0.0:
		e.commanded_t -= delta
		if e.command_by == null or not is_instance_valid(e.command_by) or e.command_by.dead:
			e.commanded_t = 0.0
		if e.commanded_t <= 0.0:
			e.command_by = null
			e.command_mark = null


## A commander's call (every half second): the foes round it are under its command, and
## go for its mark: what it's fighting, else the troop nearest it.
static func _command(e) -> void:
	var el: Dictionary = ED.ELITES["commander"]
	var mark = null
	if e.last_foe != null and is_instance_valid(e.last_foe) and e.last_foe_t > 0.0 and e.last_foe.is_active():
		mark = e.last_foe
	elif e.aggro != null and is_instance_valid(e.aggro) and e.aggro.is_active():
		mark = e.aggro
	else:
		var best_d: float = el["seek"]
		for w in e.main.battlefield.warriors_near(e.position, best_d):
			if w.is_active() and not w.is_emplacement() and not w.sheltered() and e.position.distance_to(w.position) < best_d:
				best_d = e.position.distance_to(w.position)
				mark = w
	e.command_mark = mark
	var r: float = el["radius"]
	for o in e.main.battlefield.enemies_near(e.position, r):
		if o == e or o.dead or o.boss or e.position.distance_to(o.position) > r:
			continue
		o.commanded_t = 1.0
		o.command_by = e
		o.command_mark = mark


## What being under command, berserk or frenzied does to its blows, its rate and its pace.
static func hit_mult(e) -> float:
	var k := 1.0
	if e.commanded_t > 0.0:
		k *= 1.0 + float(ED.ELITES["commander"]["damage"])
	if has(e, "berserk"):
		k *= 1.0 + float(ED.ELITES["berserk"]["rage"]["damage"]) * rage(e)
	return k


static func rate_mult(e) -> float:
	if has(e, "berserk"):
		return 1.0 / (1.0 + float(ED.ELITES["berserk"]["rage"]["rate"]) * rage(e))
	return 1.0


static func pace_mult(e) -> float:
	var k := 1.0
	if e.commanded_t > 0.0:
		k *= 1.0 + float(ED.ELITES["commander"]["pace"])
	if has(e, "berserk"):
		k *= 1.0 + float(ED.ELITES["berserk"]["rage"]["speed"]) * rage(e)
	return k


## A berserker's rage: 0 unhurt, 1 at death's door.
static func rage(e) -> float:
	return clampf(1.0 - e.hp / maxf(e.max_hp, 1.0), 0.0, 1.0)


## A frenzied foe's quarry: the nearest troop it sees within its seek (or null).
static func frenzy_target(e):
	var best = null
	var best_d: float = ED.ELITES["frenzied"]["seek"]
	for w in e.main.battlefield.warriors_near(e.position, best_d):
		if not w.is_active() or w.is_emplacement() or w.sheltered() or w.unseen_by(e, best_d):
			continue
		var d: float = e.position.distance_to(w.position)
		if d < best_d and not e._wall_across(e.position, w.position):
			best_d = d
			best = w
	return best


# --- blows ----------------------------------------------------------------------------

## A blow it landed for `dealt`: a vampire drinks (not while burning).
static func on_dealt(e, dealt: float) -> void:
	if dealt <= 0.0 or not has(e, "vampiric") or e.burn_timer > 0.0:
		return
	var heal := minf(dealt * float(ED.ELITES["vampiric"]["drain"]), e.max_hp - e.hp)
	if heal <= 0.0:
		return
	e.hp += heal
	e.drank_t = 0.5
	e.drank += heal


## A blow on it: frenzy makes it worse; runes take it first. Returns what gets through.
static func on_taken(e, amount: float, show_hit: bool) -> float:
	if has(e, "frenzied"):
		amount *= 1.0 + float(ED.ELITES["frenzied"]["vuln"])
	if e.rune_max > 0.0 and amount > 0.0:
		e.rune_wait = float(ED.ELITES["runebound"]["wait"])
		if e.rune_hp > 0.0:
			var soak := minf(e.rune_hp, amount)
			e.rune_hp -= soak
			amount -= soak
			if e.rune_hp <= 0.0:
				e.main.effects.spawn_burst(e.position + Vector2(0, -e.radius), e.radius * 2.0, Color(0.55, 0.8, 1.0))
				e.main.effects.spawn_text(e.position + Vector2(0, -40), "Runes broken!", Color(0.55, 0.8, 1.0))
			elif show_hit and e.absorb_note <= 0.0:
				e.absorb_note = 0.6
				e.main.effects.spawn_text(e.position + Vector2(0, -34), "Shielded", Color(0.55, 0.8, 1.0))
	return amount


## Control it shrugs off (an Unyielding foe): a note now and then.
static func shrug(e) -> void:
	if has(e, "unyielding") and e.block_note <= 0.0:
		e.block_note = 0.8
		e.main.effects.spawn_text(e.position + Vector2(0, -36), "Unyielding", Color(0.8, 0.82, 0.88))


## Its death: a cursed foe leaves its curse on the ground.
static func on_death(e) -> void:
	if not has(e, "cursed"):
		return
	var el: Dictionary = ED.ELITES["cursed"]
	var z := CurseZone.new()
	z.main = e.main
	z.position = e.position
	z.radius = el["radius"]
	z.left = el["time"]
	z.total = el["time"]
	z.dps = float(el["dps"]) * e.dmg_k
	e.main.corpse_layer.add_child.call_deferred(z)
	e.main.effects.spawn_text(e.position + Vector2(0, -30), "Cursed ground!", Color(0.6, 0.9, 0.35))


## A cursed foe's last gift: a ring of sickly ground hurting the troops in it.
class CurseZone extends Node2D:
	var main
	var radius := 55.0
	var left := 5.0
	var total := 5.0
	var dps := 8.0
	var tick_t := 0.0
	var life := 0.0
	var dealt := 0.0   # (for the tests) all it's done

	func _process(delta: float) -> void:
		left -= delta
		life += delta
		if left <= 0.0:
			queue_free()
			return
		tick_t -= delta
		if tick_t <= 0.0:
			tick_t = 0.5
			for w in main.battlefield.warriors_near(position, radius + 20.0):
				if w.is_active() and not w.sheltered() and w.position.distance_to(position) <= radius:
					var before: float = w.hp
					main.hit_area = true
					w.take_damage(dps * 0.5)
					main.hit_area = false
					dealt += before - w.hp
		queue_redraw()

	func _draw() -> void:
		var fade := clampf(left / 0.6, 0.0, 1.0) * clampf(life / 0.3, 0.0, 1.0)
		var col := Color(0.5, 0.85, 0.3)
		draw_set_transform(Vector2.ZERO, 0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, radius, Color(0.25, 0.4, 0.1, 0.22 * fade))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(col, 0.7 * fade), 2.0)
		draw_set_transform(Vector2.ZERO)
		# Wisps rising off it (pixels, stepping).
		var step := int(life * 8.0)
		for i in 6:
			var a := i * TAU / 6.0 + 0.3
			var p := Vector2.from_angle(a) * radius * (0.3 + 0.12 * float((step + i * 3) % 5)) * Vector2(1.0, 0.6)
			var h := float((step + i * 2) % 6) * 3.0
			draw_texture_rect(Sprites.white(), Rect2(p + Vector2(-2, -4 - h), Vector2(4, 4)), false, Color(col, 0.75 * fade))


# --- looks ----------------------------------------------------------------------------

## Its marks: a ring of its elite's colour round its feet, its glyph(s) over its head, and
## each elite's own sign (runes' bubble, a berserker's red steam, a vampire's drink, a
## commander's reach, a frenzy's speed lines).
static func draw(e, feet: float, size: Vector2) -> void:
	var t: float = e.life_t
	if e.elites.is_empty():
		_draw_commanded(e, feet, size)
		return
	var first: Color = ED.ELITES[e.elites[0]]["color"]
	e.draw_set_transform(Vector2(0, feet - 1.0), 0, Vector2(1.0, 0.45))
	e.draw_arc(Vector2.ZERO, e.radius * 1.25, 0.0, TAU, 28, Color(first, 0.85), 2.0)
	e.draw_set_transform(Vector2.ZERO)
	var px := 2.0
	var gx: float = -(e.elites.size() * 6.0 * px - px) / 2.0
	for id in e.elites:
		var el: Dictionary = ED.ELITES[id]
		var rows: Array = el["glyph"]
		var o := Vector2(gx, feet - size.y - 14.0)
		e.draw_texture_rect(Sprites.white(), Rect2(o - Vector2(px, px), Vector2(7 * px, 7 * px)), false, Color(0, 0, 0, 0.55))
		for r in rows.size():
			for c in (rows[r] as String).length():
				if rows[r][c] == "#":
					e.draw_texture_rect(Sprites.white(), Rect2(o + Vector2(c, r) * px, Vector2(px, px)), false, el["color"])
		gx += 6.0 * px
	var mid := Vector2(0, feet - size.y * 0.5)
	if e.rune_max > 0.0 and e.rune_hp > 0.0:
		var k: float = e.rune_hp / e.rune_max
		e.draw_arc(mid, size.x * 0.5, 0.0, TAU, 6, Color(0.55, 0.8, 1.0, 0.35 + 0.45 * k), 2.0)
		for i in 6:
			var p := mid + Vector2.from_angle(i * TAU / 6.0 + t * 0.8) * size.x * 0.5
			e.draw_texture_rect(Sprites.white(), Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), false, Color(0.8, 0.95, 1.0, k))
	if has(e, "berserk") and rage(e) > 0.25:
		var step := int(t * 10.0)
		for i in 4:   # (puffs rising either side of its glyph, over its head)
			var h := float((step + i * 3) % 7) * 3.0
			var p := Vector2([-22.0, -16.0, 12.0, 18.0][i], feet - size.y - 2.0 - h)
			e.draw_texture_rect(Sprites.white(), Rect2(p, Vector2(4, 4)), false, Color(1.0, 0.3, 0.2, minf(1.0, rage(e) * 1.3) * (1.0 - h / 21.0)))
	if has(e, "vampiric") and e.drank_t > 0.0:
		for i in 4:
			var a := i * TAU / 4.0 + t * 6.0
			var p: Vector2 = mid + Vector2.from_angle(a) * size.x * 0.4 * e.drank_t * 2.0
			e.draw_texture_rect(Sprites.white(), Rect2(p, Vector2(3, 3)), false, Color(0.85, 0.1, 0.2, 0.9))
	if has(e, "commander"):
		var r: float = ED.ELITES["commander"]["radius"]
		e.draw_set_transform(Vector2(0, feet), 0, Vector2(1.0, 0.45))
		e.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1.0, 0.8, 0.3, 0.18), 1.5)
		e.draw_set_transform(Vector2.ZERO)
	if has(e, "frenzied") and e.walking:
		for i in 3:
			var y := feet - size.y * (0.25 + 0.25 * i)
			var x: float = -e.flip * size.x * 0.45
			e.draw_texture_rect(Sprites.white(), Rect2(Vector2(x - e.flip * 6.0 - 3.0, y), Vector2(6, 2)), false, Color(1.0, 0.6, 0.2, 0.7))
	if e.commanded_t > 0.0 and not has(e, "commander"):
		_draw_commanded(e, feet, size)


static func _draw_commanded(e, feet: float, size: Vector2) -> void:
	if e.commanded_t > 0.0:
		# Under command: a small gold chevron over it.
		var o2 := Vector2(-3, feet - size.y - 8.0)
		for p2 in [Vector2(0, 0), Vector2(2, 2), Vector2(4, 0)]:
			e.draw_texture_rect(Sprites.white(), Rect2(o2 + p2, Vector2(2, 2)), false, Color(1.0, 0.8, 0.3, 0.8))
