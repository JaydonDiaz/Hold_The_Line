extends RefCounted
## The interaction framework: crosspath synergies (a troop's two Tier III paths working
## together) and inter-unit reactions (two kinds of troop, or a troop and an effect, working
## together on a foe). What each does is data (data/synergy_data.gd); this runs it.
##
## Synergies go off at moments the troops report (fire(w, "hit", foe, ctx) and so on, from
## warrior.gd, projectile.gd, trap.gd and service.gd), each on its own cooldown, and do a
## short list of effects from one small library (_run). Reactions are looked at where
## damage and statuses land on a foe (react_hit, react_burn, react_freeze, react_heal).
##
## Nothing a synergy or a reaction does can set off another, or itself: while one is going
## off (depth > 0) no moment is reported and no reaction is looked at.

const SD = preload("res://scripts/data/synergy_data.gd")
const Zone = preload("res://scripts/troops/zone.gd")
const Smoke = preload("res://scripts/troops/smoke.gd")
const PATH_COLORS := [Color(1.0, 0.6, 0.3), Color(0.45, 0.8, 1.0), Color(0.7, 1.0, 0.45), Color(0.9, 0.55, 1.0)]
const NAME_AGAIN := 6.0      # a synergy's name pops up over the same troop at most this often

var main
var depth := 0               # > 0 while a synergy or reaction is going off
var tag := ""                # what the attack landing now is, where the damage alone can't tell ("chain")
var fired := {}              # synergy or reaction id -> times this battle (tests, the battle report)
var _cd := {}                # "unit id:synergy id" -> seconds left; "foe id:reaction" -> seconds left
var _count := {}             # "unit id:synergy id" -> moments counted (nth)
var _named := {}             # unit id -> seconds before its synergy's name shows again
var _tick_t := 0.0
var enabled := true          # tests can switch synergies off to compare


func _init(m) -> void:
	main = m


## After a unit's upgrades are worked out: which synergy it has now (if any).
func refresh(w) -> void:
	var s: Dictionary = SD.for_unit(w.kind, w.tiers)
	w.synergy = s
	if w.kind == "beacon" or w.kind == "gateway":
		w.ext = ext_of(w.data, w.tiers)


## Keys a Beacon's or Gateway's upgrades add up (the rest: multiplied, or the last one counts).
const EXT_ADD := ["intel", "lanes", "range_x"]
const EXT_MULT := ["prep", "gap", "reveal"]

## A Beacon's or Gateway's own effects (the ones warrior._apply_upgrades doesn't know), from
## its base data and its tiers.
static func ext_of(data: Dictionary, tiers: Array) -> Dictionary:
	var out := {"prep": float(data.get("prep", 1.0)), "lanes": int(data.get("lanes", 1)), "gap": float(data.get("gap", 1.0)),
			"reveal": 1.0, "intel": 0, "warn": 0}
	for p in mini(tiers.size(), data["paths"].size()):
		for t in int(tiers[p]):
			var fx: Dictionary = data["paths"][p]["tiers"][t]["effect"]
			for k in fx:
				if k in ["hp", "armor", "range", "damage", "rate", "speed"] or String(k).begins_with("aura_"):
					continue
				if k in EXT_ADD:
					out[k] = out.get(k, 0) + fx[k]
				elif k in EXT_MULT:
					out[k] = float(out.get(k, 1.0)) * float(fx[k])
				else:
					out[k] = fx[k]
	return out


func has(w, id: String) -> bool:
	return is_instance_valid(w) and not w.synergy.is_empty() and w.synergy["id"] == id


# --- Synergies ----------------------------------------------------------------------

