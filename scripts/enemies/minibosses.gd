extends RefCounted
## The regional minibosses (expansion spec section 13): the Hollowfang, the Iron Butcher,
## the Mourning Hand, the Pale Colossus and the Forsaken Magister. Their numbers are in
## enemies_data.gd ("mini"); this is what they do. Static functions taking the enemy `e`,
## whose state is in enemy.gd's "Miniboss" vars. They're bosses too: the boss's health bar,
## stomp, cleave, enrage and summons come from enemy.gd as ever; this adds their own moves.
##
## Every move is shown before it lands: a howl rears back, a pounce marks its line, a hammer,
## a blight and a frost field ring the ground, a blink shows its rune circle at both ends.

const Sprites = preload("res://scripts/art/sprites.gd")
const Detection = preload("res://scripts/game/detection.gd")
const FAINT := 0.35


## Starts its timers (each move's "first" wait) as it takes the field.
static func setup(e) -> void:
	var m: Dictionary = e.mini
	for k in m:
		if m[k] is Dictionary and (m[k] as Dictionary).has("every"):
			e.mb_cd[k] = float(m[k].get("first", m[k]["every"]))
	if m["type"] == "iron_butcher":
		e.mb_armor = float(m["armor"]["hp"])


## Its turn: true while a move holds it (winding up, pouncing, drained, blinking), so
## enemy.gd does nothing else with it this frame.
static func update(e, delta: float) -> bool:
	for k in e.mb_cd:
		e.mb_cd[k] = maxf(float(e.mb_cd[k]) - delta, 0.0)
	e.mb_exposed = maxf(e.mb_exposed - delta, 0.0)
	match e.mini["type"]:
		"hollowfang":
			return _hollowfang(e, delta)
		"iron_butcher":
			return _butcher(e, delta)
		"mourning_hand":
			return _mourning(e, delta)
		"pale_colossus":
			return _colossus(e, delta)
		"forsaken_magister":
			return _magister(e, delta)
	return false


## The mark it's set on (for the aggro choice in enemy.gd), or null.
static func mark(e):
	if e.mb_mark != null and is_instance_valid(e.mb_mark) and e.mb_mark.is_active():
		return e.mb_mark
	return null


## What a blow on it comes to: the Butcher's armour, a drained Magister.
static func damage_mult(e, amount: float, school: String) -> float:
	match e.mini["type"]:
		"iron_butcher":
			var a: Dictionary = e.mini["armor"]
			if e.mb_armor <= 0.0 or e.mb_exposed > 0.0:
				return amount
			var wear: float = amount * (float(a["blast"]) if school == "explosive" else float(a["wear"])) * (float(a["acid"]) if e.corrode_timer > 0.0 else 1.0)
			e.mb_armor -= wear
			if e.mb_armor <= 0.0:
				e.mb_armor = 0.0
				e.mb_cd["reforge"] = float(a["reforge"])
				e.main.effects.spawn_text(e.position + Vector2(0, -80), "Armour broken!", Color(1.0, 0.85, 0.4))
				e.main.effects.spawn_burst(e.position + Vector2(0, -e.radius), e.radius * 2.0, Color(0.75, 0.72, 0.7))
				e.main.effects.sfx("crumble", 0.8)
			return amount * (1.0 - float(a["cut"]))
		"forsaken_magister":
			if e.mb_state == "spent":
				return amount * (1.0 + float(e.mini["spent"]["vuln"]))
	return amount


static func _ring_start(e, state: String, at: Vector2, wind: float, cd_key: String) -> void:
	e.mb_state = state
	e.mb_at = at
	e.mb_t = wind
	e.mb_total = wind
	e.mb_cd[cd_key] = float(e.mini[cd_key]["every"])
	e._new_windup()
	e.fighting = true
	var d: Vector2 = at - e.position
	if absf(d.x) > 2.0:
		e.flip = signf(d.x)


