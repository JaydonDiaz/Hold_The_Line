extends RefCounted
## Phase 3's foes that need more than a line or two in enemy.gd: the Burrower, the Beast
## Handler (and the beasts it handles), the Runestone Golem and the Siege Crew. Each is a set
## of static functions taking the enemy `e` (their state lives on the enemy, see enemy.gd's
## "Phase 3" vars); enemy.gd calls them from _process, take_damage and _draw.
## (The Shadowstalker and the Oathbreaker are in enemy.gd itself, being small.)

const Sprites = preload("res://scripts/art/sprites.gd")
const MAGICAL := ["magic", "ki", "ice"]   # (the schools a Runestone Golem's runes turn aside)


# --- Burrower -------------------------------------------------------------------------
# States: "" (walking in), "dig" (going down: a moment to catch it), "under" (moving under
# the field: untouchable, its mound of churned earth showing where), "rise" (the ground
# heaving where it'll come up), "dazed" (just up: stands blinking, takes more), "done".

## Its turn while it's digging, under or coming up; false once it's walking or fighting.
static func burrow_update(e, delta: float) -> bool:
	var b: Dictionary = e.burrow
	match e.burrow_state:
		"":
			if e.sieging or e.position.y < float(b["dig_y"]):
				return false
			var to := emerge_spot(e)
			if to == Vector2.INF:
				e.burrow_state = "done"
				return false
			e.burrow_to = to
			e.burrow_state = "dig"
			e.burrow_t = float(b["dig"])
			e.main.effects.sfx("hit", 0.6)
			return true
		"dig":
			e.burrow_t -= delta
			e.fighting = true
			if e.burrow_t <= 0.0:
				e.burrow_state = "under"
				e.under = true
				e.main.effects.spawn_burst(e.position + Vector2(0, e.radius * 0.5), e.radius * 1.4, Color(0.5, 0.38, 0.25))
			return true
		"under", "rise":
			e.stun_timer = 0.0
			e.freeze_timer = 0.0
			e.knock_timer = 0.0
			var caught = _catcher(e)
			if caught != null:
				_surface(e, true)
				return true
			if e.burrow_state == "under":
				var d: float = e.position.distance_to(e.burrow_to)
				var step: float = float(b["speed"]) * delta
				if d <= step:
					e.position = e.burrow_to
					e.burrow_state = "rise"
					e.burrow_t = float(b["surface"])
				else:
					e.position += e.position.direction_to(e.burrow_to) * step
					e.bob += delta * 12.0
				e.dig_trail.append(e.position)
				if e.dig_trail.size() > 24:
					e.dig_trail.remove_at(0)
			else:
				e.burrow_t -= delta
				if e.burrow_t <= 0.0:
					_surface(e, false)
			return true
		"dazed":
			e.burrow_t -= delta
			e.fighting = false
			if e.burrow_t <= 0.0:
				e.burrow_state = "done"
			return true
	return false


## Where it comes up: past your lines, `short` in front of the castle wall (or by its
## objective), in its own column, on open ground and clear of walls. INF if that's no
## further on than it is.
static func emerge_spot(e) -> Vector2:
	var b: Dictionary = e.burrow
	var p := Vector2(clampf(e.position.x, 40.0, float(e.main.FIELD_W) - 40.0), e.main.CASTLE_Y - float(b["short"]))
	if e.goal != null and is_instance_valid(e.goal):
		p = e.goal.position + Vector2(0, -float(e.goal.RADIUS) - 50.0)
	for i in 6:
		var clear := true
		for w in e.main.battlefield.get_barricades():
			if w.is_active() and w.gap_from(p) < e.radius + 6.0:
				clear = false
				break
		if clear and not e.main.paths.blocked(p, e.radius):
			break
		p.y -= 28.0
	p = e.main.paths.open_spot(p)
	if p.y < e.position.y + 80.0:
		return Vector2.INF
	return p