## The moment `on` for unit `w` (with foe `e`, if there is one): its synergy goes off if
## that's its moment, its condition holds, its count comes round and it's off cooldown.
func fire(w, on: String, e = null, ctx := {}) -> void:
	if depth > 0 or not enabled or w == null or not is_instance_valid(w) or w.synergy.is_empty():
		return
	var s: Dictionary = w.synergy
	if s["on"] != on:
		return
	if s.has("if") and not _cond(String(s["if"]), w, e, ctx):
		return
	var key := "%d:%s" % [w.get_instance_id(), s["id"]]
	if _cd.get(key, 0.0) > 0.0:
		return
	if s.has("nth"):
		var n: int = int(_count.get(key, 0)) + 1
		_count[key] = n
		if n % int(s["nth"]) != 0:
			return
	_cd[key] = float(s.get("cd", 0.0))
	go(w, s, e, ctx)


## Runs synergy `s` for `w` now (fire() has checked it may).
func go(w, s: Dictionary, e = null, ctx := {}) -> void:
	var by: String = main.credit
	var by_unit = main.credit_by
	if main.campaign:
		main.credit = w.xp_kind()
	main.credit_by = w.credit_unit()
	depth += 1
	for fx in s["fx"]:
		_run(fx, w, e, ctx)
	depth -= 1
	main.credit = by
	main.credit_by = by_unit
	fired[s["id"]] = int(fired.get(s["id"], 0)) + 1
	_feedback(w, s, e, ctx)
	main.events.emit("synergy", {"unit": w, "id": s["id"]})


func _cond(c: String, w, e, ctx: Dictionary) -> bool:
	match c:
		"crit":
			return bool(ctx.get("crit", false))
		"direct":
			return bool(ctx.get("direct", true))
		"aura":
			return w.crimson_left > 0.0 or w.golden_left > 0.0
		"frozen":
			return e != null and is_instance_valid(e) and e.freeze_timer > 0.0
		"burning":
			return e != null and is_instance_valid(e) and e.burn_timer > 0.0
		"flyer":
			return e != null and is_instance_valid(e) and e.flying
		"freeze":
			return ctx.get("what", "") == "freeze"
		"three":
			return int(ctx.get("count", 0)) >= 3
		"four":
			return (ctx.get("struck", []) as Array).size() >= 4
		"overheal":
			return float(ctx.get("over", 0.0)) >= 1.0
		"opener_kill":
			return bool(ctx.get("opener", false))
		"confuse":
			return ctx.get("spell", "") == "confuse"
		"nature":
			return ctx.get("spell", "") in ["overgrowth", "vines", "tornado"]
		"storm", "ray", "rift", "glyph":
			return ctx.get("rune", "") == c
		"half":
			return w.hp < w.max_hp * 0.5
		"low":
			return w.hp < w.max_hp * 0.3
	return true


## Where an effect is centred.
func _spot(at: String, w, e, ctx: Dictionary) -> Vector2:
	match at:
		"self":
			return w.position
		"spot":
			return ctx.get("at", e.position if e != null and is_instance_valid(e) else w.position)
		"target":
			if ctx.has("target") and is_instance_valid(ctx["target"]):
				return ctx["target"].position
			return e.position if e != null and is_instance_valid(e) else ctx.get("at", w.position)
	return e.position if e != null and is_instance_valid(e) else w.position


func _radius(r, w, ctx: Dictionary) -> float:
	if r is float or r is int:
		return float(r)
	match String(r):
		"slow_radius":
			return maxf(float(w.slow_radius), 55.0)
		"song":
			return w.aura_reach()
		"heal_area":
			return float(w.heal_area[0]) if not w.heal_area.is_empty() else 80.0
		"cloud":
			return float(w.cloud.get("radius", 50.0)) if not w.cloud.is_empty() else 50.0
		"spell":
			return float(ctx.get("radius", 70.0))
		"range":
			return w.attack_range + w.RADIUS
	return 60.0


## What a share of damage is a share of.
func _base(w, of: String, ctx: Dictionary) -> float:
	var p: float = w._power()
	match of:
		"lance":
			if not w.lance.is_empty():
				return float(w.lance["damage"]) * p
		"chain":
			if not w.chain.is_empty():
				return float(w.chain["damage"]) * p
		"shard":
			if not w.shard.is_empty():
				return float(w.shard["damage"]) * p
		"blast":
			if not w.blast.is_empty():
				return float(w.blast["damage"]) * p
		"amount":
			return float(ctx.get("amount", 0.0))
		"ctx":
			return float(ctx.get("hit", w.damage * p))
	return w.damage * p