## The most cut-off and worn-down troop within `seek` (fewest others within 90, least health).
static func straggler(e, seek: float):
	var best = null
	var best_s := -INF
	for w in e.main.battlefield.warriors_near(e.position, seek):
		if not w.is_active() or w.sheltered() or w.is_emplacement() or w.unmanned_tower() or e.position.distance_to(w.position) > seek:
			continue
		var near := 0
		for x in e.main.battlefield.warriors_near(w.position, 90.0):
			if x != w and x.is_active() and x.position.distance_to(w.position) <= 90.0:
				near += 1
		var s: float = 2.0 * (1.0 - w.hp / maxf(w.max_hp, 1.0)) + 3.0 / (1.0 + near) - e.position.distance_to(w.position) / 800.0
		if s > best_s:
			best_s = s
			best = w
	return best


## Where `n` troops (not emplacements) stand thickest within `range`: spots on troops, each
## the one with the most others within `r` (and not too close to one already picked).
static func clusters(e, rng: float, r: float, n: int) -> Array:
	var scored := []
	for w in e.main.battlefield.warriors_near(e.position, rng):
		if not w.is_active() or w.sheltered() or w.is_emplacement() or e.position.distance_to(w.position) > rng:
			continue
		var k := 0
		for x in e.main.battlefield.warriors_near(w.position, r + 10.0):
			if x.is_active() and x.position.distance_to(w.position) <= r:
				k += 1
		scored.append([k, w.position])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var out := []
	for s in scored:
		if out.size() >= n:
			break
		if out.all(func(p): return p.distance_to(s[1]) > r * 1.5):
			out.append(s[1])
	return out


# --- The Hollowfang ------------------------------------------------------------------

static func _hollowfang(e, delta: float) -> bool:
	var m: Dictionary = e.mini
	if e.mb_cd.get("hunt", 0.0) <= 0.0 or mark(e) == null:
		e.mb_cd["hunt"] = float(m["hunt"]["every"])
		var w = straggler(e, float(m["hunt"]["seek"]))
		if w != null and w != e.mb_mark:
			e.mb_mark = w
			e.main.effects.spawn_text(w.position + Vector2(0, -44), "Hunted!", Color(1.0, 0.45, 0.3))
	match e.mb_state:
		"howl":
			e.mb_t -= delta
			e.fighting = true
			if e.mb_t <= 0.0:
				e.mb_state = ""
				_howl(e)
			return true
		"stalk":
			e.mb_t -= delta
			if e.revealed_t > 0.0:
				_unhide(e)   # (found: a troop close, a Beacon's light, a blow)
				e.mb_state = ""
				return false
			var mk = mark(e)
			if mk != null and e.position.distance_to(mk.position) <= float(m["pounce"]["range"]):
				_unhide(e)
				_ring_start(e, "pounce_wind", mk.position, float(m["pounce"]["wind"]), "vanish")
				e.mb_dir = e.position.direction_to(mk.position)
				e.mb_cd["vanish"] = float(m["vanish"]["every"])
				e.main.effects.sfx("horn", 1.6)
				return true
			if e.mb_t <= 0.0:
				_unhide(e)
				e.mb_state = ""
			return false
		"pounce_wind":
			e.mb_t -= delta
			e.fighting = true
			if e.mb_t <= 0.0:
				e.mb_state = "pounce"
				e.mb_t = (e.position.distance_to(e.mb_at) + 30.0) / float(m["pounce"]["speed"])
				e.mb_hit = {}
			return true
		"pounce":
			var p: Dictionary = m["pounce"]
			var step: Vector2 = e.mb_dir * float(p["speed"]) * delta
			e.position += step
			e.position.y = minf(e.position.y, e.main.CASTLE_Y - e.radius * 0.5)
			for w in e.main.battlefield.warriors_near(e.position, float(p["width"]) + 20.0):
				if w.is_active() and not e.mb_hit.has(w) and e.position.distance_to(w.position) <= float(p["width"]) + w.RADIUS:
					e.mb_hit[w] = true
					e.main.heavy_key = e.windup_key
					e._hurt(w, float(p["damage"]) * e._hit_mult() * e.dmg_k)
					w.shove(e.mb_dir * float(p["push"]), float(p["stun"]))
					e.main.heavy_key = 0
			e.mb_t -= delta
			if e.mb_t <= 0.0:
				e.mb_state = ""
				e.lunge = 0.2
				e.main.effects.spawn_burst(e.position, 30.0, Color(0.5, 0.45, 0.55))
			return true
	if e.blackout_t > 0.0 or e.position.y < 20.0:
		return false
	if e.mb_cd.get("howl", 1.0) <= 0.0:
		_ring_start(e, "howl", e.position, float(m["howl"]["wind"]), "howl")
		e.main.effects.spawn_text(e.position + Vector2(0, -90), "!", Color(1.0, 0.4, 0.3))
		return true
	if e.mb_cd.get("vanish", 1.0) <= 0.0 and mark(e) != null:
		e.mb_state = "stalk"
		e.mb_t = float(m["vanish"]["time"])
		e.mb_cd["vanish"] = float(m["vanish"]["every"])
		e.concealed = true
		e.conceal_level = 1
		e.revealed_t = 0.0
		e.modulate.a = FAINT
		e.main.effects.spawn_text(e.position + Vector2(0, -80), "It slips into the brush...", Color(0.75, 0.7, 0.8))
		e.main.effects.spawn_burst(e.position, 40.0, Color(0.3, 0.4, 0.25))
	return false


