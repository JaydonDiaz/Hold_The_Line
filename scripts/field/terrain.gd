extends Node2D
## Regional terrain (Phase 3, expansion spec section 14): burning grass, boulders and
## rockfalls, thickets, sacred ground, minecarts and powder seams, floodgates, ledges,
## drawbridges and gates, rifts and unstable ground, collapsing towers, corrupted ground and
## the walls' barrage. What each map has, and the numbers, are in scripts/data/terrain_data.gd.
##
## Off unless main.terrain_open (see terrain_data.gd). It draws under the troops (over the
## ground), like hazards.gd. Anything that blocks a way (boulders, rubble, a flood, a raised
## drawbridge, a shut gate, a fallen tower) is added to the pathing as rock, and only if the
## enemies still have a way from their lanes to the castle (`_way_open`); troops in its way
## are moved out first. Everything dangerous is shown before it happens.
##
## Hooks elsewhere: projectile/trap/bolt/siege blasts → blast(); enemy apply_burn → ignite();
## apply_freeze → douse(); apply_knockback → on_knock(); a stomp → on_stomp(); a spell's
## start → null_at(); enemy pace → pace_k(); warrior unseen_by → hides(); warrior power,
## damage taken, healing and recovery → power_k(), guard_k(), heal_k(), recover_k();
## warrior's flight from danger → flee_spot(); input → click().