## Foes within r of p (flyers only if `flyers`, never if `ground`).
func foes_in(p: Vector2, r: float, flyers := false, ground := false) -> Array:
	var out := []
	for x in main.battlefield.enemies_near(p, r + 40.0):
		if x.dead or x.position.distance_to(p) > r + x.radius:
			continue
		if flyers and not x.flying or ground and x.flying:
			continue
		out.append(x)
	return out


func _allies_in(p: Vector2, r: float, kind := "") -> Array:
	return main.battlefield.warriors_near(p, r).filter(func(a): return a.is_active() and not a.is_emplacement() \
			and (kind == "" or a.kind == kind) and a.position.distance_to(p) <= r)


## The foes an effect works on.
func _targets(fx: Dictionary, w, e, ctx: Dictionary) -> Array:
	var at: String = fx.get("at", "target")
	if at == "struck":
		var out := []
		for x in ctx.get("struck", [e] if e != null else []):
			if is_instance_valid(x) and not x.dead:
				out.append(x)
		return out
	if at == "attacker":
		var a = main.hurt_by if ctx.get("attacker") == null else ctx["attacker"]
		return [a] if a != null and is_instance_valid(a) and a.has_method("apply_slow") and not a.dead else []
	if at == "nearest_foe":
		var who = ctx.get("target", w)
		var best = null
		var bd: float = float(fx.get("reach", 120.0))
		if is_instance_valid(who):
			for x in main.battlefield.enemies_near(who.position, bd + 20.0):
				var d: float = x.position.distance_to(who.position)
				if not x.dead and d <= bd:
					bd = d
					best = x
		return [best] if best != null else []
	if fx.has("radius"):
		var r := _radius(fx["radius"], w, ctx)
		var list := foes_in(_spot(at, w, e, ctx), r, bool(fx.get("flyers", false)), false)
		if fx.get("skip_target", false) and e != null:
			list.erase(e)
		if fx.has("max"):
			list = list.filter(func(x): return x != e).slice(0, int(fx["max"]))
		return list
	return [e] if e != null and is_instance_valid(e) and not e.dead else []


## The allies an effect works on.
func _friends(fx: Dictionary, w, ctx: Dictionary) -> Array:
	match String(fx.get("who", "self")):
		"self":
			return [w]
		"target":
			var t = ctx.get("target")
			return [t] if t != null and is_instance_valid(t) else []
		"nearest_ally":
			var best = null
			var bd: float = _radius(fx.get("radius", 110.0), w, ctx)
			for a in main.battlefield.warriors_near(w.position, bd):
				var d: float = a.position.distance_to(w.position)
				if a != w and a.is_active() and not a.is_emplacement() and d <= bd:
					bd = d
					best = a
			return [best] if best != null else []
		"allies":
			var at: String = fx.get("at", "self")
			return _allies_in(_spot(at, w, null, ctx), _radius(fx.get("radius", 90.0), w, ctx), String(fx.get("kind", "")))
		"posted":
			return main.battlefield.get_warriors().filter(func(a): return a != w and a.is_active() and not a.is_emplacement() and w.covers(a))
		"posted_low":
			return main.battlefield.get_warriors().filter(func(a): return a != w and a.is_active() and not a.is_emplacement() \
					and w.covers(a) and a.hp < a.max_hp * 0.3)
	return []