## Dug out: by a troop that comes onto its mound while it's under (sent after it: one just
## standing at its post it passes deep beneath), or by any troop right where the ground's
## heaving as it comes up.
static func _catcher(e):
	var r: float = float(e.burrow["catch"])
	for w in e.main.battlefield.warriors_near(e.position, r + 20.0):
		if w.is_active() and not w.sheltered() and not w.is_emplacement() and w.position.distance_to(e.position) <= r \
				and (w.moving or e.burrow_state == "rise"):
			return w
	return null


static func _surface(e, dug_out: bool) -> void:
	var b: Dictionary = e.burrow
	e.under = false
	e.dig_trail.clear()
	e.burrow_state = "dazed"
	e.burrow_t = float(b["dazed"]) + (float(b["caught"]) if dug_out else 0.0)
	e.revealed_t = 0.0
	e.main.effects.spawn_burst(e.position + Vector2(0, e.radius * 0.4), e.radius * 2.2, Color(0.55, 0.42, 0.28))
	e.main.effects.spawn_text(e.position + Vector2(0, -36), "Dug out!" if dug_out else "Up it comes!", Color(0.95, 0.8, 0.5))
	e.main.effects.sfx("stomp", 1.3)
	if not dug_out:
		# Bursting up throws the troops round it aside a little.
		for w in e.main.battlefield.warriors_near(e.position, 40.0):
			if w.is_active() and w.position.distance_to(e.position) <= e.radius + w.RADIUS + 10.0:
				w.shove(e.position.direction_to(w.position) * 24.0 if w.position != e.position else Vector2.DOWN * 24.0, 0.2)


## How much more it takes just now (dazed, just up).
static func burrow_vuln(e) -> float:
	return float(e.burrow["vuln"]) if e.burrow_state == "dazed" else 0.0


## Under the field: a mound of churned earth (a pixel heap, clods jumping), its trail fading
## behind; coming up, the ground heaves and cracks open.
static func draw_mound(e) -> void:
	var t: float = e.life_t
	var dirt := Color(0.48, 0.35, 0.22)
	var dark := Color(0.3, 0.21, 0.13)
	var lite := Color(0.62, 0.48, 0.32)
	var n: int = e.dig_trail.size()
	for i in n:
		var q: Vector2 = e.dig_trail[i] - e.position
		var a := 0.6 * float(i + 1) / float(n)
		e.draw_texture_rect(Sprites.white(), Rect2(q + Vector2(-6, -2), Vector2(12, 4)), false, Color(dark, a))
		e.draw_texture_rect(Sprites.white(), Rect2(q + Vector2(-4, -4), Vector2(8, 2)), false, Color(dirt, a))
	var heave := 1.0
	if e.burrow_state == "rise":
		heave = 1.0 + 0.6 * (1.0 - e.burrow_t / float(e.burrow["surface"]))
	# The heap: stacked rows of earth, narrowing to the top (a pixel mound).
	var w := 18.0 * heave
	for row in 4:
		var hw := w - row * 4.0
		e.draw_texture_rect(Sprites.white(), Rect2(Vector2(-hw, -row * 4.0 - 4.0), Vector2(hw * 2.0, 4.0)), false, [dark, dirt, dirt, lite][row])
	# Clods kicked up over it.
	var step := int(t * 10.0)
	for i in 4:
		var h := (step * 7 + i * 5) % 8
		var x := (-12 + i * 8) * heave
		e.draw_texture_rect(Sprites.white(), Rect2(Vector2(x, -18.0 - h * 1.5), Vector2(4, 4)), false, dirt if i % 2 == 0 else dark)
	if e.burrow_state == "rise":
		var k: float = 1.0 - e.burrow_t / float(e.burrow["surface"])
		for i in 5:
			var a := i * TAU / 5.0 + 0.4
			e.draw_line(Vector2.from_angle(a) * 10.0, Vector2.from_angle(a) * (14.0 + 16.0 * k), dark, 3.0)
		e.draw_arc(Vector2(0, -4), 24.0 + 8.0 * k, 0.0, TAU, 24, Color(0.95, 0.75, 0.4, 0.45 + 0.4 * k), 2.0)


