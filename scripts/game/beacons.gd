extends RefCounted
## Beacon Towers: their light (finding hidden foes, Marking them), their keepers' watch
## (sharper scout reports, early warnings), their signals (faster re-forming, wider
## responses, the Call to Arms) and their sacred flame (cleansing; the rest of it, the
## protection and mending, is an aura like a Medic Bay's: see warrior._update_buffs).
## Two beacons' auras never stack (the strongest counts, as for statues); two Farsight
## beacons don't add up (the sharpest counts). Part of the game controller.
##
## Each beacon's own upgrade effects are in w.ext (interactions.ext_of): reveal, mark,
## dawn, intel, warn, reform, respond, call, cleanse, hallowed.

var main
var _tick_t := 0.0
var _call_t := {}       # beacon id -> seconds before its Call to Arms can go up again
var _cleanse_t := {}    # beacon id -> seconds before its Cleansing Flame burns again
var _warned := {}       # what's been warned of: "kind:wave", "windup:<enemy id>:<key>"
var _list: Array = []   # the working beacons this tick
const SEARING_DPS := 6.0


func _init(m) -> void:
	main = m


## The working beacons (built, standing).
func all() -> Array:
	return _list


func _working() -> Array:
	return main.battlefield.get_warriors().filter(func(w): return w.kind == "beacon" and w.is_active() and w.build_left <= 0.0)


## How far a beacon's light reaches.
static func light(w) -> float:
	return w.attack_range + w.RADIUS


func in_light(w, p: Vector2) -> bool:
	return w.position.distance_to(p) <= light(w)


## The light found at p: the beacons whose light reaches it.
func lights_at(p: Vector2) -> Array:
	return _list.filter(func(w): return is_instance_valid(w) and in_light(w, p))


## Light of the Dawn reaches p: no concealment works there, and troops fight on unhindered
## by blizzards.
func dawn_at(p: Vector2) -> bool:
	for w in _list:
		if is_instance_valid(w) and w.ext.get("dawn", false) and in_light(w, p):
			return true
	return false


## The Eternal Flame shines on p: the horde can't raise the fallen there.
func hallowed(p: Vector2) -> bool:
	for w in _list:
		if is_instance_valid(w) and w.ext.get("hallowed", false) and in_light(w, p):
			return true
	return false


## Rallying Flame: formations with a member posted in its radius re-form this much faster.
func reform_k(members: Array) -> float:
	for w in _list:
		if is_instance_valid(w) and float(w.ext.get("reform", 0.0)) > 0.0:
			for m in members:
				if is_instance_valid(m) and w.covers(m):
					return 1.0 / float(w.ext["reform"])
	return 1.0


## Coordinated Defense: troops posted in its radius intercept and defend from further.
func respond_k(t) -> float:
	for w in _list:
		if is_instance_valid(w) and float(w.ext.get("respond", 0.0)) > 0.0 and w.covers(t):
			return 1.0 + float(w.ext["respond"])
	return 1.0


## Guiding Light: troop t is posted in the light of a beacon with it.
func guides(t) -> bool:
	for w in _list:
		if is_instance_valid(w) and main.interactions.has(w, "guiding_light") and w.covers(t):
			return true
	return false


## The sharpest Farsight: scout report levels it adds (never more than one beacon's worth).
func farsight() -> int:
	var best := 0
	for w in _list:
		if is_instance_valid(w):
			best = maxi(best, int(w.ext.get("intel", 0)))
	return best


func tick(delta: float) -> void:
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	var dt := 0.25 - _tick_t
	_tick_t = 0.25
	_list = _working()
	# Farsight: the scout report reads the sharpest beacon.
	var far := farsight()
	if far > 0:
		main.intel.bonus_sources["beacon"] = far
	else:
		main.intel.bonus_sources.erase("beacon")
	if _list.is_empty() or not main.wave_active:
		return
	var warn := 0
	for w in _list:
		warn = maxi(warn, int(w.ext.get("warn", 0)))
		_light_step(w, dt)
		_signal_step(w, dt)
		_flame_step(w, dt)
	if warn > 0:
		_watch(warn)


## Marks and Searing Light on the foes in its light.
func _light_step(w, dt: float) -> void:
	var mark: float = float(w.ext.get("mark", 0.0))
	var searing: bool = main.interactions.has(w, "searing_light")
	if mark <= 0.0 and not searing:
		return
	var guide: bool = main.interactions.has(w, "guiding_light")
	for e in main.interactions.foes_in(w.position, light(w)):
		if mark > 0.0:
			e.mark = maxf(e.mark if e.mark_t > 0.0 else 0.0, mark)
			e.mark_t = maxf(e.mark_t, 0.5)
			e.mark_guide = e.mark_guide or guide
		if searing and e.concealed:
			main.credit_by = w.credit_unit()
			e.take_damage(SEARING_DPS * dt, false, "magic")
			main.credit_by = null