## One effect.
func _run(fx: Dictionary, w, e, ctx: Dictionary) -> void:
	match String(fx["do"]):
		"damage":
			var hit: float = float(fx["flat"]) if fx.has("flat") else _base(w, String(fx.get("of", "attack")), ctx) * float(fx.get("share", 1.0))
			var school: String = fx.get("school", w.school())
			var list := _targets(fx, w, e, ctx)
			if fx.has("radius") and fx.get("at", "target") != "struck":
				main.effects.spawn_burst(_spot(String(fx.get("at", "target")), w, e, ctx), _radius(fx["radius"], w, ctx), _color(w))
			for x in list:
				if is_instance_valid(x) and not x.dead:
					x.take_damage(hit, true, school)
		"status":
			for x in _targets(fx, w, e, ctx):
				if is_instance_valid(x) and not x.dead:
					_status(x, fx, w, ctx)
			if fx.has("radius") and fx.get("at", "target") != "struck":
				main.effects.spawn_burst(_spot(String(fx.get("at", "target")), w, e, ctx), _radius(fx["radius"], w, ctx), _color(w).lightened(0.2))
		"chain":
			_chain(w, e, _base(w, String(fx.get("of", "attack")), ctx) * float(fx.get("share", 1.0)), int(fx.get("jumps", 3)), float(fx.get("stun", 0.0)))
		"line":
			if e == null or not is_instance_valid(e):
				return
			var dir: Vector2 = (e.position - w.position).normalized() if e.position != w.position else Vector2.UP
			var from: Vector2 = e.position
			var to: Vector2 = from + dir * float(fx["length"])
			var hit: float = _base(w, String(fx.get("of", "attack")), ctx) * float(fx.get("share", 1.0))
			for x in main.battlefield.enemies_near(from + dir * float(fx["length"]) * 0.5, float(fx["length"]) * 0.5 + 40.0):
				if x == e or x.dead:
					continue
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(x.position, from, to)
				if q.distance_to(x.position) <= float(fx["width"]) + x.radius:
					x.take_damage(hit, true, w.school())
			main.effects.spawn_beam(from, to, _color(w), 4.0)
		"extra_shot":
			if e == null or not is_instance_valid(e):
				return
			var best = null
			var bd: float = float(fx["reach"])
			var near: Array = main.battlefield.get_enemies() if bd > 1000.0 else main.battlefield.enemies_near(e.position, bd + 20.0)
			for x in near:
				if x == e or x.dead or (bd > 1000.0 and not w._in_range(x)):
					continue
				var d: float = x.position.distance_to(e.position)
				if d <= bd and (best == null or d < best.position.distance_to(e.position)):
					best = x
			if best != null and w.has_method("_shoot"):
				w._shoot(best, 1, float(fx["share"]))
		"zone":
			for p in _zone_spots(fx, w, e, ctx):
				var z := Zone.new()
				z.main = main
				z.credit = w.xp_kind()
				z.credit_by = w.credit_unit()
				z.style = fx["style"]
				z.radius = float(fx["radius"])
				z.life = float(fx["time"])
				z.slow = float(fx.get("slow", 0.0))
				z.dps = float(fx.get("dps", 0.0))
				if fx.get("of", "") == "glyph" and not w.glyph_rune.is_empty():
					z.dps = float(w.glyph_rune["dps"]) * 0.6
				if fx.get("poison", false) and not w.poison.is_empty():
					z.poison = w.poison
					z.source = w.get_instance_id()
				z.position = p
				main.effects.add_projectile(z)
		"ward":
			for a in _friends(fx, w, ctx):
				if not is_instance_valid(a):
					continue
				if fx.has("again"):
					var k := "%d:ward:%s" % [a.get_instance_id(), w.synergy.get("id", "")]
					if _cd.get(k, 0.0) > 0.0:
						continue
					_cd[k] = float(fx["again"])
				var amt: float = a.max_hp * float(fx.get("share", 0.1))
				if fx.get("of", "") == "over":
					amt = minf(float(ctx.get("over", 0.0)), a.max_hp * float(fx.get("cap", 0.15)))
				if amt >= 1.0:
					a.give_ward(amt, float(fx["time"]), {})
					main.effects.spawn_burst(a.position, 20.0, Color(1.0, 0.92, 0.55))
		"heal":
			for a in _friends(fx, w, ctx):
				if is_instance_valid(a) and a != w:
					a.receive_heal(a.max_hp * float(fx["share"]), [])
		"regen":
			for a in _friends(fx, w, ctx):
				if is_instance_valid(a):
					a.receive_heal(0.0, [float(fx["share"]), float(fx["time"])])
		"boost":
			for a in _friends(fx, w, ctx):
				if is_instance_valid(a):
					a.syn_boost[String(fx["stat"])] = [float(fx["mult"]), float(fx["time"])]
					a.buff_timer = 0.0
		"next_hit":
			w.syn_next = {"mult": float(fx["mult"]), "time": float(fx["time"]), "stun": float(fx.get("stun", 0.0))}
		"refund":
			var v: String = fx["var"]
			var now: float = float(w.get(v))
			w.set(v, maxf(0.0, now * (1.0 - float(fx["share"])) if fx.has("share") else now - float(fx["secs"])))
		"extend_aura":
			var room: float = float(fx["cap"]) - float(w.syn_ext)
			var add := minf(float(fx["secs"]), room)
			if add <= 0.0:
				return
			w.syn_ext += add
			if w.golden_left > 0.0:
				w.golden_left += add
			elif w.crimson_left > 0.0:
				w.crimson_left += add
		"allies_strike":
			if e == null or not is_instance_valid(e):
				return
			for a in _allies_in(w.position, float(fx["radius"]), String(fx.get("kind", ""))):
				if a == w or e.dead or a._gap_to(e) > a.attack_range + 10.0:
					continue
				main.credit_by = a.credit_unit()
				e.take_damage(a.damage * a._power() * float(fx["share"]))
				a.facing = a.position.direction_to(e.position)
				a._hold_pose("strike", 0.15)
			main.credit_by = w.credit_unit()
		"smoke":
			var cloud = Smoke.new()
			cloud.main = main
			cloud.position = _spot(String(fx.get("at", "self")), w, e, ctx)
			cloud.life = float(fx.get("time", 2.0))
			cloud.total = cloud.life
			main.effects.add_projectile(cloud)
			_hide(w, float(fx.get("hide", 1.0)))
		"hide":
			_hide(w, float(fx["time"]))
		"melt":
			for x in foes_in(_spot(String(fx.get("at", "spot")), w, e, ctx), float(fx["radius"]), false, true):
				var share: float = float(fx["share"]) * (0.33 if x.boss else 1.0)
				x.take_damage(minf(x.max_hp * share, 400.0), true, "alchemy")
		"detonate":
			var at: Vector2 = ctx.get("at", w.position)
			for t in w.my_traps.duplicate():
				if is_instance_valid(t) and t != ctx.get("trap") and t.position.distance_to(at) <= float(fx["radius"]) and not t.is_queued_for_deletion():
					t._explode()
		"extra_haul":
			w.hauls_done = maxi(0, w.hauls_done - 1)