# --- Beast Handler --------------------------------------------------------------------

const LEASH := 2.5   # a beast in hand stays in hand this many times the handler's radius off

## The handler's beat: keeps the beasts round it in hand (every 0.5 s) and now and then
## marks a troop for them, the most cut off or worn down of those near.
static func handler_update(e, delta: float) -> void:
	var h: Dictionary = e.handler
	e.handle_t -= delta
	e.mark_cd -= delta
	if e.hunt_mark != null and (not is_instance_valid(e.hunt_mark) or not e.hunt_mark.is_active()):
		e.hunt_mark = null
		e.mark_cd = minf(e.mark_cd, 0.5)
	if e.mark_cd <= 0.0 and e.position.y > 0.0:
		e.mark_cd = float(h["every"])
		var m = pick_mark(e)
		if m != null and m != e.hunt_mark:
			e.hunt_mark = m
			e.main.effects.sfx("horn", 1.4)
			e.main.effects.spawn_text(m.position + Vector2(0, -44), "Hunted!", Color(1.0, 0.45, 0.3))
	if e.handle_t > 0.0:
		return
	e.handle_t = 0.5
	var r: float = h["radius"]
	for b in e.main.battlefield.enemies_near(e.position, r * LEASH):
		if b == e or b.dead or not (h["beasts"] as Array).has(b.kind):
			continue
		if e.position.distance_to(b.position) > (r * LEASH if b.handler_by == e else r):
			continue   # (it takes in hand the beasts near it, and keeps them on a long leash)
		if b.handled_t <= 0.0:
			b.wild = {"fights": b.fights, "damage": b.damage}
			b.fights = true
			b.damage = float(h["bite"]) * e.dmg_k
		b.handled_t = 1.0
		b.handler_by = e
		b.hunt_mark = e.hunt_mark


## Of your troops within its reach, the one most worth running down: cut off from the rest
## (few others close by) and worn down (low on health). Not emplacements, not the sheltered.
static func pick_mark(e):
	var h: Dictionary = e.handler
	var best = null
	var best_s := -INF
	for w in e.main.battlefield.warriors_near(e.position, float(h["seek"])):
		if not w.is_active() or w.sheltered() or w.is_emplacement() or w.unmanned_tower() or w.unseen_by(e, float(h["seek"])):
			continue
		var near := 0
		for x in e.main.battlefield.warriors_near(w.position, 90.0):
			if x != w and x.is_active() and x.position.distance_to(w.position) <= 90.0:
				near += 1
		var s: float = 2.0 * (1.0 - w.hp / maxf(w.max_hp, 1.0)) + 2.0 / (1.0 + near) - e.position.distance_to(w.position) / 1000.0
		if s > best_s:
			best_s = s
			best = w
	return best


## A beast's side of it: in hand, it runs down the mark with the others and bites; let go
## of (its handler dead or gone), it's wild again, and scattered for a while: no pack, slower.
static func handled_tick(e, delta: float) -> void:
	if e.scatter_t > 0.0:
		e.scatter_t = maxf(e.scatter_t - delta, 0.0)
	if e.handled_t <= 0.0:
		return
	var lost: bool = e.handler_by == null or not is_instance_valid(e.handler_by) or e.handler_by.dead
	e.handled_t = 0.0 if lost else e.handled_t - delta
	if e.handled_t <= 0.0:
		e.fights = bool(e.wild.get("fights", e.fights))
		e.damage = float(e.wild.get("damage", e.damage))
		e.hunt_mark = null
		e.aggro = null
		if lost:
			e.scatter_t = float(e.main.Data.ENEMIES["beast_handler"]["handler"]["scatter"])
			e.main.effects.spawn_text(e.position + Vector2(0, -30), "?", Color(0.9, 0.9, 0.8))
		e.handler_by = null