static func _howl(e) -> void:
	var n: int = int(e.mini["howl"]["count"])
	for i in n:
		var left := i % 2 == 0
		var spot := Vector2(24.0 if left else float(e.main.FIELD_W) - 24.0, clampf(e.position.y + randf_range(-60.0, 40.0), 40.0, e.main.CASTLE_Y - 200.0))
		e.main.waves.spawn_minion("wolf", e.level, spot)
	e.main.effects.spawn_text(e.position + Vector2(0, -90), "AWOOOOO!", Color(0.85, 0.85, 1.0))
	e.main.effects.sfx("horn", 0.5)
	e.lunge = 0.2


static func _unhide(e) -> void:
	if not e.concealed:
		return
	e.concealed = false
	e.modulate.a = 1.0
	e.main.effects.spawn_burst(e.position, 36.0, Color(0.85, 0.8, 0.9))


static func hollowfang_pace(e) -> float:
	return float(e.mini["vanish"]["speed"]) if e.mb_state == "stalk" else 1.0


# --- The Iron Butcher ----------------------------------------------------------------

static func _butcher(e, delta: float) -> bool:
	var m: Dictionary = e.mini
	var a: Dictionary = m["armor"]
	if e.mb_armor <= 0.0 and e.mb_cd.get("reforge", 0.0) <= 0.0 and e.mb_cd.has("reforge"):
		e.mb_cd.erase("reforge")
		e.mb_armor = float(a["hp"]) * float(a["back"])
		e.main.effects.spawn_text(e.position + Vector2(0, -80), "Armour hammered back!", Color(0.8, 0.8, 0.85))
		e.main.effects.sfx("hit", 0.5)
	# Walls and emplacements first: the nearest in reach is what he goes for.
	if e.mb_cd.get("fort", 0.0) <= 0.0:
		e.mb_cd["fort"] = 0.5
		e.mb_mark = _fort(e, float(m["forts"]))
	if e.mb_cd.get("engines", 1.0) <= 0.0 and e.position.y > 20.0:
		e.mb_cd["engines"] = float(m["engines"]["every"])
		var kinds: Array = m["engines"]["kinds"]
		for i in kinds.size():
			var spot: Vector2 = e.position + Vector2(-50.0 + 50.0 * i, -40.0)
			e.main.waves.spawn_minion(kinds[i], e.level, spot)
		e.main.effects.spawn_text(e.position + Vector2(0, -90), "Bring up the engines!", Color(1.0, 0.6, 0.3))
		e.main.effects.sfx("horn", 0.6)
	match e.mb_state:
		"hammer":
			e.mb_t -= delta
			e.fighting = true
			if e.mb_t <= 0.0:
				_hammer_lands(e)
				e.mb_state = "recover"
				e.mb_t = 0.8
			return true
		"recover":
			e.mb_t -= delta
			if e.mb_t <= 0.0:
				e.mb_state = ""
			return true
	if e.mb_cd.get("hammer", 1.0) > 0.0 or e.blackout_t > 0.0:
		return false
	var h: Dictionary = m["hammer"]
	var reach: float = float(h["reach"]) + float(h["radius"])
	var at := Vector2.INF
	var f = mark(e)
	if f != null and _gap(e, f) <= reach:
		at = f.position
	else:
		for w in e.main.battlefield.warriors_near(e.position, reach):
			if w.is_active() and not w.sheltered() and e.position.distance_to(w.position) <= reach:
				at = w.position
				break
	if at == Vector2.INF:
		return false
	var d: Vector2 = at - e.position
	_ring_start(e, "hammer", e.position + d.limit_length(float(h["reach"])), float(h["wind"]), "hammer")
	e.main.effects.spawn_text(e.position + Vector2(0, -90), "!", Color(1.0, 0.5, 0.3))
	e.main.effects.sfx("hit", 0.4)
	return true