func _zone_spots(fx: Dictionary, w, e, ctx: Dictionary) -> Array:
	if fx.get("at", "") == "struck":
		return _targets(fx, w, e, ctx).map(func(x): return x.position)
	return [_spot(String(fx.get("at", "target")), w, e, ctx)]


## A status put on foe x by an effect.
func _status(x, fx: Dictionary, w, ctx: Dictionary) -> void:
	if fx.has("again"):
		var k := "%d:%s" % [x.get_instance_id(), w.synergy.get("id", "")]
		if _cd.get(k, 0.0) > 0.0:
			return
		_cd[k] = float(fx["again"])
	var t: float = float(fx.get("time", 2.0))
	match String(fx["what"]):
		"burn":
			var dps: float = float(fx.get("dps", 8.0))
			match String(fx.get("of", "")):
				"fireball":
					dps = float(w.fireball["burn_dps"]) if not w.fireball.is_empty() else (float(w.breath["burn_dps"]) if not w.breath.is_empty() else 8.0)
				"glyph":
					dps = float(w.glyph_rune["burn"]) if not w.glyph_rune.is_empty() else 6.0
			x.apply_burn(dps, t)
		"slow":
			x.apply_slow(float(fx["amount"]), t)
		"stun":
			x.apply_stun(t)
		"freeze_roll":
			if randf() < w.freeze_chance * float(fx.get("chance", 0.5)):
				x.apply_freeze(t)
		"brittle":
			if x.brittle_t <= 0.0 and not w.brittle.is_empty():
				x.apply_brittle(w.brittle, w.shatter, 0, w.xp_kind())
		"corrode":
			if fx.get("of", "") == "corrode" and not w.corrode.is_empty():
				x.apply_corrode(float(w.corrode["amount"]), float(w.corrode["duration"]))
			else:
				x.apply_corrode(float(fx["amount"]), t)
		"hunted":
			x.hunt = maxf(x.hunt if x.hunt_t > 0.0 else 0.0, float(fx["amount"]))
			x.hunt_t = maxf(x.hunt_t, t)
		"push":
			var away: Vector2 = (x.position - w.position).normalized() if x.position != w.position else Vector2.UP
			x.apply_knockback(away * float(fx["dist"]))
		"push_back":
			var back: Vector2 = -x.heading.normalized() if x.heading.length() > 0.1 else Vector2.UP
			x.apply_knockback(back * float(fx["dist"]))
		"pin":
			x.pin(t)
		"sever":
			x.sever()
		"blackout":
			x.apply_blackout(t, 3.0)
		"discord":
			if not w.discord.is_empty():
				x.apply_discord(float(w.discord["vuln"]), float(w.discord["weaken"]), float(w.discord["slow"]), t)
		"confuse":
			x.apply_confuse(t, w.confuse_vuln)
		"confuse_more":
			if x.discord_timer > 0.0 and x.confuse_timer > 0.0:
				x.confuse_timer += t * x.cc_mult
		"poison":
			if not w.poison.is_empty():
				for i in int(fx.get("stacks", 1)):
					x.apply_poison(float(w.poison["dps"]), float(w.poison["duration"]), int(w.poison["stacks"]), w.get_instance_id())