const TD = preload("res://scripts/data/terrain_data.gd")
const Maps = preload("res://scripts/campaign/maps.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const OUTLINE := Color(0.1, 0.07, 0.1)
const FAINT := 0.35
const UNDEAD := {"skeleton_archer": 3.0, "gravebinder": 3.0, "mourning_hand": 6.0}
const CASTERS := ["mage", "frost"]
const NEIGH := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var main
var map_id := ""
var feats: Array = []        # the map's features (terrain_data FIELDS entries, with their state)
var blockers := {}           # id -> PackedVector2Array (640-wide coordinates): what blocks now
var grass := {}              # Vector2i cell -> true: dry grass (field coordinates)
var fire := {}               # Vector2i cell -> {"s": "warn"|"burn"|"ash", "t"}
var t := 0.0
var _tick := 0.0
var _w := -1.0               # the field width the cells were laid out for
var _flee := {}              # troop -> [spot, until]
var _chasms: Array = []      # the map's chasms (field coordinates)


func setup(m, id: String) -> void:
	main = m
	map_id = id
	feats.clear()
	blockers.clear()
	grass.clear()
	fire.clear()
	_flee.clear()
	_chasms.clear()
	visible = false
	if not main.terrain_open or not TD.FIELDS.has(id):
		return
	for f in TD.FIELDS[id]:
		var d: Dictionary = (f as Dictionary).duplicate(true)
		d["k"] = TD.K[d["kind"]]
		_init_feat(d)
		feats.append(d)
	visible = true
	_lay_out()
	if not blockers.is_empty():
		_rebuild()
	if TD.NOTES.has(id) and main.hud != null:
		main.hud.show_message(TD.NOTES[id])


func active() -> bool:
	return visible and not feats.is_empty()


func feat(id: String) -> Dictionary:
	for f in feats:
		if f["id"] == id:
			return f
	return {}


func _init_feat(d: Dictionary) -> void:
	var k: Dictionary = d["k"]
	d["state"] = ""
	d["t"] = 0.0
	d["cd"] = float(d.get("first", d.get("every", 0.0)))
	match d["kind"]:
		"boulders":
			d["hp"] = float(k["hp"])
			d["state"] = "up"
			d["fuse"] = -1.0
			blockers[d["id"]] = _rect_poly(d["rect"])
		"structure":
			d["hp"] = float(k["hp"])
			d["state"] = "up"
			blockers[d["id"]] = _rect_poly(d["rect"])
		"drawbridge", "gate":
			d["state"] = "open"
			d["to"] = "open"
		"sacred":
			d["foul"] = 0.0
			d["clean"] = 0.0
			d["bad"] = 0.0
		"brazier":
			d["used"] = -1
		"track":
			d["lever_cd"] = 0.0
			d["hit"] = {}
		"unstable":
			d["n"] = 0


# --- Geometry -----------------------------------------------------------------------------

func _s() -> float:
	return float(main.FIELD_W) / Maps.BASE_W


## A point from the 640-wide layout on the field now.
func _p(v) -> Vector2:
	return Vector2(float(v[0]) * _s(), float(v[1]))


func _rect(r) -> Rect2:
	return Rect2(float(r[0]) * _s(), float(r[1]), float(r[2]) * _s(), float(r[3]))


func _rect_poly(r) -> PackedVector2Array:
	var x := float(r[0])
	var y := float(r[1])
	return PackedVector2Array([Vector2(x, y), Vector2(x + float(r[2]), y), Vector2(x + float(r[2]), y + float(r[3])), Vector2(x, y + float(r[3]))])


func _circle_poly(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		out.append(at + Vector2.from_angle(i * TAU / 10.0) * r)
	return out


## The grass cells and the chasms, for the field's width now.
func _lay_out() -> void:
	_w = float(main.FIELD_W)
	var c: float = TD.K["grass"]["cell"]
	var old := fire.duplicate()
	grass.clear()
	fire.clear()
	for f in feats:
		if f["kind"] != "grass":
			continue
		var r := _rect(f["rect"])
		for i in range(floori(r.position.x / c), ceili(r.end.x / c)):
			for j in range(floori(r.position.y / c), ceili(r.end.y / c)):
				var cell := Vector2i(i, j)
				if r.has_point(_centre(cell)):
					grass[cell] = true
					if old.has(cell):
						fire[cell] = old[cell]
	_chasms.clear()
	var m: Dictionary = Maps.fitted(Maps.get_map(map_id), main.FIELD_W)
	for tr in m.get("terrain", []):
		if tr["kind"] == "chasm":
			_chasms.append(PackedVector2Array(tr["poly"]))


func _centre(cell: Vector2i) -> Vector2:
	var c: float = TD.K["grass"]["cell"]
	return (Vector2(cell) + Vector2(0.5, 0.5)) * c


func _cell(p: Vector2) -> Vector2i:
	var c: float = TD.K["grass"]["cell"]
	return Vector2i(floori(p.x / c), floori(p.y / c))


func _in_circle(f: Dictionary, p: Vector2, pad := 0.0) -> bool:
	return _p(f["at"]).distance_to(p) <= float(f["r"]) * (_s() if f.has("scale") else 1.0) + pad


# --- Blocking ------------------------------------------------------------------------------

## The map as it is now (thin ice that broke is water), with what blocks added as rock.
func _rebuild() -> void:
	var base: Dictionary = main.hazards.raw if not main.hazards.ice.is_empty() else Maps.get_map(map_id)
	var raw: Dictionary = base.duplicate(true)
	if not raw.has("terrain"):
		raw["terrain"] = []
	for id in blockers:
		raw["terrain"].append({"kind": "rock", "poly": Array(blockers[id])})
	main.paths.set_map(raw)
	main.paths.invalidate()
	main.battlefield.warriors_changed()


## Whether every lane still has a way to the castle for a big foe.
func _way_open() -> bool:
	var goal := Vector2(main.FIELD_W * 0.5, main.CASTLE_Y - 30.0)
	for l in main.paths.lanes:
		for x in [l.x + (l.y - l.x) * 0.25, (l.x + l.y) * 0.5, l.y - (l.y - l.x) * 0.25]:
			var from := Vector2(x, 10.0)
			if main.paths.blocked(from, 14.0):
				continue
			var route: PackedVector2Array = main.paths.enemy_route(from, goal, 24.0)
			if route.is_empty() or route[route.size() - 1].distance_to(goal) > 48.0:
				return false
	return true


## Blocks `poly` (640-wide coordinates) as `id`, if that leaves a way through. Troops in it
## are moved out of it. Returns whether it blocked.
func try_block(id: String, poly: PackedVector2Array) -> bool:
	blockers[id] = poly
	_rebuild()
	if not _way_open():
		blockers.erase(id)
		_rebuild()
		return false
	var fpoly := _fit(poly)
	for w in main.battlefield.get_warriors():
		if w.is_emplacement():
			continue
		if Geometry2D.is_point_in_polygon(w.position, fpoly) or main.paths.blocked(w.position, w.RADIUS * 0.5):
			w.position = main.paths.open_spot(w.position)
		if Geometry2D.is_point_in_polygon(w.post, fpoly):
			w.set_post(main.paths.open_spot(w.post))
	return true


func unblock(id: String) -> void:
	if blockers.erase(id):
		_rebuild()


func _fit(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in poly:
		out.append(Vector2(q.x * _s(), q.y))
	return out


# --- Per frame -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if main == null or not active():
		return
	if not main.started or get_tree().paused:
		return
	t += delta
	if _w != float(main.FIELD_W):
		_lay_out()
	_fire_step(delta)
	var tick := false
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		tick = true
		_fire_tick()
	for f in feats:
		match f["kind"]:
			"boulders":
				_boulders(f, delta)
			"rockfall":
				_rockfall(f, delta)
			"thicket":
				if tick:
					_thicket(f)
			"sacred":
				if tick:
					_sacred(f)
			"track":
				_track(f, delta)
			"deposit":
				_deposit(f, delta)
			"floodgate":
				_floodgate(f, delta)
			"drawbridge", "gate":
				_winch(f, delta)
			"rift":
				_rift(f, delta)
			"unstable":
				_unstable(f, delta)
			"surge":
				_surge(f, delta)
			"structure":
				_structure(f, delta)
			"corrupt":
				if tick:
					_corrupt(f)
			"barrage":
				_barrage(f, delta)
	queue_redraw()


func _fighting() -> bool:
	return main.wave_active


func _foes_in(at: Vector2, r: float) -> Array:
	return main.battlefield.enemies_near(at, r + 40.0).filter(func(e): return not e.dead and not e.flying and e.position.distance_to(at) <= r + e.radius)


func _troops_in(at: Vector2, r: float) -> Array:
	return main.battlefield.warriors_near(at, r + 30.0).filter(func(w): return w.is_active() and not w.sheltered() and w.position.distance_to(at) <= r + w.RADIUS)


## Rot (defiled or corrupted ground): steady, not a blow (armour doesn't turn it), though it
## can bring a troop down.
func _rot(w, amount: float) -> void:
	if w.hp > amount + 1.0:
		w.hp -= amount
	else:
		_hurt_troop(w, amount)


func _hurt_troop(w, amount: float) -> void:
	main.hit_area = true
	w.take_damage(amount)
	main.hit_area = false


## A blast at `at`: everyone within `r` hurt `dmg` (foes and troops alike), thrown out.
func _boom(at: Vector2, r: float, dmg: float, push := 40.0) -> void:
	for e in _foes_in(at, r):
		e.take_damage(dmg, true, "explosive")
		if not e.boss and e.position != at:
			e.apply_knockback(at.direction_to(e.position) * push)
	for w in _troops_in(at, r):
		_hurt_troop(w, dmg)
		if is_instance_valid(w) and w.is_active():
			w.shove((at.direction_to(w.position) if w.position != at else Vector2.DOWN) * push, 0.4)
	main.effects.spawn_burst(at, r, Color(1.0, 0.6, 0.25))
	main.effects.spawn_burst(at, r * 0.5, Color(1.0, 0.9, 0.5))
	main.effects.sfx("boom", 0.9)


# --- Fire (Ashwatch) -----------------------------------------------------------------------

## Sets the grass within `r` of `at` alight (a moment's smoulder, then flames).
func ignite(at: Vector2, r: float) -> void:
	if grass.is_empty():
		return
	var c: float = TD.K["grass"]["cell"]
	var a := _cell(at - Vector2(r, r))
	var b := _cell(at + Vector2(r, r))
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			var cell := Vector2i(i, j)
			if grass.has(cell) and not fire.has(cell) and _centre(cell).distance_to(at) <= r + c * 0.5:
				fire[cell] = {"s": "warn", "t": 0.4}


## Puts the fire within `r` of `at` out (frost): it won't burn there again.
func douse(at: Vector2, r := -1.0) -> void:
	if fire.is_empty():
		return
	if r < 0.0:
		r = TD.K["grass"]["douse"]
	for cell: Vector2i in fire.keys():
		var s: String = fire[cell]["s"]
		if (s == "warn" or s == "burn") and _centre(cell).distance_to(at) <= r:
			fire[cell] = {"s": "wet", "t": 0.0}


func _fire_step(delta: float) -> void:
	if fire.is_empty():
		return
	var g: Dictionary = TD.K["grass"]
	var lit := []
	for cell: Vector2i in fire:
		var f: Dictionary = fire[cell]
		match f["s"]:
			"warn":
				f["t"] -= delta
				if f["t"] <= 0.0:
					f["s"] = "burn"
					f["t"] = float(g["burn"])
					lit.append(cell)
			"burn":
				f["t"] -= delta
				if f["t"] <= 0.0:
					f["s"] = "ash"
	for cell: Vector2i in lit:
		for n in NEIGH:
			var c2: Vector2i = cell + n
			if grass.has(c2) and not fire.has(c2):
				fire[c2] = {"s": "warn", "t": float(g["warn"])}


func _fire_tick() -> void:
	if grass.is_empty():
		return
	# A burning foe walking through the grass sets it alight.
	for e in main.battlefield.get_enemies():
		if not e.dead and not e.flying and e.burn_timer > 0.0 and grass.has(_cell(e.position)) and not fire.has(_cell(e.position)):
			ignite(e.position, 4.0)
	if fire.is_empty():
		return
	var g: Dictionary = TD.K["grass"]
	var c: float = g["cell"]
	for cell: Vector2i in fire:
		if fire[cell]["s"] != "burn":
			continue
		var at := _centre(cell)
		for e in _foes_in(at, c * 0.6):
			e.apply_burn(float(g["foe_dps"]), float(g["foe_burn"]))
		for w in _troops_in(at, c * 0.5):
			if not w.is_emplacement():
				_hurt_troop(w, float(g["troop_dps"]) * 0.25)


func burning_at(p: Vector2) -> bool:
	var f = fire.get(_cell(p))
	return f != null and (f["s"] == "burn" or f["s"] == "warn")


func _brazier_click(f: Dictionary) -> void:
	if not _fighting():
		main.hud.show_message("Light the brazier during a wave")
		return
	if int(f["used"]) == main.wave:
		main.hud.show_message("The brazier's been fired this wave")
		return
	f["used"] = main.wave
	var aim := _p(f["aim"])
	ignite(aim, 36.0)
	main.effects.spawn_burst(_p(f["at"]), 26.0, Color(1.0, 0.6, 0.2))
	main.effects.spawn_burst(aim, 40.0, Color(1.0, 0.5, 0.15))
	main.effects.spawn_text(aim + Vector2(0, -30), "Fire in the grass!", Color(1.0, 0.6, 0.25))
	main.effects.sfx("boom", 1.3)


# --- Boulders and rockfalls (Stonehollow) ---------------------------------------------------

func _boulders(f: Dictionary, delta: float) -> void:
	if f["state"] != "up":
		return
	if float(f["fuse"]) >= 0.0:
		f["fuse"] -= delta
		if f["fuse"] < 0.0:
			var k: Dictionary = f["k"]
			_boom(_rect(f["rect"]).get_center(), float(k["blast_r"]), float(k["blast"]))
			_break_boulders(f)
	elif float(f["hp"]) <= 0.0:
		_break_boulders(f)


func _break_boulders(f: Dictionary) -> void:
	f["state"] = "gone"
	f["fuse"] = -1.0
	unblock(f["id"])
	var at := _rect(f["rect"]).get_center()
	main.effects.spawn_burst(at, 50.0, Color(0.6, 0.55, 0.5))
	main.effects.spawn_text(at + Vector2(0, -30), "The way is clear!", Color(0.9, 0.85, 0.7))
	main.effects.sfx("crumble", 0.8)


func _boulders_click(f: Dictionary) -> void:
	if f["state"] != "up":
		return
	if float(f["fuse"]) >= 0.0:
		main.hud.show_message("The charges are already set")
		return
	var cost: int = f["k"]["cost"]
	if main.gold < cost:
		main.hud.show_message("Charges cost %dg" % cost)
		return
	main.gold -= cost
	f["fuse"] = float(f["k"]["fuse"])
	main.hud.show_message("Charges set: stand clear!")
	main.effects.sfx("hit", 1.4)


func _rockfall(f: Dictionary, delta: float) -> void:
	var k: Dictionary = f["k"]
	match f["state"]:
		"":
			if not _fighting():
				return
			f["cd"] -= delta
			if f["cd"] > 0.0:
				return
			for u in f.get("unless", []):
				if blockers.has(u):
					f["cd"] = 3.0
					return
			f["state"] = "warn"
			f["t"] = float(k["warn"])
			var at := _rect(f["rect"]).get_center()
			main.effects.spawn_text(at + Vector2(0, -40), "Rocks!", Color(0.95, 0.8, 0.5))
			main.effects.sfx("crumble", 1.3)
		"warn":
			f["t"] -= delta
			if f["t"] <= 0.0:
				var r := _rect(f["rect"])
				var at := r.get_center()
				for e in _foes_in(at, r.size.length() * 0.5):
					if r.grow(e.radius).has_point(e.position):
						e.take_damage(float(k["damage"]), true, "explosive")
				for w in _troops_in(at, r.size.length() * 0.5):
					if r.grow(w.RADIUS).has_point(w.position):
						_hurt_troop(w, float(k["damage"]))
				main.effects.spawn_burst(at, r.size.x * 0.6, Color(0.6, 0.55, 0.5))
				main.effects.sfx("crumble", 0.6)
				if try_block(f["id"], _rect_poly(f["rect"])):
					f["state"] = "down"
					f["t"] = float(k["time"])
					f["hp"] = float(k["hp"])
				else:
					f["state"] = ""
					f["cd"] = float(f["every"])
		"down":
			f["t"] -= delta
			if f["t"] <= 0.0 or float(f["hp"]) <= 0.0:
				unblock(f["id"])
				f["state"] = ""
				f["cd"] = float(f["every"])
				main.effects.spawn_burst(_rect(f["rect"]).get_center(), 40.0, Color(0.6, 0.55, 0.5))


# --- Thickets (Greenwood) ------------------------------------------------------------------

func in_thicket(p: Vector2) -> bool:
	for f in feats:
		if f["kind"] == "thicket" and _rect(f["rect"]).has_point(p):
			return true
	return false


func _thicket(f: Dictionary) -> void:
	var r := _rect(f["rect"])
	for e in main.battlefield.enemies_near(r.get_center(), r.size.length() * 0.5 + 60.0):
		if e.dead or e.boss or e.flying:
			continue
		var inside := r.has_point(e.position)
		if inside and not e.concealed:
			e.concealed = true
			e.conceal_level = 1
			e.set_meta("thicket", true)
			if e.revealed_t <= 0.0:
				e.modulate.a = FAINT
		elif not inside and e.has_meta("thicket") and not in_thicket(e.position):
			e.remove_meta("thicket")
			e.concealed = false
			e.modulate.a = 1.0


## Whether troop w, in a thicket, is hidden from foe e (too far off to pick it out).
func hides(w, e) -> bool:
	if w.is_emplacement() or not in_thicket(w.position):
		return false
	return e.position.distance_to(w.position) > float(TD.K["thicket"]["seen"])


# --- Sacred ground (Mercy Vale) -------------------------------------------------------------

func _sacred_at(p: Vector2) -> Dictionary:
	for f in feats:
		if f["kind"] == "sacred" and _in_circle(f, p):
			return f
	return {}


func _sacred(f: Dictionary) -> void:
	var k: Dictionary = f["k"]
	var at := _p(f["at"])
	var r: float = f["r"]
	if float(f["bad"]) > 0.0:
		f["bad"] -= 0.25
		var healers := 0
		for w in _troops_in(at, r):
			if w.is_emplacement():
				continue
			_rot(w, w.max_hp * float(k["rot"]) * 0.25)
			if w.kind == "healer":
				healers += 1
		if healers > 0:
			f["clean"] += float(k["cleanse"]) * 0.25 * healers
			if float(f["clean"]) >= 100.0:
				f["bad"] = 0.0
		if float(f["bad"]) <= 0.0:
			f["bad"] = 0.0
			f["clean"] = 0.0
			f["foul"] = 0.0
			main.effects.spawn_burst(at, r, Color(1.0, 0.95, 0.6))
			main.effects.spawn_text(at + Vector2(0, -40), "Cleansed!", Color(1.0, 0.95, 0.6))
		return
	for w in _troops_in(at, r):
		if not w.is_emplacement() and w.hp < w.max_hp:
			w._mend(float(k["regen"]) * 0.25)
	for e in _foes_in(at, r):
		f["foul"] += float(k["foul"]) * 0.25 * float(UNDEAD.get(e.kind, 1.0))
	if float(f["foul"]) >= 100.0:
		f["bad"] = float(k["time"])
		f["clean"] = 0.0
		main.effects.spawn_burst(at, r, Color(0.35, 0.15, 0.4))
		main.effects.spawn_text(at + Vector2(0, -40), "The ground is defiled!", Color(0.7, 0.4, 0.8))
		main.hud.show_message("Sacred ground defiled! A Healer standing in it can cleanse it.")
		main.effects.sfx("spell", 0.5)


# --- Minecarts and powder (Deepdelve) --------------------------------------------------------

func _track(f: Dictionary, delta: float) -> void:
	var k: Dictionary = f["k"]
	f["lever_cd"] = maxf(float(f["lever_cd"]) - delta, 0.0)
	match f["state"]:
		"":
			if not _fighting():
				return
			f["cd"] -= delta
			if f["cd"] <= 0.0:
				_cart_warn(f, float(k["warn"]))
		"warn":
			f["t"] -= delta
			if f["t"] <= 0.0:
				f["state"] = "run"
				f["pos"] = 0.0
				f["hit"] = {}
				main.effects.sfx("crumble", 1.6)
		"run":
			var a := _p(f["from"])
			var b := _p(f["to"])
			var length := a.distance_to(b)
			f["pos"] = float(f["pos"]) + float(k["speed"]) * delta
			var at := a.lerp(b, clampf(float(f["pos"]) / length, 0.0, 1.0))
			var side := (b - a).orthogonal().normalized()
			var width: float = k["width"]
			for e in _foes_in(at, width + 10.0):
				if f["hit"].has(e):
					continue
				f["hit"][e] = true
				e.take_damage(float(k["foe"]), true, "explosive")
				if not e.boss:
					var away: Vector2 = side if side.dot(e.position - at) >= 0.0 else -side
					e.apply_knockback(away * float(k["push"]))
					e.apply_stun(float(k["stun"]))
			for w in _troops_in(at, width + 6.0):
				if f["hit"].has(w) or w.is_emplacement():
					continue
				f["hit"][w] = true
				_hurt_troop(w, float(k["troop"]))
				if is_instance_valid(w) and w.is_active():
					var away2: Vector2 = side if side.dot(w.position - at) >= 0.0 else -side
					w.shove(away2 * float(k["push"]), float(k["stun"]))
			if float(f["pos"]) >= length:
				f["state"] = ""
				f["cd"] = float(f["every"])
				main.effects.spawn_burst(b, 24.0, Color(0.6, 0.5, 0.35))


func _cart_warn(f: Dictionary, warn: float) -> void:
	f["state"] = "warn"
	f["t"] = warn
	main.effects.spawn_text(_p(f["from"]) + Vector2(0, -30), "Cart coming!", Color(1.0, 0.85, 0.4))
	main.effects.sfx("horn", 1.8)


func _lever_click(f: Dictionary) -> void:
	if f["state"] != "":
		return
	if float(f["lever_cd"]) > 0.0:
		main.hud.show_message("The next cart isn't loaded yet (%d s)" % ceili(float(f["lever_cd"])))
		return
	f["lever_cd"] = float(f["k"]["lever"])
	_cart_warn(f, float(f["k"]["warn"]) * 0.6)


## Whether p is on a track a cart is about to come down (or coming down).
func _on_live_track(p: Vector2, pad: float) -> Vector2:
	for f in feats:
		if f["kind"] != "track" or (f["state"] != "warn" and f["state"] != "run"):
			continue
		var a := _p(f["from"])
		var b := _p(f["to"])
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if q.distance_to(p) <= float(f["k"]["width"]) + pad:
			var side := (b - a).orthogonal().normalized()
			return side if side.dot(p - q) >= 0.0 else -side
	return Vector2.ZERO


func _deposit(f: Dictionary, delta: float) -> void:
	var k: Dictionary = f["k"]
	match f["state"]:
		"fuse":
			f["t"] -= delta
			if f["t"] <= 0.0:
				var at := _p(f["at"])
				_boom(at, float(k["radius"]), float(k["damage"]), 60.0)
				main.effects.spawn_text(at + Vector2(0, -40), "KA-BOOM!", Color(1.0, 0.7, 0.3))
				if try_block(f["id"], _circle_poly(Vector2(float(f["at"][0]), float(f["at"][1])), float(k["rubble"]))):
					f["state"] = "rubble"
					f["t"] = float(k["time"])
				else:
					f["state"] = "spent"
		"rubble":
			f["t"] -= delta
			if f["t"] <= 0.0:
				unblock(f["id"])
				f["state"] = "spent"


func set_off(f: Dictionary) -> void:
	if f["state"] != "":
		return
	f["state"] = "fuse"
	f["t"] = float(f["k"]["fuse"])
	main.effects.spawn_text(_p(f["at"]) + Vector2(0, -30), "Fizz...", Color(1.0, 0.8, 0.4))
	main.effects.sfx("hit", 1.8)


# --- Floodgates (Sable Crossing) -------------------------------------------------------------

func _floodgate(f: Dictionary, delta: float) -> void:
	var k: Dictionary = f["k"]
	f["cd"] = maxf(float(f["cd"]) - delta, 0.0)
	match f["state"]:
		"warn":
			f["t"] -= delta
			if f["t"] <= 0.0:
				var r := _rect(f["rect"])
				for e in _foes_in(r.get_center(), r.size.length() * 0.5):
					if r.grow(e.radius * 0.5).has_point(e.position):
						e.take_damage(float(k["damage"]))
						if not e.boss:
							e.apply_knockback(Vector2(0, -float(k["push"])))
						e.apply_stun(0.6)
				if try_block(f["id"], _rect_poly(f["rect"])):
					f["state"] = "flood"
					f["t"] = float(k["time"])
					main.effects.spawn_burst(r.get_center(), r.size.x * 0.6, Color(0.5, 0.75, 1.0))
					main.effects.sfx("splash")
					main.hud.show_message("The ford is flooded: only the bridges cross")
				else:
					f["state"] = ""
		"flood":
			f["t"] -= delta
			if f["t"] <= 0.0:
				unblock(f["id"])
				f["state"] = ""
				main.effects.spawn_text(_rect(f["rect"]).get_center() + Vector2(0, -30), "The water falls", Color(0.6, 0.8, 1.0))


func _floodgate_click(f: Dictionary) -> void:
	if f["state"] != "":
		return
	if float(f["cd"]) > 0.0:
		main.hud.show_message("The sluices are refilling (%d s)" % ceili(float(f["cd"])))
		return
	f["state"] = "warn"
	f["t"] = float(f["k"]["warn"])
	f["cd"] = float(f["k"]["every"])
	main.hud.show_message("Floodgates open! Clear the ford!")
	main.effects.sfx("horn", 0.7)


func _flooding(p: Vector2, pad: float) -> bool:
	for f in feats:
		if f["kind"] == "floodgate" and (f["state"] == "warn" or f["state"] == "flood") and _rect(f["rect"]).grow(pad).has_point(p):
			return true
	return false


# --- Ledges (the Monastery) ------------------------------------------------------------------

func on_ledge(p: Vector2) -> bool:
	for f in feats:
		if f["kind"] == "ledge" and _rect(f["rect"]).has_point(p):
			return true
	return false


func _has(kind: String) -> bool:
	return feats.any(func(f): return f["kind"] == kind)


## A foe knocked back: on the steps it tumbles; to a chasm's edge, it goes over.
func on_knock(e, push: Vector2) -> void:
	if not _has("ledge") or e.dead or e.flying:
		return
	var k: Dictionary = TD.K["ledge"]
	var ahead: Vector2 = e.position + push
	for poly in _chasms:
		var near := Geometry2D.is_point_in_polygon(ahead, poly)
		if not near:
			for i in poly.size():
				if Geometry2D.get_closest_point_to_segment(ahead, poly[i], poly[(i + 1) % poly.size()]).distance_to(ahead) <= float(k["edge"]):
					near = true
					break
		if near:
			if e.boss:
				e.take_damage(e.max_hp * 0.1)
				e.apply_stun(1.0)
				main.effects.spawn_text(e.position + Vector2(0, -50), "Clambers back!", Color(0.9, 0.85, 0.7))
			else:
				main.effects.spawn_text(e.position + Vector2(0, -40), "Over the edge!", Color(0.9, 0.85, 0.7))
				e.take_damage(1e9)
			return
	if main.paths.in_ford(e.position) and not e.boss and float(e.get_meta("tumble_t", -10.0)) < t - 1.0:
		e.set_meta("tumble_t", t)
		e.take_damage(float(k["tumble"]))
		e.apply_stun(float(k["stun"]))
		main.effects.spawn_text(e.position + Vector2(0, -36), "Tumbles!", Color(0.9, 0.85, 0.7))


# --- Drawbridges and gates (the Free Cities) --------------------------------------------------

func _winch(f: Dictionary, delta: float) -> void:
	if f["state"] != "moving":
		return
	f["t"] -= delta
	if f["t"] > 0.0:
		return
	if f["to"] == "shut":
		if try_block(f["id"], _rect_poly(f["rect"])):
			f["state"] = "shut"
			main.effects.sfx("hit", 0.6)
		else:
			f["state"] = "open"
			f["to"] = "open"
			main.hud.show_message("It won't close: that would cut off every way through")
	else:
		unblock(f["id"])
		f["state"] = "open"
		main.effects.sfx("hit", 0.8)


func _winch_click(f: Dictionary) -> void:
	if f["state"] == "moving":
		return
	f["to"] = "shut" if f["state"] == "open" else "open"
	f["state"] = "moving"
	f["t"] = float(f["k"]["swing"])
	var what := "drawbridge" if f["kind"] == "drawbridge" else "gate"
	main.hud.show_message(("Raising the %s" if f["kind"] == "drawbridge" else "Shutting the %s") % what if f["to"] == "shut"
			else ("Lowering the %s" if f["kind"] == "drawbridge" else "Opening the %s") % what)
	main.effects.sfx("hit", 1.2)


func _closing(p: Vector2, pad: float) -> bool:
	for f in feats:
		if (f["kind"] == "drawbridge" or f["kind"] == "gate") and f["state"] == "moving" and f["to"] == "shut" and _rect(f["rect"]).grow(pad).has_point(p):
			return true
	return false


# --- Rifts, unstable ground, surges, dead stone (the Arcane Spires) --------------------------

func _rift(f: Dictionary, delta: float) -> void:
	var k: Dictionary = f["k"]
	match f["state"]:
		"":
			if not _fighting():
				return
			f["cd"] -= delta
			if f["cd"] <= 0.0:
				f["state"] = "warn"
				f["t"] = float(k["warn"])
				main.effects.sfx("spell", 1.6)
		"warn":
			f["t"] -= delta
			if f["t"] <= 0.0:
				f["state"] = "open"
				f["t"] = float(k["open"])
				main.effects.spawn_text(_p(f["a"]) + Vector2(0, -36), "A rift opens!", Color(0.85, 0.6, 1.0))
		"open":
			f["t"] -= delta
			var a := _p(f["a"])
			var b := _p(f["b"])
			for e in _foes_in(a, float(k["radius"])):
				if e.boss or float(e.get_meta("rift_t", -10.0)) > t - 2.0:
					continue
				e.set_meta("rift_t", t)
				main.effects.spawn_burst(e.position, 20.0, Color(0.8, 0.5, 1.0))
				e.position = main.paths.open_spot(b + Vector2(randf_range(-12.0, 12.0), 18.0))
				main.effects.spawn_burst(e.position, 20.0, Color(0.8, 0.5, 1.0))
			if f["t"] <= 0.0:
				f["state"] = ""
				f["cd"] = float(f["every"])


func _unstable(f: Dictionary, delta: float) -> void:
	var k: Dictionary = f["k"]
	var spots: Array = f["spots"]
	match f["state"]:
		"":
			if not _fighting():
				return
			f["cd"] -= delta
			if f["cd"] <= 0.0:
				f["state"] = "warn"
				f["t"] = float(k["warn"])
		"warn":
			f["t"] -= delta
			if f["t"] <= 0.0:
				var s: Array = spots[int(f["n"]) % spots.size()]
				var at := _p(s)
				var r := float(s[2])
				for e in _foes_in(at, r):
					e.take_damage(float(k["damage"]), true, "magic")
					main.detection.struck(e)
				for w in _troops_in(at, r):
					if not w.is_emplacement():
						_hurt_troop(w, float(k["damage"]))
				main.effects.spawn_burst(at, r, Color(0.8, 0.5, 1.0))
				main.effects.sfx("zap", 0.8)
				f["n"] = int(f["n"]) + 1
				f["state"] = ""
				f["cd"] = float(k["every"])


func _flaring(p: Vector2, pad: float) -> bool:
	for f in feats:
		if f["kind"] == "unstable" and f["state"] == "warn":
			var s: Array = f["spots"][int(f["n"]) % (f["spots"] as Array).size()]
			if _p(s).distance_to(p) <= float(s[2]) + pad:
				return true
	return false


func _surge(f: Dictionary, delta: float) -> void:
	var k: Dictionary = f["k"]
	match f["state"]:
		"":
			if not _fighting():
				return
			f["cd"] -= delta
			if f["cd"] <= float(k["warn"]) and not f.get("told", false):
				f["told"] = true
				main.hud.show_message("Power is gathering in the Spires: a surge is coming")
			if f["cd"] <= 0.0:
				f["state"] = "on"
				f["t"] = float(k["time"])
				f["told"] = false
				main.effects.sfx("spell", 0.6)
				main.hud.show_message("Surge! Your spellcasters hit harder")
		"on":
			f["t"] -= delta
			if f["t"] <= 0.0:
				f["state"] = ""
				f["cd"] = float(f["every"])


func surging() -> bool:
	for f in feats:
		if f["kind"] == "surge" and f["state"] == "on":
			return true
	return false


## Whether p is on dead stone (no spell can be started there).
func null_at(p: Vector2) -> bool:
	for f in feats:
		if f["kind"] == "null" and _in_circle(f, p):
			return true
	return false


# --- Towers, corruption, the barrage (Dawnspire) ---------------------------------------------

func _fall_zone(f: Dictionary) -> Rect2:
	var r: Array = f["rect"]
	var d := Vector2(float(f["fall"][0]), float(f["fall"][1]))
	var len: float = f["len"]
	var box := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	return box.merge(Rect2(box.position + d * len, box.size))


func _structure(f: Dictionary, delta: float) -> void:
	var k: Dictionary = f["k"]
	match f["state"]:
		"up":
			if float(f["hp"]) <= 0.0:
				f["state"] = "warn"
				f["t"] = float(k["warn"])
				main.effects.spawn_text(_rect(f["rect"]).get_center() + Vector2(0, -50), "It's coming down!", Color(1.0, 0.7, 0.4))
				main.effects.sfx("crumble", 1.2)
		"warn":
			f["t"] -= delta
			if f["t"] <= 0.0:
				var z: Rect2 = _fall_zone(f)
				var fz := Rect2(z.position.x * _s(), z.position.y, z.size.x * _s(), z.size.y)
				for e in _foes_in(fz.get_center(), fz.size.length() * 0.5):
					if fz.grow(e.radius * 0.5).has_point(e.position):
						e.take_damage(float(k["damage"]), true, "explosive")
				for w in _troops_in(fz.get_center(), fz.size.length() * 0.5):
					if fz.grow(w.RADIUS * 0.5).has_point(w.position):
						_hurt_troop(w, float(k["damage"]))
				blockers.erase(f["id"])
				var zr := [z.position.x, z.position.y, z.size.x, z.size.y]
				if not try_block(f["id"] + "_rubble", _rect_poly(zr)):
					_rebuild()
					f["rubble_free"] = true
				f["state"] = "fallen"
				main.effects.spawn_burst(fz.get_center(), fz.size.length() * 0.4, Color(0.6, 0.55, 0.5))
				main.effects.sfx("boom", 0.6)


func _corrupt(f: Dictionary) -> void:
	var at := _p(f["at"])
	for w in _troops_in(at, float(f["r"])):
		if not w.is_emplacement():
			_rot(w, w.max_hp * float(f["k"]["rot"]) * 0.25)


func _corrupt_at(p: Vector2) -> bool:
	for f in feats:
		if f["kind"] == "corrupt" and _in_circle(f, p):
			return true
	return false


func _barrage(f: Dictionary, delta: float) -> void:
	var k: Dictionary = f["k"]
	match f["state"]:
		"":
			if not _fighting():
				return
			f["cd"] -= delta
			if f["cd"] <= 0.0:
				var troops: Array = main.battlefield.get_warriors().filter(func(w): return w.is_active() and not w.is_emplacement() and not w.sheltered())
				if troops.is_empty():
					f["cd"] = 2.0
					return
				var w = troops[randi() % troops.size()]
				f["at"] = w.position + Vector2(randf_range(-20.0, 20.0), randf_range(-20.0, 20.0))
				f["state"] = "warn"
				f["t"] = float(k["warn"])
				main.effects.sfx("horn", 1.4)
		"warn":
			f["t"] -= delta
			if f["t"] <= 0.0:
				var at: Vector2 = f["at"]
				for e in _foes_in(at, float(k["radius"])):
					e.take_damage(float(k["damage"]), true, "explosive")
				for w in _troops_in(at, float(k["radius"])):
					_hurt_troop(w, float(k["damage"]))
				blast(at, float(k["radius"]), "explosive", 40.0)
				main.effects.spawn_burst(at, float(k["radius"]), Color(1.0, 0.55, 0.25))
				main.effects.sfx("boom", 1.0)
				f["state"] = ""
				f["cd"] = float(f["every"])


func _barrage_at(p: Vector2, pad: float) -> bool:
	for f in feats:
		if f["kind"] == "barrage" and f["state"] == "warn" and (f["at"] as Vector2).distance_to(p) <= float(f["k"]["radius"]) + pad:
			return true
	return false


# --- What the rest of the game asks --------------------------------------------------------

## A blast at `at` (radius `r`, its damage school, how hard): blasts break stone and set off
## powder; fire lights the grass.
func blast(at: Vector2, r: float, school: String, power := 60.0, style := "") -> void:
	if not active():
		return
	if style == "fireball" or school == "fire":
		ignite(at, r * 0.6)
	var hard: bool = school == "explosive" or style == "shell"
	for f in feats:
		match f["kind"]:
			"boulders", "rockfall", "structure":
				if not hard:
					continue
				var live: bool = (f["kind"] == "boulders" and f["state"] == "up") or (f["kind"] == "rockfall" and f["state"] == "down") or (f["kind"] == "structure" and f["state"] == "up")
				if live and _rect(f["rect"]).grow(r).has_point(at):
					f["hp"] = float(f["hp"]) - power * 2.0
			"deposit":
				if (hard or style == "fireball" or school == "fire") and _p(f["at"]).distance_to(at) <= r + 16.0:
					set_off(f)


## A boss's stomp: towers near it shake, powder near it goes up.
func on_stomp(e) -> void:
	if not active():
		return
	for f in feats:
		if f["kind"] == "structure" and f["state"] == "up" and _rect(f["rect"]).get_center().distance_to(e.position) <= 150.0:
			f["hp"] = float(f["hp"]) - float(f["k"]["stomp"])
		elif f["kind"] == "deposit" and _p(f["at"]).distance_to(e.position) <= 120.0:
			set_off(f)


## A click on the field: a brazier, charges, a lever, a winch. Returns whether it was one.
func click(p: Vector2) -> bool:
	if not active():
		return false
	for f in feats:
		var pick := 30.0
		match f["kind"]:
			"brazier":
				if _p(f["at"]).distance_to(p) <= pick:
					_brazier_click(f)
					return true
			"boulders":
				if f["state"] == "up" and _rect(f["rect"]).grow(8.0).has_point(p):
					_boulders_click(f)
					return true
			"track":
				if _p(f["lever"]).distance_to(p) <= pick:
					_lever_click(f)
					return true
			"deposit":
				if f["state"] == "" and _p(f["at"]).distance_to(p) <= 26.0:
					set_off(f)
					return true
			"floodgate":
				if _p(f["lever"]).distance_to(p) <= pick:
					_floodgate_click(f)
					return true
			"drawbridge", "gate":
				if _p(f["winch"]).distance_to(p) <= pick:
					_winch_click(f)
					return true
	return false


## Troop w's damage here: from cover, from a ledge, in a surge, on dead stone, on corrupted ground.
func power_k(w) -> float:
	if not active():
		return 1.0
	var k := 1.0
	if in_thicket(w.position):
		k *= 1.0 + float(TD.K["thicket"]["ambush"])
	if on_ledge(w.position):
		k *= 1.0 + float(TD.K["ledge"]["power"])
	if CASTERS.has(w.kind):
		if surging():
			k *= 1.0 + float(TD.K["surge"]["power"])
		if null_at(w.position):
			k *= 1.0 - float(TD.K["null"]["weak"])
	if _corrupt_at(w.position):
		k *= 1.0 - float(TD.K["corrupt"]["weak"])
	return k


## What a blow on troop w comes to here (a ledge: less).
func guard_k(w) -> float:
	if active() and on_ledge(w.position):
		return 1.0 - float(TD.K["ledge"]["guard"])
	return 1.0


## Healing on troop w here: more on sacred ground, half on defiled or corrupted.
func heal_k(w) -> float:
	if not active():
		return 1.0
	if _corrupt_at(w.position):
		return 0.5
	var f := _sacred_at(w.position)
	if f.is_empty():
		return 1.0
	return 0.5 if float(f["bad"]) > 0.0 else 1.0 + float(TD.K["sacred"]["heal"])


## How much quicker a downed troop here recovers (sacred ground: its death comes slower,
## or it's up sooner).
func recover_k(w) -> float:
	if not active():
		return 1.0
	var f := _sacred_at(w.position)
	if f.is_empty() or float(f["bad"]) > 0.0:
		return 1.0
	return 1.0 / float(TD.K["sacred"]["down"])


## A foe's pace here (corrupted ground: quicker).
func pace_k(e) -> float:
	if active() and _corrupt_at(e.position):
		return 1.0 + float(TD.K["corrupt"]["haste"])
	return 1.0


## Where troop w should get to, standing where something is about to happen (fire, a cart,
## a flood, a gate closing, a flare, a falling stone or tower); Vector2.INF if it's fine.
func flee_spot(w):
	if not active() or w.is_emplacement():
		return Vector2.INF
	var p: Vector2 = w.position
	var r: float = w.RADIUS
	var keep = _flee.get(w)
	if keep != null and float(keep[1]) > t and p.distance_to(keep[0]) > 4.0:
		return keep[0]
	var spot := Vector2.INF
	var side := _on_live_track(p, r)
	if side != Vector2.ZERO:
		spot = p + side * (float(TD.K["track"]["width"]) + r + 14.0)
	elif burning_at(p):
		spot = _out_of_fire(p)
	elif _flooding(p, r) or _closing(p, r) or _flaring(p, r) or _barrage_at(p, r) or _falling(p, r):
		spot = _step_out(p, r)
	if spot == Vector2.INF:
		_flee.erase(w)
		return Vector2.INF
	spot = main.paths.open_spot(spot)
	_flee[w] = [spot, t + 1.5]
	return spot


func _falling(p: Vector2, pad: float) -> bool:
	for f in feats:
		if f["kind"] == "rockfall" and f["state"] == "warn" and _rect(f["rect"]).grow(pad).has_point(p):
			return true
		if f["kind"] == "structure" and f["state"] == "warn":
			var z: Rect2 = _fall_zone(f)
			if Rect2(z.position.x * _s(), z.position.y, z.size.x * _s(), z.size.y).grow(pad).has_point(p):
				return true
	return false


func _danger(p: Vector2, r: float) -> bool:
	return burning_at(p) or _flooding(p, r) or _closing(p, r) or _flaring(p, r) or _barrage_at(p, r) or _falling(p, r) or _on_live_track(p, r) != Vector2.ZERO


func _out_of_fire(p: Vector2) -> Vector2:
	var c: float = TD.K["grass"]["cell"]
	var best := Vector2.INF
	var best_d := INF
	for ring in range(1, 6):
		for i in range(-ring, ring + 1):
			for j in range(-ring, ring + 1):
				if maxi(absi(i), absi(j)) != ring:
					continue
				var q: Vector2 = _centre(_cell(p) + Vector2i(i, j))
				if burning_at(q) or not main.paths.troop_can_stand(q):
					continue
				if q.distance_to(p) < best_d:
					best_d = q.distance_to(p)
					best = q
		if best != Vector2.INF:
			return best
	return p + Vector2(0, c * 4.0)


func _step_out(p: Vector2, r: float) -> Vector2:
	for step in [40.0, 70.0, 100.0, 140.0]:
		for a in 12:
			var q: Vector2 = p + Vector2.from_angle(a * TAU / 12.0 + PI * 0.5) * step
			if q.y < main.DEPLOY_TOP or q.y > main.CASTLE_Y - r or q.x < r or q.x > main.FIELD_W - r:
				continue
			if not _danger(q, r) and main.paths.troop_can_stand(q):
				return q
	return Vector2.INF


# --- Looks ---------------------------------------------------------------------------------

func _draw() -> void:
	if not active():
		return
	var px := Sprites.white()
	# Dry grass and its fire.
	var c: float = TD.K["grass"]["cell"]
	for cell: Vector2i in grass:
		var at := _centre(cell)
		var f = fire.get(cell)
		var s: String = f["s"] if f != null else ""
		match s:
			"":
				draw_texture_rect(px, Rect2(at - Vector2(c, c) * 0.5, Vector2(c, c)), false, Color(0.85, 0.72, 0.3, 0.16))
				var h := (cell.x * 7 + cell.y * 13) % 5
				for i in 3:
					var q := at + Vector2(((h + i * 3) % 7 - 3) * 2.2, ((h * 2 + i * 5) % 7 - 3) * 2.0)
					draw_texture_rect(px, Rect2(q, Vector2(2, 4)), false, Color(0.78, 0.66, 0.32, 0.75))
			"warn":
				draw_texture_rect(px, Rect2(at - Vector2(c, c) * 0.5, Vector2(c, c)), false, Color(0.9, 0.45, 0.1, 0.15 + 0.1 * sin(t * 12.0 + cell.x)))
				for i in 2:
					var q := at + Vector2(((cell.x * 5 + i * 7 + int(t * 8.0)) % 9 - 4) * 2.0, ((cell.y * 3 + i * 5) % 7 - 3) * 2.0)
					draw_texture_rect(px, Rect2(q, Vector2(2, 2)), false, Color(1.0, 0.55, 0.15, 0.9))
			"burn":
				draw_texture_rect(px, Rect2(at - Vector2(c, c) * 0.5, Vector2(c, c)), false, Color(0.25, 0.1, 0.05, 0.45))
				for i in 3:
					var fl := int(t * 10.0 + cell.x * 3 + cell.y * 5 + i * 4) % 6
					var q := at + Vector2((i - 1) * 6.0, 4.0)
					draw_texture_rect(px, Rect2(q + Vector2(-2, -6 - fl), Vector2(4, 6 + fl)), false, Color(1.0, 0.45, 0.1, 0.9))
					draw_texture_rect(px, Rect2(q + Vector2(-1, -3 - fl * 0.5), Vector2(2, 3 + fl * 0.5)), false, Color(1.0, 0.85, 0.35, 0.95))
			"ash":
				draw_texture_rect(px, Rect2(at - Vector2(c, c) * 0.5, Vector2(c, c)), false, Color(0.15, 0.13, 0.12, 0.45))
			"wet":
				draw_texture_rect(px, Rect2(at - Vector2(c, c) * 0.5, Vector2(c, c)), false, Color(0.55, 0.75, 0.9, 0.25))
	for f in feats:
		match f["kind"]:
			"brazier":
				_draw_brazier(f)
			"boulders":
				if f["state"] == "up":
					_draw_rocks(_rect(f["rect"]), 1.0 - clampf(float(f["hp"]) / float(f["k"]["hp"]), 0.0, 1.0))
					if float(f["fuse"]) >= 0.0:
						var k := 1.0 - float(f["fuse"]) / float(f["k"]["fuse"])
						_ring(_rect(f["rect"]).get_center(), float(f["k"]["blast_r"]), Color(1.0, 0.4, 0.2), k)
			"rockfall":
				var r := _rect(f["rect"])
				if f["state"] == "warn":
					var k := 1.0 - float(f["t"]) / float(f["k"]["warn"])
					draw_texture_rect(px, r, false, Color(0.1, 0.08, 0.06, 0.15 + 0.35 * k))
					for i in 6:
						var q := Vector2(r.position.x + fmod(i * 23.0 + t * 7.0, r.size.x), r.position.y - 60.0 * (1.0 - k) + fmod(i * 17.0 + t * 90.0, 40.0))
						draw_texture_rect(px, Rect2(q, Vector2(3, 3)), false, Color(0.55, 0.5, 0.45, 0.9))
					_outline(r, Color(1.0, 0.5, 0.2, 0.9))
				elif f["state"] == "down":
					_draw_rocks(r, 0.0)
			"thicket":
				_draw_thicket(_rect(f["rect"]))
			"sacred":
				_draw_sacred(f)
			"track":
				_draw_track(f)
			"deposit":
				_draw_deposit(f)
			"floodgate":
				_draw_flood(f)
			"ledge":
				var r := _rect(f["rect"])
				draw_line(r.position, Vector2(r.end.x, r.position.y), Color(0.95, 0.9, 0.75, 0.6), 2.0)
				for i in int(r.size.x / 24.0):
					draw_texture_rect(px, Rect2(Vector2(r.position.x + 12.0 + i * 24.0, r.position.y + 4.0), Vector2(6, 2)), false, Color(0.9, 0.85, 0.7, 0.45))
			"drawbridge":
				_draw_drawbridge(f)
			"gate":
				_draw_gate(f)
			"rift":
				_draw_rift(f)
			"unstable":
				_draw_unstable(f)
			"surge":
				if f["state"] == "on":
					for i in 24:
						var q := Vector2(fmod(i * 97.0 + t * 30.0, float(main.FIELD_W)), fmod(i * 61.0 + t * 45.0, float(main.CASTLE_Y)))
						draw_texture_rect(px, Rect2(q, Vector2(2, 2)), false, Color(0.85, 0.6, 1.0, 0.7))
			"null":
				var at := _p(f["at"])
				_ellipse(at, float(f["r"]), Color(0.3, 0.3, 0.33, 0.35))
				_ellipse_ring(at, float(f["r"]), Color(0.55, 0.55, 0.6, 0.7))
				for i in 5:
					var a := i * TAU / 5.0 + 0.4
					draw_line(at + Vector2.from_angle(a) * 10.0 * Vector2(1, 0.6), at + Vector2.from_angle(a) * float(f["r"]) * 0.8 * Vector2(1, 0.6), Color(0.2, 0.2, 0.22, 0.6), 1.5)
			"structure":
				_draw_structure(f)
			"corrupt":
				var at := _p(f["at"])
				_ellipse(at, float(f["r"]), Color(0.2, 0.05, 0.25, 0.35))
				_ellipse_ring(at, float(f["r"]), Color(0.5, 0.2, 0.6, 0.6))
				for i in 4:
					var h := fmod(t * 14.0 + i * 9.0, 24.0)
					var q := at + Vector2((i - 1.5) * float(f["r"]) * 0.4, -h)
					draw_texture_rect(px, Rect2(q, Vector2(3, 3)), false, Color(0.6, 0.3, 0.75, 0.7 * (1.0 - h / 24.0)))
			"barrage":
				if f["state"] == "warn":
					var k := 1.0 - float(f["t"]) / float(f["k"]["warn"])
					_ring(f["at"], float(f["k"]["radius"]), Color(1.0, 0.4, 0.2), k)


func _ellipse(at: Vector2, r: float, col: Color) -> void:
	draw_set_transform(at, 0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, r, col)
	draw_set_transform(Vector2.ZERO)


func _ellipse_ring(at: Vector2, r: float, col: Color, wid := 2.0) -> void:
	draw_set_transform(at, 0, Vector2(1.0, 0.6))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, col, wid)
	draw_set_transform(Vector2.ZERO)


## A warning ring, filling in as it comes (k 0..1).
func _ring(at: Vector2, r: float, col: Color, k: float) -> void:
	_ellipse(at, r, Color(col, 0.1 + 0.15 * k))
	_ellipse(at, r * clampf(k, 0.0, 1.0), Color(col, 0.2))
	_ellipse_ring(at, r, Color(col, 0.9), 2.5)


func _outline(r: Rect2, col: Color) -> void:
	draw_rect(r, col, false, 2.0)


## A heap of boulders filling r: round stones, back row first, lit from above.
func _draw_rocks(r: Rect2, cracked: float) -> void:
	var n := maxi(3, int(r.size.x / 20.0))
	for row in 2:
		for i in n:
			var rad := r.size.y * (0.3 if row == 0 else 0.36) + float((i * 7 + row * 3) % 4)
			var c := Vector2(r.position.x + (i + 0.5 + row * 0.35) * r.size.x / (n + row * 0.35), r.position.y + r.size.y * (0.35 + row * 0.35))
			c.x = clampf(c.x, r.position.x + rad * 0.6, r.end.x - rad * 0.6)
			draw_circle(c, rad + 1.5, OUTLINE)
			draw_circle(c, rad, Color(0.52, 0.5, 0.49) if (i + row) % 2 == 0 else Color(0.45, 0.43, 0.42))
			draw_circle(c + Vector2(-rad * 0.25, -rad * 0.3), rad * 0.45, Color(0.64, 0.62, 0.6))
			draw_circle(c + Vector2(rad * 0.2, rad * 0.35), rad * 0.4, Color(0.38, 0.36, 0.36))
			if cracked > 0.2:
				draw_line(c + Vector2(-rad * 0.4, -rad * 0.5), c + Vector2(rad * 0.1, rad * 0.4), OUTLINE, 1.0)


func _draw_brazier(f: Dictionary) -> void:
	var px := Sprites.white()
	var at := _p(f["at"])
	draw_texture_rect(px, Rect2(at + Vector2(-2, -18), Vector2(4, 18)), false, Color(0.3, 0.25, 0.2))
	draw_texture_rect(px, Rect2(at + Vector2(-9, -24), Vector2(18, 7)), false, OUTLINE)
	draw_texture_rect(px, Rect2(at + Vector2(-8, -23), Vector2(16, 5)), false, Color(0.45, 0.35, 0.25))
	var ready: bool = int(f["used"]) != main.wave
	var fl := int(t * 9.0) % 4
	var col := Color(1.0, 0.55, 0.15) if ready else Color(0.5, 0.45, 0.4)
	draw_texture_rect(px, Rect2(at + Vector2(-5, -32 - fl), Vector2(10, 9 + fl)), false, col)
	if ready:
		draw_texture_rect(px, Rect2(at + Vector2(-2, -29 - fl), Vector2(4, 5)), false, Color(1.0, 0.9, 0.4))


func _draw_thicket(r: Rect2) -> void:
	var px := Sprites.white()
	draw_texture_rect(px, r, false, Color(0.08, 0.2, 0.08, 0.28))
	var n := int(r.size.x / 14.0)
	var m := int(r.size.y / 14.0)
	for i in n:
		for j in m:
			var h := (i * 11 + j * 7) % 5
			var q := Vector2(r.position.x + i * 14.0 + h, r.position.y + j * 14.0 + (h * 3) % 6)
			draw_texture_rect(px, Rect2(q, Vector2(8, 6)), false, Color(0.12, 0.32, 0.12, 0.75) if h % 2 == 0 else Color(0.18, 0.4, 0.15, 0.7))
			if h == 0:
				draw_texture_rect(px, Rect2(q + Vector2(2, -2), Vector2(3, 3)), false, Color(0.3, 0.55, 0.25, 0.8))


func _draw_sacred(f: Dictionary) -> void:
	var px := Sprites.white()
	var at := _p(f["at"])
	var r: float = f["r"]
	var bad: bool = float(f["bad"]) > 0.0
	if bad:
		_ellipse(at, r, Color(0.2, 0.05, 0.25, 0.3))
		_ellipse_ring(at, r, Color(0.5, 0.2, 0.6, 0.8))
		if float(f["clean"]) > 0.0:
			draw_set_transform(at, 0, Vector2(1.0, 0.6))
			draw_arc(Vector2.ZERO, r + 4.0, -PI * 0.5, -PI * 0.5 + TAU * float(f["clean"]) / 100.0, 40, Color(1.0, 0.95, 0.6, 0.9), 2.0)
			draw_set_transform(Vector2.ZERO)
	else:
		_ellipse(at, r, Color(1.0, 0.95, 0.6, 0.12))
		_ellipse_ring(at, r, Color(1.0, 0.9, 0.5, 0.6))
		if float(f["foul"]) > 0.0:
			draw_set_transform(at, 0, Vector2(1.0, 0.6))
			draw_arc(Vector2.ZERO, r, -PI * 0.5, -PI * 0.5 + TAU * float(f["foul"]) / 100.0, 40, Color(0.45, 0.15, 0.5, 0.95), 3.0)
			draw_set_transform(Vector2.ZERO)
		for i in 5:
			var h := fmod(t * 10.0 + i * 7.0, 20.0)
			var q := at + Vector2.from_angle(i * 1.3) * r * 0.6 * Vector2(1, 0.6) + Vector2(0, -h)
			draw_texture_rect(px, Rect2(q, Vector2(2, 2)), false, Color(1.0, 0.95, 0.6, 0.8 * (1.0 - h / 20.0)))


func _draw_track(f: Dictionary) -> void:
	var px := Sprites.white()
	var a := _p(f["from"])
	var b := _p(f["to"])
	var dir := a.direction_to(b)
	var side := dir.orthogonal()
	var glow: bool = f["state"] == "warn" and int(t * 8.0) % 2 == 0
	var rail := Color(1.0, 0.8, 0.3) if glow else Color(0.45, 0.42, 0.4)
	var n := int(a.distance_to(b) / 12.0)
	for i in n + 1:
		var q := a + dir * i * 12.0
		draw_line(q - side * 9.0, q + side * 9.0, Color(0.35, 0.25, 0.15), 3.0)
	draw_line(a - side * 6.0, b - side * 6.0, rail, 2.0)
	draw_line(a + side * 6.0, b + side * 6.0, rail, 2.0)
	if f["state"] == "run":
		var at := a.lerp(b, clampf(float(f["pos"]) / a.distance_to(b), 0.0, 1.0))
		draw_texture_rect(px, Rect2(at + Vector2(-13, -16), Vector2(26, 16)), false, OUTLINE)
		draw_texture_rect(px, Rect2(at + Vector2(-12, -15), Vector2(24, 12)), false, Color(0.5, 0.38, 0.25))
		draw_texture_rect(px, Rect2(at + Vector2(-10, -18), Vector2(20, 4)), false, Color(0.55, 0.55, 0.6))
		draw_texture_rect(px, Rect2(at + Vector2(-9, -3), Vector2(5, 5)), false, OUTLINE)
		draw_texture_rect(px, Rect2(at + Vector2(4, -3), Vector2(5, 5)), false, OUTLINE)
	# The lever.
	var l := _p(f["lever"])
	var ready: bool = float(f["lever_cd"]) <= 0.0 and f["state"] == ""
	draw_texture_rect(px, Rect2(l + Vector2(-6, -4), Vector2(12, 5)), false, Color(0.35, 0.3, 0.25))
	var tip := l + Vector2(6 if ready else -6, -18)
	draw_line(l + Vector2(0, -2), tip, OUTLINE, 3.0)
	draw_texture_rect(px, Rect2(tip - Vector2(3, 3), Vector2(6, 6)), false, Color(0.9, 0.3, 0.2) if ready else Color(0.5, 0.45, 0.4))


func _draw_deposit(f: Dictionary) -> void:
	var px := Sprites.white()
	var at := _p(f["at"])
	match f["state"]:
		"", "fuse":
			for i in 3:
				var q := at + Vector2((i - 1) * 10.0, (i % 2) * 4.0)
				draw_texture_rect(px, Rect2(q + Vector2(-5, -12), Vector2(10, 12)), false, OUTLINE)
				draw_texture_rect(px, Rect2(q + Vector2(-4, -11), Vector2(8, 10)), false, Color(0.5, 0.32, 0.2))
				draw_texture_rect(px, Rect2(q + Vector2(-4, -8), Vector2(8, 2)), false, Color(0.3, 0.3, 0.32))
			draw_texture_rect(px, Rect2(at + Vector2(-2, -9), Vector2(4, 4)), false, Color(0.9, 0.2, 0.15))
			if f["state"] == "fuse":
				var k := 1.0 - float(f["t"]) / float(f["k"]["fuse"])
				_ring(at, float(f["k"]["radius"]), Color(1.0, 0.4, 0.2), k)
				if int(t * 16.0) % 2 == 0:
					draw_texture_rect(px, Rect2(at + Vector2(randf_range(-6, 6), -18), Vector2(3, 3)), false, Color(1.0, 0.9, 0.4))
		"rubble":
			var r: float = f["k"]["rubble"]
			_draw_rocks(Rect2(at - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2)), 0.5)
		"spent":
			_ellipse(at, 18.0, Color(0.1, 0.08, 0.06, 0.5))


func _draw_flood(f: Dictionary) -> void:
	var px := Sprites.white()
	var r := _rect(f["rect"])
	match f["state"]:
		"warn":
			var k := 1.0 - float(f["t"]) / float(f["k"]["warn"])
			draw_texture_rect(px, r, false, Color(0.3, 0.55, 0.9, 0.2 + 0.35 * k))
			_outline(r, Color(0.6, 0.85, 1.0, 0.9))
		"flood":
			draw_texture_rect(px, r, false, Color(0.2, 0.45, 0.8, 0.75))
			for i in 5:
				var y := r.position.y + fmod(i * 17.0 + t * 20.0, r.size.y)
				draw_line(Vector2(r.position.x + 4, y), Vector2(r.end.x - 4, y), Color(0.7, 0.85, 1.0, 0.5), 1.0)
	var l := _p(f["lever"])
	var ready: bool = f["state"] == "" and float(f["cd"]) <= 0.0
	draw_texture_rect(px, Rect2(l + Vector2(-10, -14), Vector2(20, 14)), false, OUTLINE)
	draw_texture_rect(px, Rect2(l + Vector2(-9, -13), Vector2(18, 12)), false, Color(0.45, 0.4, 0.35))
	draw_arc(l + Vector2(0, -7), 5.0, 0.0, TAU, 12, Color(0.3, 0.6, 0.95) if ready else Color(0.5, 0.5, 0.5), 2.0)


func _draw_drawbridge(f: Dictionary) -> void:
	var px := Sprites.white()
	var r := _rect(f["rect"])
	var up := 0.0
	match f["state"]:
		"shut":
			up = 1.0
		"moving":
			var k := 1.0 - float(f["t"]) / float(f["k"]["swing"])
			up = k if f["to"] == "shut" else 1.0 - k
	if up > 0.0:
		# The span lifted: open water under it, the leaf standing up at the far end.
		draw_texture_rect(px, Rect2(r.position.x, r.position.y + r.size.y * 0.15, r.size.x, r.size.y * 0.7), false, Color(0.16, 0.35, 0.62, 0.95 * up))
		for i in 3:
			var y := r.position.y + r.size.y * (0.3 + 0.2 * i)
			var x0 := r.position.x + fmod(t * 14.0 + i * 13.0, 16.0)
			draw_line(Vector2(x0, y), Vector2(x0 + 10.0, y), Color(0.6, 0.8, 1.0, 0.7 * up), 1.0)
		var leaf := r.size.y * 0.6 * up
		draw_texture_rect(px, Rect2(r.position.x + 2, r.position.y + r.size.y * 0.2 - leaf * 0.5, r.size.x - 4, 6), false, OUTLINE)
		draw_texture_rect(px, Rect2(r.position.x + 3, r.position.y + r.size.y * 0.2 - leaf * 0.5 + 1, r.size.x - 6, 4), false, Color(0.5, 0.36, 0.22))
		if f["state"] == "moving" and f["to"] == "shut":
			_outline(r, Color(1.0, 0.6, 0.25, 0.9))
	for x in [r.position.x - 2.0, r.end.x - 4.0]:
		draw_line(Vector2(x + 3, r.position.y), Vector2(x + 3, r.position.y + r.size.y * 0.2 - r.size.y * 0.3 * up), Color(0.3, 0.3, 0.32), 1.0)
	_draw_winch(_p(f["winch"]), up > 0.5)


func _draw_gate(f: Dictionary) -> void:
	var r := _rect(f["rect"])
	var shut := 0.0
	match f["state"]:
		"shut":
			shut = 1.0
		"moving":
			var k := 1.0 - float(f["t"]) / float(f["k"]["swing"])
			shut = k if f["to"] == "shut" else 1.0 - k
	var px := Sprites.white()
	for x in [r.position.x, r.end.x - 6.0]:
		draw_texture_rect(px, Rect2(Vector2(x, r.position.y - 16), Vector2(6, r.size.y + 16)), false, Color(0.45, 0.42, 0.4))
	if shut > 0.0:
		var h := (r.size.y + 14.0) * shut
		for i in int(r.size.x / 8.0):
			draw_line(Vector2(r.position.x + 6 + i * 8.0, r.position.y - 14), Vector2(r.position.x + 6 + i * 8.0, r.position.y - 14 + h), Color(0.25, 0.25, 0.28), 2.0)
		draw_line(Vector2(r.position.x, r.position.y - 14 + h * 0.5), Vector2(r.end.x, r.position.y - 14 + h * 0.5), Color(0.25, 0.25, 0.28), 2.0)
		if f["state"] == "moving" and f["to"] == "shut":
			_outline(r.grow(4), Color(1.0, 0.6, 0.25, 0.9))
	_draw_winch(_p(f["winch"]), shut > 0.5)


func _draw_winch(at: Vector2, on: bool) -> void:
	var px := Sprites.white()
	draw_texture_rect(px, Rect2(at + Vector2(-9, -12), Vector2(18, 12)), false, OUTLINE)
	draw_texture_rect(px, Rect2(at + Vector2(-8, -11), Vector2(16, 10)), false, Color(0.5, 0.38, 0.25))
	var a := t * 3.0 if on else 0.0
	draw_line(at + Vector2(0, -6), at + Vector2(0, -6) + Vector2.from_angle(a) * 7.0, Color(0.8, 0.75, 0.6), 2.0)
	draw_line(at + Vector2(0, -6), at + Vector2(0, -6) + Vector2.from_angle(a + PI * 0.5) * 7.0, Color(0.8, 0.75, 0.6), 2.0)


func _draw_rift(f: Dictionary) -> void:
	if f["state"] == "":
		return
	var r: float = f["k"]["radius"]
	var open: bool = f["state"] == "open"
	var k := 1.0 if open else 1.0 - float(f["t"]) / float(f["k"]["warn"])
	for at in [_p(f["a"]), _p(f["b"])]:
		_ellipse(at, r * 1.3, Color(0.05, 0.0, 0.1, 0.5 * k))
		_ellipse(at, r * k, Color(0.4, 0.15, 0.6, 0.85 if open else 0.45))
		_ellipse_ring(at, r, Color(0.95, 0.7, 1.0, 0.5 + 0.5 * k), 2.5)
		for i in 6:
			var a := t * (3.0 if open else 1.5) + i * TAU / 6.0
			var tip: Vector2 = at + Vector2.from_angle(a) * r * k * Vector2(1, 0.6)
			draw_line(at, tip, Color(1.0, 0.85, 1.0, 0.85), 1.5)
			draw_texture_rect(Sprites.white(), Rect2(tip - Vector2(1, 1), Vector2(3, 3)), false, Color(1, 1, 1, 0.9))


func _draw_unstable(f: Dictionary) -> void:
	var spots: Array = f["spots"]
	for idx in spots.size():
		var s: Array = spots[idx]
		var at := _p(s)
		var r := float(s[2])
		var lit: bool = f["state"] == "warn" and idx == int(f["n"]) % spots.size()
		if lit:
			var k := 1.0 - float(f["t"]) / float(f["k"]["warn"])
			_ring(at, r, Color(0.85, 0.5, 1.0), k)
		else:
			_ellipse_ring(at, r, Color(0.6, 0.45, 0.8, 0.35), 1.5)
		for i in 4:
			var a := i * 1.6 + idx
			var q := at + Vector2.from_angle(a) * r * 0.5 * Vector2(1, 0.6)
			draw_line(q, q + Vector2.from_angle(a + 0.8) * 8.0, Color(0.75, 0.55, 1.0, 0.8 if lit else 0.35), 1.0)


func _draw_structure(f: Dictionary) -> void:
	var px := Sprites.white()
	var r := _rect(f["rect"])
	match f["state"]:
		"up", "warn":
			var shake := Vector2(randf_range(-1.5, 1.5), 0) if f["state"] == "warn" else Vector2.ZERO
			var top := Rect2(r.position + shake - Vector2(0, 30), Vector2(r.size.x, r.size.y + 30))
			draw_texture_rect(px, top.grow(1), false, OUTLINE)
			draw_texture_rect(px, top, false, Color(0.55, 0.5, 0.47))
			for i in int(top.size.x / 8.0):
				if i % 2 == 0:
					draw_texture_rect(px, Rect2(top.position + Vector2(i * 8.0, -5), Vector2(6, 5)), false, Color(0.55, 0.5, 0.47))
			for j in int(top.size.y / 10.0):
				draw_line(top.position + Vector2(0, j * 10.0), top.position + Vector2(top.size.x, j * 10.0), Color(0.42, 0.38, 0.36), 1.0)
			draw_texture_rect(px, Rect2(top.get_center() + Vector2(-4, -8), Vector2(8, 12)), false, Color(0.12, 0.1, 0.1))
			var dmg := 1.0 - clampf(float(f["hp"]) / float(f["k"]["hp"]), 0.0, 1.0)
			if dmg > 0.3:
				draw_line(top.position + Vector2(top.size.x * 0.2, 6), top.position + Vector2(top.size.x * 0.6, top.size.y * 0.6), OUTLINE, 1.5)
			if dmg > 0.6:
				draw_line(top.position + Vector2(top.size.x * 0.8, 10), top.position + Vector2(top.size.x * 0.4, top.size.y * 0.8), OUTLINE, 1.5)
			if f["state"] == "warn":
				var z: Rect2 = _fall_zone(f)
				var fz := Rect2(z.position.x * _s(), z.position.y, z.size.x * _s(), z.size.y)
				var k := 1.0 - float(f["t"]) / float(f["k"]["warn"])
				draw_texture_rect(px, fz, false, Color(1.0, 0.4, 0.2, 0.1 + 0.2 * k))
				_outline(fz, Color(1.0, 0.45, 0.2, 0.9))
		"fallen":
			var z: Rect2 = _fall_zone(f)
			_draw_rocks(Rect2(z.position.x * _s(), z.position.y, z.size.x * _s(), z.size.y), 0.5)