static func _gap(e, w) -> float:
	if w.kind == "barricade" and w.has_method("gap_from"):
		return w.gap_from(e.position)
	return e.position.distance_to(w.position)


## The nearest wall or emplacement within `r` (or null).
static func _fort(e, r: float):
	var best = null
	var best_d := r
	for w in e.main.battlefield.get_barricades():
		if w.is_active() and w.gap_from(e.position) < best_d:
			best_d = w.gap_from(e.position)
			best = w
	for w in e.main.battlefield.warriors_near(e.position, r):
		if w.is_active() and w.is_emplacement() and w.kind != "barricade" and e.position.distance_to(w.position) < best_d:
			best_d = e.position.distance_to(w.position)
			best = w
	return best


static func _hammer_lands(e) -> void:
	var h: Dictionary = e.mini["hammer"]
	var r: float = h["radius"]
	e.lunge = 0.25
	e.last_hits = 0
	for w in e.main.battlefield.warriors_near(e.mb_at, r + 30.0):
		if not w.is_active() or w.kind == "barricade":
			continue
		if e.mb_at.distance_to(w.position) > r + w.RADIUS:
			continue
		e.main.heavy_key = e.windup_key
		if w.is_emplacement():
			e._hurt_area(w, float(h["walls"]) * e.dmg_k)
		else:
			e._hurt_area(w, float(h["damage"]) * e._hit_mult() * e.dmg_k)
			# Thrown apart: out from where it landed (a formation broken up).
			var away: Vector2 = e.mb_at.direction_to(w.position) if w.position != e.mb_at else Vector2.DOWN
			w.shove(away * float(h["push"]), float(h["stun"]))
		e.main.heavy_key = 0
		e.last_hits += 1
	for b in e.main.battlefield.get_barricades():
		if b.is_active() and b.gap_from(e.mb_at) <= r:
			b.take_damage(float(h["walls"]) * e.dmg_k)
			e.last_hits += 1
	e.mb_exposed = float(h["exposed"])
	if e.main.terrain.visible:
		e.main.terrain.blast(e.mb_at, r, "explosive", float(h["walls"]))   # (boulders, towers, powder)
	e.main.effects.spawn_burst(e.mb_at, r, Color(0.7, 0.6, 0.45))
	e.main.effects.spawn_burst(e.mb_at, r * 0.5, Color(1.0, 0.75, 0.4))
	e.main.effects.spawn_text(e.mb_at + Vector2(0, -40), "HAMMERFALL!", Color(1.0, 0.7, 0.35))
	e.main.effects.sfx("stomp", 0.6)
	e.main.effects.sfx("boom", 0.8)


# --- The Mourning Hand ---------------------------------------------------------------