## Chain lightning from foe e: `hit` each, over `jumps` foes.
func _chain(w, e, hit: float, jumps: int, stun_t: float) -> void:
	if e == null or not is_instance_valid(e):
		return
	var struck := [e]
	var pts := PackedVector2Array([e.position])
	var cur = e
	while struck.size() < jumps + 1:
		var nxt = null
		var bd := 100.0
		for x in main.battlefield.enemies_near(cur.position, bd + 20.0):
			var d: float = x.position.distance_to(cur.position)
			if not x.dead and not struck.has(x) and d < bd:
				bd = d
				nxt = x
		if nxt == null:
			break
		struck.append(nxt)
		pts.append(nxt.position)
		cur = nxt
	tag = "chain"
	for x in struck:
		if is_instance_valid(x) and not x.dead:
			x.take_damage(hit, true, "magic")
			if stun_t > 0.0 and not x.dead:
				x.apply_stun(stun_t)
	tag = ""
	main.effects.spawn_bolt(pts, Color(0.7, 0.85, 1.0))
	main.effects.sfx("zap", 1.2)


## Out of sight a moment: the foes on it lose it.
func _hide(w, t: float) -> void:
	w.smoke_hide = maxf(w.smoke_hide, t)
	for x in main.battlefield.enemies_near(w.position, 260.0):
		if x.aggro == w:
			x.aggro = null
			x.aggro_check = t


func _color(w) -> Color:
	var s: Dictionary = w.synergy
	if s.is_empty():
		return Color(1, 0.9, 0.6)
	return PATH_COLORS[int(s["paths"][0])].lerp(PATH_COLORS[int(s["paths"][1])], 0.5)


## What the player sees: a flash in the synergy's two colours, and its name now and then.
func _feedback(w, s: Dictionary, e, ctx: Dictionary) -> void:
	if not is_instance_valid(w):
		return
	var at: Vector2 = e.position if e != null and is_instance_valid(e) else ctx.get("at", w.position)
	main.effects.spawn_burst(at, 14.0, _color(w))
	var id: int = w.get_instance_id()
	if _named.get(id, 0.0) <= 0.0:
		_named[id] = NAME_AGAIN
		main.effects.spawn_text(w.position + Vector2(0, -58), s["name"], _color(w).lightened(0.25))