## Call to Arms: foes in its light, and the signal goes up (every 30s).
func _signal_step(w, dt: float) -> void:
	var call: Dictionary = w.ext.get("call", {})
	var id: int = w.get_instance_id()
	_call_t[id] = maxf(float(_call_t.get(id, 0.0)) - dt, 0.0)
	if call.is_empty() or _call_t[id] > 0.0 or main.interactions.foes_in(w.position, light(w)).is_empty():
		return
	_call_t[id] = float(call["every"])
	var lifted: Array = main.battlefield.get_warriors().filter(func(a): return a != w and a.is_active() and not a.is_emplacement() and w.covers(a))
	for a in lifted:
		a.syn_boost["speed"] = [1.0 + float(call["speed"]), float(call["time"])]
		a.syn_boost["rate"] = [1.0 / (1.0 - float(call["rate"])), float(call["time"])]
		a.syn_boost["guard"] = [1.0 - float(call["defense"]), float(call["time"])]
		a.buff_timer = 0.0
	main.effects.spawn_text(w.position + Vector2(0, -70), "Call to Arms!", Color(1.0, 0.7, 0.35))
	main.effects.spawn_burst(w.position, light(w), Color(1.0, 0.6, 0.3))
	main.effects.sfx("horn")
	main.interactions.fire(w, "call")
	main.events.emit("beacon_call", {"unit": w, "lifted": lifted.size()})


## Cleansing Flame: slime, hexes and frost-shot burned away from allies in its light.
func _flame_step(w, dt: float) -> void:
	var every: float = float(w.ext.get("cleanse", 0.0))
	if every <= 0.0:
		return
	var id: int = w.get_instance_id()
	_cleanse_t[id] = float(_cleanse_t.get(id, 0.0)) - dt
	if _cleanse_t[id] > 0.0:
		return
	_cleanse_t[id] = every
	var n := 0
	for a in main.battlefield.warriors_near(w.position, light(w)):
		if a.is_active() and in_light(w, a.position) and (a.goo_timer > 0.0 or a.hex_left > 0.0):
			a.goo_timer = 0.0
			a.hex_left = 0.0
			a.buff_timer = 0.0
			main.effects.spawn_burst(a.position, 16.0, Color(1.0, 0.95, 0.7))
			n += 1
	if n > 0:
		main.effects.spawn_burst(w.position, 30.0, Color(1.0, 0.95, 0.7))


## The keepers' watch: warnings of what's coming, by the sharpest Farsight's level.
##   1  sappers, casters and flyers on the field   2  elites   3  a boss's charge or slam,
##   a sapper making for your works (before it strikes)
func _watch(level: int) -> void:
	for e in main.battlefield.get_enemies():
		if e.dead:
			continue
		var id: int = e.get_instance_id()
		var kind: String = e.kind
		if not _warned.has(id):
			_warned[id] = true
			var key := "%s:%d" % [kind, main.wave]
			if not _warned.has(key):
				if kind in ["sapper", "warmage", "gravebinder", "boltflinger", "drummer"] or e.flying:
					_warned[key] = true
					_say("%s on the field" % _name(kind))
				elif level >= 2 and (e.tier >= 5 or e.has_meta("elite")) and not e.boss:
					_warned[key] = true
					_say("%s coming" % _name(kind))
		if level >= 3:
			if e.boss and (e.charge_warn > 0.0 or e.stomp_wind > 0.0 or e.slam_wind > 0.0):
				var k := "w:%d:%d" % [id, e.windup_key]
				if not _warned.has(k):
					_warned[k] = true
					_say("%s is about to %s!" % [_name(kind), "charge" if e.charge_warn > 0.0 else "strike"])
			if e.sap_target != null and is_instance_valid(e.sap_target) and not _warned.has("s:%d" % id):
				_warned["s:%d" % id] = true
				_say("a Sapper is making for your %s" % e.sap_target.data.get("name", "works").to_lower())


func _say(text: String) -> void:
	main.events.emit("beacon_warn", {"text": text})


static func _name(kind: String) -> String:
	return Data.ENEMIES.get(kind, {}).get("name", kind.capitalize().replace("_", " "))


const Data = preload("res://scripts/data/data.gd")