static func _mourning(e, delta: float) -> bool:
	var m: Dictionary = e.mini
	# Death Knell: your downed troops near it slip away (or, where they'd get back up, stay
	# down longer).
	var kr: float = m["knell"]["radius"]
	e.mb_knelled = []
	for w in e.main.battlefield.warriors_near(e.position, kr):
		if w.down_timer > 0.0 and not w.broken and e.position.distance_to(w.position) <= kr:
			e.mb_knelled.append(w)
			if e.main.permadeath:
				w.down_timer -= float(m["knell"]["drain"]) * delta
			else:
				w.down_timer += float(m["knell"]["drain"]) * delta * 0.5
	if e.mb_state == "blight":
		e.mb_t -= delta
		e.fighting = true
		if e.mb_t <= 0.0:
			e.mb_state = ""
			var b: Dictionary = m["blight"]
			var z := BlightZone.new()
			z.main = e.main
			z.position = e.mb_at
			z.radius = b["radius"]
			z.left = b["time"]
			z.dps = float(b["dps"]) * e.dmg_k
			e.main.corpse_layer.add_child(z)
			e.main.effects.spawn_text(e.mb_at + Vector2(0, -36), "Blighted!", Color(0.6, 0.85, 0.4))
			e.main.effects.sfx("spell", 0.5)
		return true
	if e.mb_cd.get("blight", 1.0) > 0.0 or e.blackout_t > 0.0 or e.position.y < 20.0:
		return false
	var at := _blight_spot(e)
	if at == Vector2.INF:
		return false
	_ring_start(e, "blight", at, float(m["blight"]["wind"]), "blight")
	e.main.effects.sfx("spell", 0.4)
	return true


## On a Healer or Medic Bay in range if there is one (the nearest), else on the thickest
## knot of troops.
static func _blight_spot(e) -> Vector2:
	var b: Dictionary = e.mini["blight"]
	var rng: float = b["range"]
	var best := Vector2.INF
	var best_d := rng
	for w in e.main.battlefield.warriors_near(e.position, rng):
		if w.is_active() and (w.kind == "healer" or w.kind == "medbay") and e.position.distance_to(w.position) < best_d:
			best_d = e.position.distance_to(w.position)
			best = w.position
	if best != Vector2.INF:
		return best
	var c := clusters(e, rng, float(b["radius"]), 1)
	return c[0] if not c.is_empty() else Vector2.INF


class BlightZone extends Node2D:
	var main
	var radius := 70.0
	var left := 7.0
	var dps := 5.0
	var tick_t := 0.0
	var life := 0.0
	var dealt := 0.0

	func _process(delta: float) -> void:
		left -= delta
		life += delta
		if left <= 0.0:
			queue_free()
			return
		tick_t -= delta
		if tick_t <= 0.0:
			tick_t = 0.25
			for w in main.battlefield.warriors_near(position, radius + 20.0):
				if w.is_active() and w.position.distance_to(position) <= radius:
					w.blight_t = 0.4
					var before: float = w.hp
					main.hit_area = true
					w.take_damage(dps * 0.25)
					main.hit_area = false
					dealt += before - w.hp
		queue_redraw()

	func _draw() -> void:
		var fade := clampf(left / 0.6, 0.0, 1.0) * clampf(life / 0.3, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, radius, Color(0.15, 0.2, 0.08, 0.35 * fade))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(0.45, 0.6, 0.25, 0.8 * fade), 2.0)
		draw_set_transform(Vector2.ZERO)
		var step := int(life * 6.0)
		for i in 8:
			var a := i * TAU / 8.0 + 0.2
			var p := Vector2.from_angle(a) * radius * (0.2 + 0.1 * float((step + i * 3) % 7)) * Vector2(1.0, 0.6)
			draw_texture_rect(Sprites.white(), Rect2(p + Vector2(-2, -2), Vector2(4, 4)), false, Color(0.3, 0.4, 0.15, 0.8 * fade))
			if (step + i) % 3 == 0:
				draw_texture_rect(Sprites.white(), Rect2(p + Vector2(-1, -8), Vector2(2, 2)), false, Color(0.6, 0.85, 0.4, 0.7 * fade))


# --- The Pale Colossus ---------------------------------------------------------------

static func _colossus(e, delta: float) -> bool:
	var m: Dictionary = e.mini
	if e.mb_cd.get("winter", 1.0) <= 0.0 and e.position.y > 20.0:
		e.mb_cd["winter"] = float(m["winter"]["every"])
		_winter(e)
	if e.mb_state == "frost":
		e.mb_t -= delta
		e.fighting = true
		if e.mb_t <= 0.0:
			e.mb_state = ""
			_frost_lands(e)
		return true
	if e.mb_cd.get("frost", 1.0) > 0.0 or e.blackout_t > 0.0 or e.position.y < 20.0:
		return false
	var f: Dictionary = m["frost"]
	var spots := clusters(e, float(f["range"]), float(f["radius"]), int(f["count"]))
	if spots.is_empty():
		return false
	_ring_start(e, "frost", spots[0], float(f["wind"]), "frost")
	e.mb_spots = spots
	e.main.effects.spawn_text(e.position + Vector2(0, -100), "!", Color(0.6, 0.85, 1.0))
	e.main.effects.sfx("spell", 0.35)
	return true