## A few times a second: cooldowns run down; synergies that go off now and then in a wave.
func tick(delta: float) -> void:
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	var dt := 0.25 - _tick_t
	_tick_t = 0.25
	for k in _cd.keys():
		_cd[k] -= dt
		if _cd[k] <= 0.0:
			_cd.erase(k)
	for k in _named.keys():
		_named[k] -= dt
		if _named[k] <= 0.0:
			_named.erase(k)
	if not main.wave_active:
		return
	for w in main.battlefield.get_warriors():
		if not w.synergy.is_empty() and w.synergy["on"] == "tick" and w.is_active() and w.build_left <= 0.0:
			fire(w, "tick")


## A foe killed near a Bard: her song counts it (Crescendo).
func song_kill(at: Vector2) -> void:
	if depth > 0:
		return
	for w in main.battlefield.warriors_near(at, 260.0):
		if not w.synergy.is_empty() and w.synergy["on"] == "song_kill" and w.is_active() and w.position.distance_to(at) <= w.aura_reach():
			fire(w, "song_kill", null, {"at": at})


# --- Reactions ------------------------------------------------------------------------

func _again(e, id: String, secs: float) -> bool:
	var k := "%d:%s" % [e.get_instance_id(), id]
	if _cd.get(k, 0.0) > 0.0:
		return false
	_cd[k] = secs
	return true


func _count_reaction(id: String, e) -> void:
	fired[id] = int(fired.get(id, 0)) + 1
	main.events.emit("reaction", {"id": id, "foe": e})


## Damage about to land on foe e (made of `school`), from the soldier credited now: what
## the reactions make of it.
func react_hit(e, amount: float, school: String) -> float:
	if depth > 0 or not enabled or amount <= 0.0:
		return amount
	var by = main.credit_by
	var kind: String = by.kind if by != null and is_instance_valid(by) else ""
	var R: Dictionary = SD.REACTIONS
	# Marks: a Beacon's (everyone's), an Assassin's or a Called Shot's (Archers').
	if e.mark_t > 0.0:
		amount *= 1.0 + e.mark
		if e.mark_guide and by != null and is_instance_valid(by) and not by.is_emplacement() and main.beacons.guides(by):
			amount *= 1.1   # (Guiding Light)
	if e.hunt_t > 0.0 and kind == "archer":
		amount *= 1.0 + e.hunt
		_count_reaction("marked_prey", e)
	match kind:
		"pikeman":
			if e.last_foe_t > 0.0 and is_instance_valid(e.last_foe) and e.last_foe.kind == "swordsman":
				amount *= float(R["sword_and_pike"]["mult"])
				_count_reaction("sword_and_pike", e)
		"assassin":
			if e.confuse_timer > 0.0:
				amount *= float(R["easy_prey"]["mult"])
				_count_reaction("easy_prey", e)
		"ballista":
			if e.root_timer > 0.0 or e.stun_timer > 0.0 or e.caught_t > 0.0:
				amount *= float(R["pinned_targets"]["mult"])
				_count_reaction("pinned_targets", e)
		"mage":
			if tag == "chain" and e.slow_timer > 0.0:
				amount *= float(R["polar_magnetism"]["mult"])
				_count_reaction("polar_magnetism", e)
	if (school == "explosive" or school == "alchemy") and e.root_timer > 0.0:
		amount *= float(R["sitting_ducks"]["mult"])
		_count_reaction("sitting_ducks", e)
	if school == "explosive" and e.freeze_timer > 0.0 and _again(e, "shatter_shot", float(R["shatter_shot"]["again"])):
		var r: Dictionary = R["shatter_shot"]
		amount *= float(r["mult"])
		depth += 1
		for x in foes_in(e.position, float(r["radius"])):
			if x != e:
				x.take_damage(amount * float(r["shards"]), true, "ice")
		depth -= 1
		main.effects.spawn_burst(e.position, float(r["radius"]), Color(0.75, 0.95, 1.0))
		main.effects.spawn_text(e.position + Vector2(0, -34), r["name"] + "!", Color(0.8, 0.95, 1.0))
		_count_reaction("shatter_shot", e)
	return amount