static func handled_pace(e) -> float:
	var k := 1.0
	if e.handled_t > 0.0:
		k *= 1.0 + float(e.main.Data.ENEMIES["beast_handler"]["handler"]["pace"])
	if e.scatter_t > 0.0:
		k *= 0.75
	return k


# --- Runestone Golem ------------------------------------------------------------------

## Its Rune Quake: with troops close, it rears up (the ring on the ground filling: get out),
## then slams the ground; afterwards its runes lie open (it stands, glowing) and everything
## bites. Returns true while it's winding or exposed.
static func golem_update(e, delta: float) -> bool:
	var g: Dictionary = e.golem
	var q: Dictionary = g["quake"]
	e.quake_cd = maxf(e.quake_cd - delta, 0.0)
	if e.quake_wind > 0.0:
		e.quake_wind -= delta
		e.fighting = true
		if e.quake_wind <= 0.0:
			e.quake_wind = 0.0
			_quake_lands(e)
		return true
	if e.runes_t > 0.0:
		e.runes_t = maxf(e.runes_t - delta, 0.0)
		return true   # (staggered, runes open)
	if e.quake_cd > 0.0 or e.blackout_t > 0.0 or e.sieging:
		return false
	var r: float = q["radius"]
	for w in e.main.battlefield.warriors_near(e.position, r):
		if w.is_active() and not w.sheltered() and e.position.distance_to(w.position) <= r * 0.8:
			e.quake_wind = float(q["wind"])
			e.quake_cd = float(q["every"])
			e._new_windup()
			e.main.effects.spawn_text(e.position + Vector2(0, -60), "!", Color(0.5, 0.9, 1.0))
			e.main.effects.sfx("spell", 0.5)
			return true
	return false


static func _quake_lands(e) -> void:
	var g: Dictionary = e.golem
	var q: Dictionary = g["quake"]
	var r: float = q["radius"]
	e.lunge = 0.2
	e.last_quake = 0
	for w in e.main.battlefield.warriors_near(e.position, r + 20.0):
		if not w.is_active() or e.position.distance_to(w.position) > r + w.RADIUS:
			continue
		e.main.heavy_key = e.windup_key
		e._hurt_area(w, float(q["damage"]) * e._hit_mult() * e.dmg_k)
		w.shove((e.position.direction_to(w.position) if w.position != e.position else Vector2.DOWN) * float(q["push"]), float(q["stun"]))
		e.main.heavy_key = 0
		e.last_quake += 1
	for b in e.main.battlefield.get_barricades():
		if b.is_active() and b.gap_from(e.position) <= r:
			b.take_damage(float(q["damage"]) * 2.0)
	e.runes_t = float(g["exposed"])
	e.main.effects.spawn_burst(e.position + Vector2(0, e.radius * 0.6), r, Color(0.45, 0.8, 1.0))
	e.main.effects.spawn_burst(e.position + Vector2(0, e.radius * 0.6), r * 0.6, Color(0.6, 0.55, 0.5))
	e.main.effects.spawn_text(e.position + Vector2(0, -64), "Runes exposed!", Color(0.55, 0.9, 1.0))
	e.main.effects.sfx("stomp", 0.7)


## What a hit of `school` does to it: magic, ki and ice mostly turned aside by its runes,
## blasts crack the stone more; with its runes open, everything bites harder, and nothing's
## turned aside.
static func golem_mult(e, school: String, show_hit: bool) -> float:
	var g: Dictionary = e.golem
	if e.runes_t > 0.0:
		return 1.0 + float(g["open"])
	if MAGICAL.has(school):
		if show_hit and e.absorb_note <= 0.0:
			e.absorb_note = 0.8
			e.main.effects.spawn_text(e.position + Vector2(0, -34), "Warded", Color(0.55, 0.85, 1.0))
		return 1.0 - float(g["resist"])
	if school == "explosive":
		return 1.0 + float(g["blunt"])
	return 1.0