static func _frost_lands(e) -> void:
	var f: Dictionary = e.mini["frost"]
	var r: float = f["radius"]
	e.last_hits = 0
	for at in e.mb_spots:
		for w in e.main.battlefield.warriors_near(at, r + 20.0):
			if w.is_active() and not w.is_emplacement() and at.distance_to(w.position) <= r + w.RADIUS:
				e._hurt_area(w, float(f["damage"]) * e.dmg_k)
				w.shove(Vector2.ZERO, float(f["stun"]))
				e.last_hits += 1
		var z := FrostPatch.new()
		z.main = e.main
		z.position = at
		z.radius = r
		z.left = f["time"]
		z.slow = f["slow"]
		e.main.corpse_layer.add_child(z)
		e.main.effects.spawn_burst(at, r, Color(0.75, 0.92, 1.0))
	e.main.effects.spawn_text(e.position + Vector2(0, -100), "FROST FIELD!", Color(0.7, 0.9, 1.0))
	e.main.effects.sfx("zap", 0.5)


## Winter's Breath: the blizzard blows in (warned of: the gust comes `warn` s on).
static func _winter(e) -> void:
	var hz = e.main.hazards
	if hz.blizzard.is_empty():
		hz.blizzard = {"first": 3.0, "every": 30.0, "length": 9.0, "warn": float(e.mini["winter"]["warn"])}
		hz.visible = true
	hz.gust_in = minf(hz.gust_in if hz.gust_in > 0.0 else 999.0, float(e.mini["winter"]["warn"]))
	hz.warned = false
	e.main.hud.show_message("The Pale Colossus calls the winter down! A gust is coming.")
	e.main.effects.sfx("horn", 0.4)


## Its stomp cracks the thin ice round it (hazards.gd: troops on it make for the shore).
static func on_stomp(e) -> void:
	if e.main.hazards.has_method("crack_near"):
		e.main.hazards.crack_near(e.position, float(e.stomp["radius"]), e.kind)


class FrostPatch extends Node2D:
	var main
	var radius := 55.0
	var left := 7.0
	var slow := 0.5
	var life := 0.0
	var tick_t := 0.0

	func _process(delta: float) -> void:
		left -= delta
		life += delta
		if left <= 0.0:
			queue_free()
			return
		tick_t -= delta
		if tick_t <= 0.0:
			tick_t = 0.25
			for w in main.battlefield.warriors_near(position, radius + 20.0):
				if w.is_active() and not w.is_emplacement() and w.position.distance_to(position) <= radius:
					w.apply_goo(slow, 0.4)
		queue_redraw()

	func _draw() -> void:
		var fade := clampf(left / 0.6, 0.0, 1.0)
		draw_set_transform(Vector2.ZERO, 0, Vector2(1.0, 0.6))
		draw_circle(Vector2.ZERO, radius, Color(0.75, 0.9, 1.0, 0.35 * fade))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(0.9, 0.97, 1.0, 0.85 * fade), 2.0)
		draw_set_transform(Vector2.ZERO)
		# Frost cracks: short pale lines from the middle.
		for i in 6:
			var a := i * TAU / 6.0 + 0.5
			var p := Vector2.from_angle(a) * Vector2(1.0, 0.6)
			draw_line(p * radius * 0.2, p * radius * 0.8, Color(1, 1, 1, 0.6 * fade), 1.5)
		var step := int(life * 5.0)
		for i in 4:
			var q := Vector2.from_angle(i * 1.7 + step * 0.3) * radius * 0.5 * Vector2(1.0, 0.6)
			draw_texture_rect(Sprites.white(), Rect2(q, Vector2(2, 2)), false, Color(1, 1, 1, 0.9 * fade))


# --- The Forsaken Magister -----------------------------------------------------------

