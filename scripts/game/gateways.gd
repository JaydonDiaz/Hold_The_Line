extends RefCounted
## Runic Gateways: two gateways link (each to the nearest one free), and troops ordered
## Through Gateway walk to the nearest linked one, queue, cross (out of the fight while they
## do: nothing can strike them, nothing they can strike) and step out beside the other,
## their post moved there (orders and upgrades kept). Upgrades (w.ext, from troops_data):
##   prep (seconds a crossing takes), lanes (crossing at once), gap (seconds between
##   departures), arrive_ward [share of health as a ward, seconds], transit_heal (share of
##   health mended, once in 30 s a troop), repel / displace / fracture (pushing the horde back
##   from the gateway: bosses don't budge, big foes only so far, as any knockback),
##   repair (health a second, out of the fight), eternal (holds at 1 health once a minute).
## Safety rules: nobody crosses back within REENTRY seconds (no loop); a troop always steps
## out on open ground it can stand on and reach, inside the deployment area (no trapping,
## no getting anywhere the field doesn't allow); foes are only ever pushed back, never past
## anything; a gateway broken, sold or unlinked mid-crossing lets its troops out where they
## went in. Part of the game controller: nothing here runs without a gateway on the field.

var main
var _list: Array = []          # the working gateways
var _link := {}                # gateway id -> the gateway it's linked to
var _going := {}               # troop id -> the gateway it's walking to
var _queue := {}               # gateway id -> troops waiting there, first come first served
var _crossing: Array = []      # {w, from, to, left}
var _depart_t := {}            # gateway id -> seconds before the next can set off
var _reentry := {}             # troop id -> seconds before it may cross again
var _healed := {}              # troop id -> seconds before a crossing mends it again
var _push_t := {}              # gateway id -> seconds to its next displace (Tier III)
var _repel_t := {}             # gateway id -> seconds to its next repel (Tier II): each keeps its own beat
var _held_t := {}              # gateway id -> seconds before Eternal Gate holds again
var _quiet := {}               # gateway id -> seconds since it was last struck
const REENTRY := 5.0
const REACH := 46.0            # a troop this close to its gateway joins the queue
const STEP_OUT := 44.0         # ...and steps out this far below the other
const HEAL_AGAIN := 30.0
const HOLD_AGAIN := 60.0


func _init(m) -> void:
	main = m


func all() -> Array:
	return _list


func linked(g):
	var o = _link.get(g.get_instance_id())
	return o if o != null and is_instance_valid(o) and _list.has(o) else null


## Links gateway a to b (each unlinked from whatever it was linked to before).
func link(a, b) -> void:
	if a == b:
		return
	for g in [a, b]:
		var old = _link.get(g.get_instance_id())
		if old != null and is_instance_valid(old):
			_link.erase(old.get_instance_id())
		_link.erase(g.get_instance_id())
	_link[a.get_instance_id()] = b
	_link[b.get_instance_id()] = a
	main.events.emit("gateway_link", {"a": a, "b": b})


func _working() -> Array:
	return main.battlefield.get_warriors().filter(func(w): return w.kind == "gateway" and w.is_active() and w.build_left <= 0.0)


## Each working gateway with no link takes the nearest other one that has none.
func _auto_link() -> void:
	for id in _link.keys():
		var o = _link[id]
		if o == null or not is_instance_valid(o) or not _list.has(o) or instance_from_id(id) == null or not _list.has(instance_from_id(id)):
			_link.erase(id)
	for g in _list:
		if _link.has(g.get_instance_id()):
			continue
		var best = null
		for o in _list:
			if o != g and not _link.has(o.get_instance_id()) and (best == null or g.position.distance_to(o.position) < g.position.distance_to(best.position)):
				best = o
		if best != null:
			link(g, best)


## Through Gateway: each of `units` walks to the nearest linked gateway and crosses.
## Returns how many set off.
func send(units: Array) -> int:
	var n := 0
	for w in units:
		if not is_instance_valid(w) or w.is_emplacement() or w.wall_guard or w.kind == "barricade" or w.in_transit:
			continue
		var best = null
		for g in _list:
			if linked(g) != null and (best == null or w.position.distance_to(g.position) < w.position.distance_to(best.position)):
				best = g
		if best == null:
			continue
		_going[w.get_instance_id()] = best
		w.reserve = false
		w.focus = null
		w.answering = null
		w.order_to(main.paths.open_spot(best.position + Vector2(0, 30)))
		n += 1
	if n > 0:
		main.effects.spawn_text(units[0].position + Vector2(0, -50), "To the gateway!", Color(0.75, 0.6, 1.0))
	elif not units.is_empty():
		main.hud.show_message("No linked Runic Gateways")
	return n


## Whether troop w is on its way to, waiting at or crossing a gateway.
func busy(w) -> bool:
	var id: int = w.get_instance_id()
	if _going.has(id) or w.in_transit:
		return true
	for q in _queue.values():
		if q.has(w):
			return true
	return false