static func draw_golem(e, feet: float, size: Vector2) -> void:
	var g: Dictionary = e.golem
	if e.quake_wind > 0.0:
		var r: float = g["quake"]["radius"]
		var k: float = 1.0 - e.quake_wind / float(g["quake"]["wind"])
		var foot := Vector2(0, e.radius * 0.6)
		e.draw_set_transform(foot, 0, Vector2(1.0, 0.55))
		e.draw_circle(Vector2.ZERO, r, Color(0.3, 0.6, 1.0, 0.1 + 0.1 * k))
		e.draw_circle(Vector2.ZERO, r * k, Color(0.4, 0.75, 1.0, 0.2))
		e.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(0.5, 0.85, 1.0, 0.9), 3.0, true)
		e.draw_set_transform(Vector2.ZERO)
	# Its runes: dim blue in the stone; rearing up they kindle; laid open they blaze.
	var glow := 0.35
	if e.quake_wind > 0.0:
		glow = 0.5 + 0.5 * (1.0 - e.quake_wind / float(g["quake"]["wind"]))
	if e.runes_t > 0.0:
		glow = 0.8 + 0.2 * sin(e.life_t * 14.0)
	var col := Color(0.5, 0.9, 1.0, glow)
	var px := size.x / 16.0
	for c in [Vector2(-3, -9), Vector2(2, -7), Vector2(-1, -5), Vector2(3, -11)]:
		e.draw_texture_rect(Sprites.white(), Rect2(Vector2(c.x * px * e.flip, feet + c.y * px), Vector2(px, px)), false, col)
	if e.runes_t > 0.0:
		Sprites.disc(e, Vector2(0, feet - size.y * 0.5), size.x * 0.45, Color(0.5, 0.9, 1.0, 0.15))


# --- Siege Crew -----------------------------------------------------------------------
# States: "" (marching to its firing spot), "build" (putting the engine together: hits set
# it back, a stun or knock more), "ready" (bombarding), "spent" (out of stones: it leaves
# the engine and comes on).

## Returns true while it's building or at its engine with no one on it.
static func siege_update(e, delta: float) -> bool:
	var s: Dictionary = e.siege
	match e.siege_state:
		"":
			if e.sieging or not _at_firing_spot(e):
				return false
			e.siege_state = "build"
			e.build_p = 0.0
			e.engine_at = e.position + Vector2(-22.0 * e.flip, -6.0)
			e.main.effects.spawn_text(e.position + Vector2(0, -40), "Setting up!", Color(1.0, 0.75, 0.4))
			e.main.effects.sfx("hit", 0.7)
			return true
		"build":
			e.fighting = true
			e.build_p += delta
			if e.build_p >= float(s["build"]):
				e.siege_state = "ready"
				e.shots_left = int(s["shots"])
				e.shot_cd = 1.0
				e.main.effects.spawn_text(e.position + Vector2(0, -44), "Siege engine up!", Color(1.0, 0.6, 0.3))
				e.main.effects.sfx("horn", 0.7)
			return true
		"ready":
			_bombard(e, delta)
			if e.shots_left <= 0 and e.shells.is_empty():
				e.siege_state = "spent"
				e.main.effects.spawn_text(e.position + Vector2(0, -40), "Out of stones!", Color(1.0, 0.75, 0.4))
				return false
			# Someone come up to it: the crew fights them off with what's to hand.
			return e._find_blocker() == null
	return false


## In range of the castle, or of the objective it's been sent for.
static func _at_firing_spot(e) -> bool:
	var s: Dictionary = e.siege
	if e.goal != null and is_instance_valid(e.goal):
		return e.position.distance_to(e.goal.position) <= float(s["range"]) * 0.85
	return e.position.y >= e.main.CASTLE_Y - float(s["stand"])


## Set back: a hit, or harder, a stun or knock (`k` seconds of work undone).
static func setback(e, k: float) -> void:
	if e.siege_state != "build" or k <= 0.0:
		return
	e.build_p = maxf(e.build_p - k, 0.0)
	if e.block_note <= 0.0:
		e.block_note = 0.5
		e.main.effects.spawn_text(e.position + Vector2(0, -36), "Setback!", Color(0.8, 0.9, 1.0))