static func _magister(e, delta: float) -> bool:
	var m: Dictionary = e.mini
	# The arcane beam strips the wards round its mark.
	if e.last_arcane != null and e.last_arcane != e.mb_seen_arcane:
		e.mb_seen_arcane = e.last_arcane
		if is_instance_valid(e.last_arcane):
			var r: float = m["dispel"]["radius"]
			var n := 0
			for w in e.main.battlefield.warriors_near(e.last_arcane.position, r + 20.0):
				if w.shield_hp > 0.0 and w.position.distance_to(e.last_arcane.position) <= r:
					w.shield_hp = 0.0
					n += 1
			if n > 0:
				e.main.effects.spawn_text(e.last_arcane.position + Vector2(0, -50), "Dispelled!", Color(0.85, 0.5, 1.0))
	match e.mb_state:
		"spent":
			e.mb_t -= delta
			e.cast_cd = maxf(e.cast_cd, 0.5)
			if e.mb_t <= 0.0:
				e.mb_state = ""
				e.main.effects.spawn_text(e.position + Vector2(0, -80), "It gathers itself", Color(0.8, 0.6, 1.0))
			return true
		"blink":
			e.mb_t -= delta
			e.fighting = true
			if e.mb_t <= 0.0:
				e.main.effects.spawn_burst(e.position, 40.0, Color(0.75, 0.5, 1.0))
				e.position = e.mb_at
				e.mb_state = ""
				e.main.effects.spawn_burst(e.position, 40.0, Color(0.75, 0.5, 1.0))
				e.main.effects.sfx("zap", 1.4)
			return true
	# Drained after every few spells (counted as each one goes).
	var after: int = m["spent"]["after"]
	if e.cast_state == "" and e.cast_n >= e.mb_spent_at + after:
		e.mb_spent_at = e.cast_n
		e.mb_state = "spent"
		e.mb_t = float(m["spent"]["time"])
		e.main.effects.spawn_text(e.position + Vector2(0, -80), "Drained!", Color(0.85, 0.85, 0.9))
		e.main.effects.sfx("crumble", 1.4)
		return true
	if e.cast_state != "" or e.blackout_t > 0.0 or e.position.y < 20.0:
		return false
	var b: Dictionary = m["blink"]
	var pressed := false
	for w in e.main.battlefield.warriors_near(e.position, e.radius + float(b["near"])):
		if w.is_active() and e.position.distance_to(w.position) <= e.radius + w.RADIUS + float(b["near"]):
			pressed = true
			break
	if e.mb_cd.get("blink", 1.0) <= 0.0 or (pressed and e.mb_cd.get("blink", 0.0) < float(b["every"]) * 0.5):
		var to := _blink_spot(e)
		if to != Vector2.INF:
			_ring_start(e, "blink", to, float(b["wind"]), "blink")
			e.main.effects.spawn_text(e.position + Vector2(0, -80), "Blink!", Color(0.85, 0.6, 1.0))
			e.main.effects.sfx("spell", 1.5)
			return true
	return false


## The marked spot furthest from your troops (not the one it's at), on open ground.
static func _blink_spot(e) -> Vector2:
	var best := Vector2.INF
	var best_s := -INF
	for s in e.mini["blink"]["spots"]:
		var p := Vector2(float(s[0]) * float(e.main.FIELD_W), float(s[1]))
		if p.distance_to(e.position) < 60.0:
			continue
		p = e.main.paths.open_spot(p)
		var near := INF
		for w in e.main.battlefield.get_warriors():
			if w.is_active():
				near = minf(near, p.distance_to(w.position))
		if near > best_s:
			best_s = near
			best = p
	return best


# --- Looks ---------------------------------------------------------------------------