var _scan_t := 0.0


func tick(delta: float) -> void:
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.2   # (who's a working gateway: looked over five times a second, not every frame)
		_list = _working()
	else:
		_list = _list.filter(func(g): return is_instance_valid(g) and g.is_active())
	if _list.is_empty() and _crossing.is_empty() and _going.is_empty():
		_queue.clear()
		return
	_auto_link()
	for d in [_reentry, _healed, _held_t]:
		for k in d.keys():
			d[k] -= delta
			if d[k] <= 0.0:
				d.erase(k)
	_walkers()
	for g in _list:
		_depart(g, delta)
		_mend(g, delta)
		if main.hiring.fighting():
			_push(g, delta)
	_cross(delta)


func _walkers() -> void:
	for id in _going.keys():
		var g = _going[id]
		var w = instance_from_id(id)
		if w == null or not is_instance_valid(w) or not w.is_active() or g == null or not is_instance_valid(g) or not _list.has(g) or linked(g) == null:
			_going.erase(id)
			continue
		if w.post.distance_to(g.position) > 90.0:
			_going.erase(id)   # (sent somewhere else meanwhile)
			continue
		if w.position.distance_to(g.position) <= REACH and not _reentry.has(id):
			_going.erase(id)
			var q: Array = _queue.get(g.get_instance_id(), [])
			q.append(w)
			_queue[g.get_instance_id()] = q


func _depart(g, delta: float) -> void:
	var gid: int = g.get_instance_id()
	_depart_t[gid] = maxf(float(_depart_t.get(gid, 0.0)) - delta, 0.0)
	var q: Array = _queue.get(gid, [])
	q = q.filter(func(w): return is_instance_valid(w) and w.is_active() and not w.in_transit and w.position.distance_to(g.position) <= REACH * 2.0)
	_queue[gid] = q
	var to = linked(g)
	if q.is_empty() or to == null or _depart_t[gid] > 0.0:
		return
	var lanes: int = int(g.ext.get("lanes", 1))
	if _crossing.filter(func(c): return c["from"] == g).size() >= lanes:
		return
	var w = q.pop_front()
	w.in_transit = true
	w.visible = false
	w.target = null
	w.engaged = null
	_crossing.append({"w": w, "from": g, "to": to, "left": float(g.ext.get("prep", 1.6))})
	_depart_t[gid] = float(g.ext.get("gap", 1.2))
	main.effects.spawn_burst(g.position, 22.0, Color(0.7, 0.5, 1.0))
	main.effects.sfx("place", 0.7)


func _cross(delta: float) -> void:
	var still: Array = []
	for c in _crossing:
		var w = c["w"]
		if not is_instance_valid(w) or w.is_queued_for_deletion():
			continue
		var from = c["from"]
		var to = c["to"]
		var from_ok: bool = is_instance_valid(from) and _list.has(from)
		var to_ok: bool = is_instance_valid(to) and _list.has(to) and from_ok and linked(from) == to
		if not to_ok:
			_emerge(w, from.position if from_ok else w.position, null)   # (cut off: back out where it went in)
			continue
		if g_shaken(from):
			still.append(c)   # (a blow on the arch holds the crossing up: Stable Connection stops that)
			continue
		c["left"] -= delta
		if c["left"] > 0.0:
			still.append(c)
			continue
		_emerge(w, to.position, to)
	_crossing = still


## Out of a crossing near `at` (a gateway's foot): on open ground inside the deployment area.
func _emerge(w, at: Vector2, gate) -> void:
	var lane: int = _crossing.filter(func(c): return c["to"] == gate).size() if gate != null else 0
	var spot: Vector2 = main.paths.open_spot(main.hiring._clamp_post(at + Vector2((lane % 3 - 1) * 30.0, STEP_OUT)))
	w.in_transit = false
	w.visible = true
	w.position = spot
	w.set_post(spot)
	w.ordered = false
	var id: int = w.get_instance_id()
	_reentry[id] = REENTRY
	main.effects.spawn_burst(spot, 22.0, Color(0.7, 0.5, 1.0))
	if gate == null:
		return
	var ward = gate.ext.get("arrive_ward")
	if ward != null:
		w.shield_hp = maxf(w.shield_hp, w.max_hp * float(ward[0]))
		w.shield_left = maxf(w.shield_left, float(ward[1]))
	var heal: float = float(gate.ext.get("transit_heal", 0.0))
	if heal > 0.0 and not _healed.has(id) and w.hp < w.max_hp:
		_healed[id] = HEAL_AGAIN   # (once in a while: crossing back and forth mends nobody)
		if main.interactions.has(gate, "field_ambulance") and w.hp < w.max_hp * 0.35:
			heal += 0.15   # (Field Ambulance: the badly hurt, more)
		w.hp = minf(w.max_hp, w.hp + w.max_hp * heal)
		main.effects.spawn_text(spot + Vector2(0, -30), "Mended", Color(0.6, 1.0, 0.6))
	if heal > 0.0 and (w.goo_timer > 0.0 or w.hex_left > 0.0):
		w.goo_timer = 0.0   # (Restorative Transit cleanses too)
		w.hex_left = 0.0
		w.buff_timer = 0.0
	main.interactions.fire(gate, "cross", null, {"troop": w, "at": spot})
	main.events.emit("gateway_cross", {"troop": w, "gate": gate})