static func _bombard(e, delta: float) -> void:
	var s: Dictionary = e.siege
	e.shot_cd -= delta
	e.arm_t = maxf(e.arm_t - delta, 0.0)
	for sh in e.shells.duplicate():
		sh["t"] -= delta
		if sh["t"] <= 0.0:
			e.shells.erase(sh)
			_shell_lands(e, sh)
	if e.shot_cd > 0.0 or e.shots_left <= 0 or e.blackout_t > 0.0:
		return
	var aim := siege_target(e)
	if aim.is_empty():
		e.shot_cd = 0.5
		return
	e.shot_cd = float(s["every"])
	e.shots_left -= 1
	e.arm_t = 0.35
	var from: Vector2 = e.engine_at + Vector2(0, -14)
	e.shells.append({"at": aim["at"], "what": aim["what"], "t": float(s["flight"]), "from": from})
	e.main.effects.sfx("cannon", 0.6)


## What it lobs at, most wanted first: one of your emplacements or walls in range (the
## nearest), then its objective, then the castle. {at, what} or {} if nothing's in range.
static func siege_target(e) -> Dictionary:
	var s: Dictionary = e.siege
	var r: float = s["range"]
	var best := {}
	var best_d := r
	for w in e.main.battlefield.warriors_near(e.position, r + 20.0):
		if w.is_active() and w.is_emplacement() and w.kind != "barricade" and e.position.distance_to(w.position) <= best_d:
			best_d = e.position.distance_to(w.position)
			best = {"at": w.position, "what": w}
	for b in e.main.battlefield.get_barricades():
		if b.is_active():
			var p: Vector2 = Geometry2D.get_closest_point_to_segment(e.position, b.seg_a(), b.seg_b())
			if e.position.distance_to(p) <= best_d:
				best_d = e.position.distance_to(p)
				best = {"at": p, "what": b}
	if not best.is_empty():
		return best
	if e.goal != null and is_instance_valid(e.goal) and e.position.distance_to(e.goal.position) <= r:
		return {"at": e.goal.position, "what": e.goal}
	if e.goal == null and e.main.CASTLE_Y - e.position.y <= r:
		return {"at": Vector2(e.position.x, e.main.CASTLE_Y + 10.0), "what": "castle"}
	return {}


static func _shell_lands(e, sh: Dictionary) -> void:
	var s: Dictionary = e.siege
	var at: Vector2 = sh["at"]
	var what = sh["what"]
	e.main.dmg_src = e.kind
	if e.main.terrain.visible:
		e.main.terrain.blast(at, 30.0, "explosive", 80.0)   # (stone and powder too)
	if typeof(what) == TYPE_STRING and what == "castle":
		e.main.waves.damage_castle(float(s["castle"]) * e._hit_mult() * e.dmg_k)
	elif typeof(what) == TYPE_OBJECT and is_instance_valid(what):
		if what.has_method("seg_a"):
			what.take_damage(float(s["damage"]) * e._hit_mult() * e.dmg_k)
		elif what.has_method("is_emplacement"):
			if what.is_active():
				e._hurt_area(what, float(s["damage"]) * e._hit_mult() * e.dmg_k)
		elif what.has_method("is_target"):
			what.take_damage(float(s["damage"]) * e._hit_mult() * e.dmg_k)
	e.main.dmg_src = ""
	var sp: float = s["splash"]
	for w in e.main.battlefield.warriors_near(at, sp + 20.0):
		if w != what and w.is_active() and not w.is_emplacement() and w.position.distance_to(at) <= sp:
			e._hurt_area(w, float(s["troop"]) * e._hit_mult() * e.dmg_k)
	e.main.effects.spawn_burst(at, sp, Color(0.6, 0.5, 0.4))
	e.main.effects.spawn_burst(at, sp * 0.5, Color(1.0, 0.7, 0.35))
	e.main.effects.sfx("stomp", 1.1)