## Fire put on foe e: a poisoned one ignites (Ignition).
func react_burn(e) -> void:
	if depth > 0 or not enabled or e.dead or e.poisons.is_empty():
		return
	var by = main.credit_by
	if by != null and is_instance_valid(by) and by.kind == "alchemist":
		return   # (her own fire, if she had any, doesn't count: it takes two)
	var stacks := 0
	var worst := 0.0
	for dose in e.poisons.values():
		stacks = maxi(stacks, int(dose[1]))
		worst = maxf(worst, float(dose[0]))
	if stacks <= 0 or not _again(e, "ignition", float(SD.REACTIONS["ignition"]["again"])):
		return
	var r: Dictionary = SD.REACTIONS["ignition"]
	var hit: float = worst * stacks * float(r["per_stack"])
	e.poisons.clear()
	e.poison_stacks = 0
	depth += 1
	for x in foes_in(e.position, float(r["radius"]), false, true):
		x.take_damage(hit, true, "physical")
	depth -= 1
	main.effects.spawn_burst(e.position, float(r["radius"]), Color(1.0, 0.55, 0.15))
	main.effects.spawn_burst(e.position, float(r["radius"]) * 0.5, Color(0.6, 1.0, 0.3))
	main.effects.spawn_text(e.position + Vector2(0, -34), r["name"] + "!", Color(1.0, 0.7, 0.3))
	main.effects.sfx("fire", 0.7)
	_count_reaction("ignition", e)


## Foe e is being frozen: if it's burning, it cracks (Thermal Shock).
func react_freeze(e) -> void:
	if depth > 0 or not enabled or e.dead or e.burn_timer <= 0.0:
		return
	var r: Dictionary = SD.REACTIONS["thermal_shock"]
	if not _again(e, "thermal_shock", float(r["again"])):
		return
	var hit: float = float(r["flat"]) + e.burn_dps * float(r["per_dps"])
	e.burn_timer = 0.0
	e.burn_dps = 0.0
	depth += 1
	e.take_damage(hit, true, "ice")
	depth -= 1
	main.effects.spawn_burst(e.position, 26.0, Color(0.9, 0.95, 1.0))
	main.effects.spawn_text(e.position + Vector2(0, -34), r["name"] + "!", Color(0.85, 0.9, 1.0))
	_count_reaction("thermal_shock", e)


## A heal on ally `a`: a Martial Artist in his aura keeps it burning (Steady Discipline).
func react_heal(healer, a) -> void:
	if depth > 0 or not enabled or a == null or not is_instance_valid(a) or a.kind != "martial":
		return
	if a.crimson_left <= 0.0 and a.golden_left <= 0.0:
		return
	var r: Dictionary = SD.REACTIONS["steady_discipline"]
	var add := minf(float(r["secs"]), float(r["cap"]) - a.react_ext)
	if add <= 0.0:
		return
	a.react_ext += add
	if a.golden_left > 0.0:
		a.golden_left += add
	else:
		a.crimson_left += add
	_count_reaction("steady_discipline", a)


## Magnetizing blasts drag slowed foes further (Polar Magnetism).
func pull_mult(e) -> float:
	return float(SD.REACTIONS["polar_magnetism"]["pull"]) if enabled and e.slow_timer > 0.0 else 1.0


## A foe killed by soldier `by` (`direct`: by a blow or shot, not burning or poison).
func on_kill(by, e, direct: bool) -> void:
	if depth > 0 or by == null or not is_instance_valid(by):
		return
	fire(by, "kill", e, {"direct": direct, "opener": by.opening})
	song_kill(e.position)