## Reality Fracture: a rift where the foes near it stand thickest.
func _fracture(g, fr: Dictionary, foes: Array) -> void:
	var best: Vector2 = foes[0].position
	var most := -1
	for e in foes:
		var n := 0
		for o in foes:
			if o.position.distance_to(e.position) <= float(fr["radius"]):
				n += 1
		if n > most:
			most = n
			best = e.position
	main.credit_by = g.credit_unit()
	for e in main.interactions.foes_in(best, float(fr["radius"]), false, true):
		if not e.boss:
			e.apply_stun(float(fr["stun"]))
		e.take_damage(float(fr["damage"]), true, "magic")
	main.credit_by = null
	main.effects.spawn_burst(best, float(fr["radius"]), Color(0.7, 0.45, 1.0))


## Stabilization: mends itself out of the fight.
func _mend(g, delta: float) -> void:
	var gid: int = g.get_instance_id()
	_quiet[gid] = float(_quiet.get(gid, 99.0)) + delta
	var r: float = float(g.ext.get("repair", 0.0))
	if r > 0.0 and _quiet[gid] > 3.0 and g.hp < g.max_hp:
		g.hp = minf(g.max_hp, g.hp + r * delta)


func g_shaken(g) -> bool:
	return not g.ext.get("steady", false) and float(_quiet.get(g.get_instance_id(), 99.0)) < 0.25


func struck(g) -> void:
	_quiet[g.get_instance_id()] = 0.0


## Eternal Gate: a blow that would break it leaves it at 1 health instead, once a minute.
## Returns true if it held.
func hold(g) -> bool:
	if not g.ext.get("eternal", false) or _held_t.has(g.get_instance_id()):
		return false
	_held_t[g.get_instance_id()] = HOLD_AGAIN
	g.hp = 1.0
	main.effects.spawn_text(g.position + Vector2(0, -60), "The gate holds!", Color(0.8, 0.65, 1.0))
	main.effects.spawn_burst(g.position, 34.0, Color(0.8, 0.6, 1.0))
	return true


## Anchored Rift: the big ones (not bosses) go the full distance.
func _anchored(g, e) -> float:
	if e.knock_mult > 0.0 and e.knock_mult < 1.0 and main.interactions.has(g, "anchored_rift"):
		return 1.0 / e.knock_mult
	return 1.0


## Displacement: shoves the horde back from the gateway (repel: those close; displace: the
## nearest few, further). Knockback as any: bosses and the big ones barely budge.
func _push(g, delta: float) -> void:
	var rp = g.ext.get("repel")
	var dp = g.ext.get("displace")
	if rp == null and dp == null:
		return
	var gid: int = g.get_instance_id()
	var due_d := false
	var due_r := false
	if dp != null:
		_push_t[gid] = float(_push_t.get(gid, 0.0)) - delta
		due_d = _push_t[gid] <= 0.0
	if rp != null:
		_repel_t[gid] = float(_repel_t.get(gid, 0.0)) - delta
		due_r = _repel_t[gid] <= 0.0
	if not due_d and not due_r:
		return
	var foes: Array = main.interactions.foes_in(g.position, g.attack_range + g.RADIUS, false, true)
	if foes.is_empty():
		if due_d:
			_push_t[gid] = 0.5
		if due_r:
			_repel_t[gid] = 0.5
		return
	if due_d:
		_push_t[gid] = float(dp["every"])
		if g.ext.has("fracture"):
			_fracture(g, g.ext["fracture"], foes)
		foes.sort_custom(func(a, b): return a.position.y > b.position.y)   # (nearest the castle first)
		for e in foes.slice(0, int(dp["count"])):
			if e.boss:
				continue
			var back: Vector2 = -e.heading.normalized() if e.heading.length() > 0.1 else Vector2.UP
			e.apply_knockback(back * float(dp["dist"]) * _anchored(g, e))
			main.effects.spawn_burst(e.position, 18.0, Color(0.7, 0.5, 1.0))
	if due_r:
		_repel_t[gid] = float(rp["every"])
		for e in foes:
			if e.boss:
				continue
			var away: Vector2 = (e.position - g.position).normalized() if e.position != g.position else Vector2.UP
			e.apply_knockback(away * float(rp["push"]) * _anchored(g, e))
			if float(rp.get("slow", 0.0)) > 0.0:
				e.apply_slow(float(rp["slow"]), 2.0)
	main.effects.spawn_burst(g.position, g.attack_range * 0.5, Color(0.75, 0.55, 1.0))
	main.interactions.fire(g, "repel", null, {"at": g.position})