## The engine (a pixel-art mangonel, rising as it's put together), the stones in the air,
## and where each will land (a ring closing on the spot: the warning).
static func draw_siege(e) -> void:
	var s: Dictionary = e.siege
	if e.siege_state in ["build", "ready"]:
		var o: Vector2 = e.engine_at - e.position
		var k := 1.0 if e.siege_state == "ready" else clampf(e.build_p / float(s["build"]), 0.0, 1.0)
		var wood := Color(0.5, 0.33, 0.18)
		var dark := Color(0.3, 0.2, 0.1)
		var iron := Color(0.45, 0.45, 0.5)
		# Base and wheels (always there: the cart they hauled it on).
		e.draw_texture_rect(Sprites.white(), Rect2(o + Vector2(-14, 4), Vector2(28, 4)), false, wood)
		e.draw_texture_rect(Sprites.white(), Rect2(o + Vector2(-14, 8), Vector2(28, 2)), false, dark)
		for x in [-10.0, 10.0]:
			Sprites.disc(e, o + Vector2(x, 10), 4.0, dark)
			Sprites.disc(e, o + Vector2(x, 10), 2.0, iron)
		# The frame, going up as they build.
		var h := 18.0 * k
		e.draw_texture_rect(Sprites.white(), Rect2(o + Vector2(-8, 4 - h), Vector2(3, h)), false, wood)
		e.draw_texture_rect(Sprites.white(), Rect2(o + Vector2(5, 4 - h), Vector2(3, h)), false, wood)
		if k >= 0.6:
			e.draw_texture_rect(Sprites.white(), Rect2(o + Vector2(-8, 4 - h), Vector2(16, 3)), false, dark)
		if k >= 1.0:
			# The arm: cocked back, flung forward as it looses.
			var swing: float = e.arm_t / 0.35 if e.siege_state == "ready" else 0.0
			var ang := lerpf(-2.4, -0.9, swing) if e.flip > 0.0 else lerpf(-0.7, -2.2, swing)
			var pivot := o + Vector2(0, 2 - h)
			var tip := pivot + Vector2.from_angle(ang) * 24.0
			e.draw_line(pivot, tip, wood, 3.0)
			e.draw_texture_rect(Sprites.white(), Rect2(tip - Vector2(3, 3), Vector2(6, 5)), false, dark)
			if e.shot_cd > 0.6 or e.siege_state != "ready":
				pass
			else:
				Sprites.disc(e, tip, 3.0, Color(0.55, 0.52, 0.48))   # (loaded)
		else:
			# Building: a bar over it filling.
			e.draw_texture_rect(Sprites.white(), Rect2(o + Vector2(-14, -30), Vector2(28, 4)), false, Color(0, 0, 0, 0.6))
			e.draw_texture_rect(Sprites.white(), Rect2(o + Vector2(-13, -29), Vector2(26 * k, 2)), false, Color(1.0, 0.7, 0.3))
	for sh in e.shells:
		var flight: float = s["flight"]
		var k2: float = 1.0 - float(sh["t"]) / flight
		var at: Vector2 = sh["at"] - e.position
		var from: Vector2 = sh["from"] - e.position
		var p := from.lerp(at, k2) + Vector2(0, -sin(k2 * PI) * 90.0)
		Sprites.disc(e, p, 4.0, Color(0.5, 0.47, 0.42))
		Sprites.disc(e, p + Vector2(-1, -1), 2.0, Color(0.7, 0.67, 0.6))
		var sp: float = s["splash"]
		e.draw_set_transform(at, 0, Vector2(1.0, 0.6))
		e.draw_arc(Vector2.ZERO, sp, 0.0, TAU, 24, Color(1.0, 0.45, 0.2, 0.35), 1.0)
		e.draw_arc(Vector2.ZERO, sp * (1.0 - k2) + 4.0, 0.0, TAU, 20, Color(1.0, 0.5, 0.2, 0.9), 2.0)
		e.draw_set_transform(Vector2.ZERO)