## Their telegraphs (rings, lines, rune circles) and signs (the Butcher's armour, the
## Magister drained, the Hand's tethers to the downed), drawn in its own _draw.
static func draw(e, feet: float, size: Vector2) -> void:
	var k: float = 1.0 - e.mb_t / maxf(e.mb_total, 0.01)
	match e.mb_state:
		"howl":
			for i in 3:
				var r := 20.0 + 30.0 * fmod(k * 2.0 + i / 3.0, 1.0)
				e.draw_arc(Vector2(0, feet - size.y * 0.7), r, -PI * 0.9, -PI * 0.1, 16, Color(0.85, 0.85, 1.0, 0.7 * (1.0 - r / 50.0)), 2.0)
		"pounce_wind":
			var to: Vector2 = e.mb_at - e.position + e.mb_dir * 30.0
			var w: float = e.mini["pounce"]["width"]
			e.draw_line(Vector2(0, feet * 0.5), to, Color(1.0, 0.25, 0.15, 0.25), w * 2.0)
			e.draw_line(Vector2(0, feet * 0.5), Vector2(0, feet * 0.5).lerp(to, k), Color(1.0, 0.35, 0.2, 0.9), 3.0)
		"hammer", "blight", "frost", "blink":
			var col: Color = {"hammer": Color(1.0, 0.45, 0.2), "blight": Color(0.55, 0.8, 0.3), "frost": Color(0.7, 0.9, 1.0), "blink": Color(0.8, 0.5, 1.0)}[e.mb_state]
			var r: float = {"hammer": e.mini.get("hammer", {}).get("radius", 0.0), "blight": e.mini.get("blight", {}).get("radius", 0.0),
					"frost": e.mini.get("frost", {}).get("radius", 0.0), "blink": 26.0}[e.mb_state]
			var spots: Array = e.mb_spots if e.mb_state == "frost" else [e.mb_at]
			if e.mb_state == "blink":
				spots = [e.mb_at, e.position]
			for at in spots:
				var c: Vector2 = at - e.position
				e.draw_set_transform(c, 0, Vector2(1.0, 0.6))
				e.draw_circle(Vector2.ZERO, r, Color(col, 0.1 + 0.15 * k))
				e.draw_circle(Vector2.ZERO, r * k, Color(col, 0.2))
				e.draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(col, 0.9), 2.5)
				if e.mb_state == "blink":
					for i in 5:
						var p := Vector2.from_angle(e.life_t * 2.0 + i * TAU / 5.0) * r
						e.draw_texture_rect(Sprites.white(), Rect2(p - Vector2(2, 2), Vector2(4, 4)), false, Color(col, 0.9))
				e.draw_set_transform(Vector2.ZERO)
		"spent":
			# Drained: grey wisps off it, its staff dark.
			var step := int(e.life_t * 8.0)
			for i in 3:
				var h := float((step + i * 3) % 8) * 3.0
				e.draw_texture_rect(Sprites.white(), Rect2(Vector2((-1 + i) * 10.0, feet - size.y - h), Vector2(4, 4)), false, Color(0.75, 0.75, 0.8, 0.7 * (1.0 - h / 24.0)))
	if e.mini["type"] == "iron_butcher":
		# His armour: a bar under his health (iron grey), and sparks while it's open.
		var a: Dictionary = e.mini["armor"]
		var share: float = e.mb_armor / float(a["hp"])
		var o := Vector2(-size.x * 0.4, feet + 6.0)
		e.draw_texture_rect(Sprites.white(), Rect2(o, Vector2(size.x * 0.8, 4)), false, Color(0, 0, 0, 0.6))
		e.draw_texture_rect(Sprites.white(), Rect2(o + Vector2(1, 1), Vector2((size.x * 0.8 - 2) * share, 2)), false, Color(0.75, 0.78, 0.85))
		if e.mb_exposed > 0.0 or e.mb_armor <= 0.0:
			var step := int(e.life_t * 12.0)
			for i in 3:
				var p := Vector2(((step * 5 + i * 7) % 20 - 10) * 1.5, feet - size.y * (0.3 + 0.2 * i))
				e.draw_texture_rect(Sprites.white(), Rect2(p, Vector2(3, 3)), false, Color(1.0, 0.8, 0.3, 0.9))
	if e.mini["type"] == "mourning_hand":
		for w in e.mb_knelled:
			if is_instance_valid(w):
				var to: Vector2 = w.position - e.position
				var mid := to * 0.5 + Vector2(0, -20)
				e.draw_line(Vector2(0, feet - size.y * 0.5), mid, Color(0.5, 0.75, 0.4, 0.45), 1.5)
				e.draw_line(mid, to, Color(0.5, 0.75, 0.4, 0.45), 1.5)
