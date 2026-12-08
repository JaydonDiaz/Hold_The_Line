extends RefCounted
## Soldiers and their service: each troop's identity (troops/soldier.gd), the XP it earns
## for doing its job (veterancy_data.gd XP_RULES), promotions and what they give, the
## Legendary passives, and the battle's tally of who did what (the post-battle report).
## Independent of the campaign's training (missions.earn_xp), which it never touches.
##
## Credit: whoever's doing is being done right now is `main.credit_by` (a Warrior: see
## Warrior.credit_unit), carried by shots, zones, traps and damage over time the way
## `main.credit` carries the kind for the campaign's XP.
##
## Anti-farming: only real effects count. Damage counts only as far as the foe had health
## to lose; healing only as far as it really mended; a status only on a foe that hadn't it
## from this soldier a moment ago; soaking only from enemy blows and shots (not hazards);
## nothing at all from damage to allies (there's none) or from summons' own deaths.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const VD = preload("res://scripts/data/veterancy_data.gd")
const Soldier = preload("res://scripts/troops/soldier.gd")
const Modifiers = preload("res://scripts/game/modifiers.gd")

var main

var next_id := 0
var rng := RandomNumberGenerator.new()   # names only (never the game's own random rolls)
var fallen: Array = []        # records of soldiers lost for good this battle (the report, the memorial later)
var promotions: Array = []    # [name, kind, rank] promotions this battle, in order
var _status_seen := {}        # "soldier id:foe id:what" -> seconds left before it earns again
var _tick_t := 0.0
var enabled := true           # tests can switch veterancy off to compare


func _init(m) -> void:
	main = m
	rng.seed = 1234567


## The soldier record for troop `w`, made the first time it's asked for (null for what isn't
## a soldier: summons, Mirror Self copies, wall guards, walls).
func soldier_of(w):
	if w == null or not is_instance_valid(w) or w.is_queued_for_deletion():
		return null
	if w.soldier != null:
		return w.soldier
	if w.summoned or w.clone_of != null or w.wall_guard or w.kind == "barricade" or not "soldier" in w or w.from_allies():
		return null
	enlist(w)
	return w.soldier


## Gives `w` a fresh record: a name (soldiers only), when they joined.
func enlist(w) -> void:
	var s = Soldier.new()
	next_id += 1
	s.id = next_id
	s.kind = w.kind
	s.veteran = VD.is_veteran_kind(w.kind)
	s.name = VD.make_name(w.kind, rng) if s.veteran else w.data.get("name", w.kind.capitalize())
	s.joined = joined_text()
	w.soldier = s


## Puts back a record that came with a troop from a saved record (another field, a checkpoint).
func restore(w, d) -> void:
	if not d is Dictionary or d.is_empty():
		return
	var s = Soldier.from_save(d)
	if s.kind != w.kind:
		return
	next_id = maxi(next_id, s.id)
	if s.id == 0:
		next_id += 1
		s.id = next_id
	w.soldier = s
	_apply_rank(w, true)


func joined_text() -> String:
	var where := ""
	if main.campaign and not main.mission.is_empty():
		where = str(main.mission.get("name", ""))
	elif main.battle_id != "":
		where = str(main.mission.get("name", "Battle"))
	elif main.freeplay:
		where = "Freeplay"
	else:
		where = "Classic"
	return "%s, %s" % [where, ("wave %d" % main.wave) if main.wave > 0 else "before the first wave"]


# --- Earning ---------------------------------------------------------------------------

func _earn(w, deed: String, amount: float) -> void:
	if not enabled or amount <= 0.0:
		return
	var s = soldier_of(w)
	if s == null or not s.veteran:
		return
	var rule: Dictionary = VD.XP_RULES.get(w.kind, {})
	if not rule.has(deed):
		return
	var gain: float = amount * float(VD.XP_BASE[deed]) * float(rule[deed]) * main.relics.mult("xp")   # (the Veteran's Medal)
	if VD.STEADY_DEEDS.has(deed):
		gain = minf(gain, VD.STEADY_CAP - s.steady_xp)
		if gain <= 0.0:
			return
		s.steady_xp += gain
	s.xp += gain
	s.battle_xp += gain
	var r := VD.rank_of(s.xp)
	if r > s.rank:
		s.rank = r
		_promote(w, s)


## Damage really dealt to foe `e` by `by` (already capped at the health it had).
func on_damage(by, amount: float, e) -> void:
	if by == null or not is_instance_valid(by) or amount <= 0.0:
		return
	var s = soldier_of(by)
	if s == null:
		return
	s.add("damage", amount)
	_earn(by, "damage", amount)
	main.stats.add_kind(by.kind, "damage", amount)


func on_kill(by, e) -> void:
	if by == null or not is_instance_valid(by):
		return
	var s = soldier_of(by)
	if s == null:
		return
	s.add("kills", 1.0)
	main.stats.add_kind(by.kind, "kills", 1.0)
	if by.focus == e and int(e.tier) >= 5:
		main.events.emit("focus_kill", {"unit": by, "foe": e})
	if by.return_post and not by.is_emplacement() and by.position.distance_to(by.post) > by.RADIUS * 3.0:
		by.returning = true   # (Return to Post: its foe down, back to its post before the next)
		by.target = null
	var tier := maxi(1, int(e.tier))
	_earn(by, "kill", float(tier))
	var foe: String = Data.ENEMIES.get(e.kind, {}).get("name", e.kind.capitalize().replace("_", " "))
	if valuable(e):
		_earn(by, "priority", float(tier) / 2.0)
	if not s.veteran:
		return
	if int(s.stats["kills"]) == 1:
		s.add_deed("first_blood", foe)
	if int(s.stats["kills"]) == 100:
		s.add_deed("hundred")
	if e.boss:
		s.add_deed("boss_kill", foe)
	elif e.tier >= 5:
		s.add_deed("elite_kill", foe)


## A foe worth going after first: a caster or sharpshooter, a sapper, anything big.
func valuable(e) -> bool:
	return float(Warrior.VALUE.get(e.kind, 0.0)) >= 2.0 or int(e.tier) >= 4


## A blow or shot from an enemy taken by `w` (after armour and wards).
func on_soak(w, amount: float) -> void:
	if main.hurt_by == null or amount <= 0.0:
		return   # (a hazard, a fall through the ice: nothing learned standing in it)
	var s = soldier_of(w)
	if s == null:
		return
	s.add("absorbed", amount)
	_earn(w, "soak", amount)
	main.interactions.fire(w, "soak", main.hurt_by)
	if s.veteran and s.rank >= 2 and w.hp - amount < w.max_hp * 0.25 and w.hp >= w.max_hp * 0.25:
		main.events.emit("veteran_critical", {"unit": w})


func on_block(w) -> void:
	if main.hurt_by == null and main.heavy_key == 0:
		return
	main.interactions.fire(w, "block", main.hurt_by, {"attacker": main.hurt_by})
	_earn(w, "block", 1.0)
	if not w.legend.is_empty() and w.kind == "martial":
		_legend_buff(w)


func on_heal(healer, amount: float) -> void:
	if amount < 0.5:
		return
	var s = soldier_of(healer)
	if s == null:
		return
	s.add("healed", amount)
	main.stats.add_kind(healer.kind, "healed", amount)
	_earn(healer, "heal", amount)


func on_revive(healer, downed) -> void:
	var s = soldier_of(healer)
	if s != null:
		s.add("revives", 1.0)
		main.stats.add_kind(healer.kind, "revives", 1.0)
		_earn(healer, "revive", 1.0)
		if s.veteran and int(s.stats["revives"]) == 10:
			s.add_deed("saved_ten")
	var t = soldier_of(downed)
	if t != null:
		t.add("revived", 1.0)
		if t.veteran:
			t.add_deed("revived_by")
	if is_instance_valid(healer) and not healer.legend.is_empty() and healer.kind == "healer" and is_instance_valid(downed):
		# Refuse to Fall: back up under a ward.
		var lg: Dictionary = healer.legend
		downed.give_ward(downed.max_hp * float(lg["share"]), float(lg["time"]), {})
		_legend_fx(healer, downed.position)
	main.events.emit("troop_revived", {"unit": downed, "by": healer})


## A status (`what`) put on foe `e` by the soldier now credited.
func on_status(e, what: String) -> void:
	var by = main.credit_by
	if by == null or not is_instance_valid(by) or e == null:
		return
	main.interactions.fire(by, "status", e, {"what": what})
	var s = soldier_of(by)
	if s == null:
		return
	var key := "%d:%d:%s" % [s.id, e.get_instance_id(), what]
	if _status_seen.has(key):
		return
	_status_seen[key] = VD.STATUS_AGAIN
	s.add("status", 1.0)
	_earn(by, "status", 1.0)


func on_intercept(w) -> void:
	var s = soldier_of(w)
	if s == null:
		return
	s.add("intercepts", 1.0)
	_earn(w, "intercept", 1.0)


func on_assassination(w) -> void:
	_earn(w, "assassinate", 1.0)


## A Bard's song lifting `ally`, who's fighting: a little XP for the Bard.
func on_support(bard, secs: float) -> void:
	_earn(bard, "support", secs * 4.0)


func on_down(w) -> void:
	var s = soldier_of(w)
	if s == null:
		return
	s.add("downed", 1.0)
	s.cause = _cause()
	main.stats.casualty_cause(s.cause, false)
	main.events.emit("troop_down", {"unit": w, "cause": s.cause})


## A soldier lost for good: their record goes into the battle's list of the fallen.
func on_fell(w) -> void:
	var s = soldier_of(w)
	if s == null:
		return
	var rec: Dictionary = s.to_save()
	rec["cause"] = s.cause
	rec["wave"] = main.wave
	rec["where"] = joined_text().get_slice(",", 0)
	fallen.append(rec)
	main.stats.casualty_cause(s.cause, true)
	main.events.emit("troop_fell", {"unit": w, "record": rec})


func _cause() -> String:
	var e = main.hurt_by
	if e != null and is_instance_valid(e) and "kind" in e:
		return Data.ENEMIES.get(e.kind, {}).get("name", str(e.kind).capitalize().replace("_", " "))
	return "the field" if main.heavy_key == 0 else "a heavy blow"


## A wave held: every soldier still standing on the field earns for it.
func on_wave_held() -> void:
	for w in main.battlefield.get_warriors():
		if not w.is_active():
			continue
		var s = soldier_of(w)
		if s == null:
			continue
		s.add("waves", 1.0)
		s.steady_xp = 0.0
		_earn(w, "wave", 1.0)
		if s.veteran and int(s.stats["waves"]) == 10:
			s.add_deed("wall")


func on_battle_over(_won: bool) -> void:
	for w in main.battlefield.get_warriors():
		var s = soldier_of(w)
		if s != null and w.is_active():
			s.add("battles", 1.0)


## How far `p` is from the nearest downed ally (INF with none). Asked by troops on Defend
## the Fallen: the downed are gathered once a frame.
var _downed: Array = []
var _downed_frame := -1
func nearest_downed(p: Vector2) -> float:
	var f := Engine.get_process_frames()
	if f != _downed_frame:
		_downed_frame = f
		_downed = []
		for w in main.battlefield.get_warriors():
			if w.down_timer > 0.0 and not w.is_emplacement():
				_downed.append(w.position)
	var best := INF
	for q in _downed:
		best = minf(best, p.distance_to(q))
	return best


# --- Ranks -----------------------------------------------------------------------------

func _promote(w, s) -> void:
	_apply_rank(w, true)
	promotions.append([s.name, w.kind, s.rank])
	main.effects.spawn_text(w.position + Vector2(0, -58), "%s: %s!" % [s.name.get_slice(" ", 0), s.rank_name()], Color(1.0, 0.85, 0.35))
	main.effects.spawn_sparkle(w.position, Color(1.0, 0.85, 0.35))
	main.effects.sfx("upgrade", 1.2)
	if s.rank >= VD.LEGENDARY:
		s.add_deed("legend")
	main.events.emit("promoted", {"unit": w, "rank": s.rank})


## Puts the soldier's rank's modifiers on (its health kept in proportion).
func _apply_rank(w, keep_ratio: bool) -> void:
	var s = w.soldier
	if s == null or not s.veteran:
		return
	var mod: Dictionary = VD.RANK_MODS[s.rank].duplicate()
	if s.rank >= 3:
		var role: Dictionary = VD.ROLE_MODS.get(w.kind, {})
		for k in role:
			mod[k] = float(mod.get(k, 0.0)) + float(role[k]) if k == "armor" else float(mod.get(k, 1.0)) * float(role[k])
	Modifiers.set_mod(w, "veterancy", mod)
	w.legend = VD.LEGENDS.get(w.kind, {}) if s.rank >= VD.LEGENDARY else {}
	var ratio: float = w.hp / maxf(w.max_hp, 1.0)
	w._apply_upgrades()
	if keep_ratio:
		w.hp = w.max_hp * ratio
	elif w.hp > w.max_hp:
		w.hp = w.max_hp


func rank_of(w) -> int:
	return w.soldier.rank if w.soldier != null else 0


# --- Legendary passives ----------------------------------------------------------------

## Just before `w` strikes or shoots at `e`: a charged passive goes into this attack.
## Returns the damage multiplier for it (1 if nothing), and may widen its splash.
func on_strike(w, e) -> float:
	var lg: Dictionary = w.legend
	if lg.is_empty() or not lg.has("every") or w.legend_cd > 0.0 or w.kind == "bard":
		return 1.0
	w.legend_cd = float(lg["every"])
	var m: float = float(lg.get("mult", 1.0))
	if lg.has("splash"):
		w.legend_splash = float(lg["splash"])
	match w.kind:
		"pikeman":
			if is_instance_valid(e) and not e.dead:
				e.apply_stun(float(lg["stun"]) * float(e.cc_mult))
		"frost":
			if is_instance_valid(e) and not e.dead:
				e.apply_freeze(float(lg["freeze"]) * float(e.cc_mult))
	_legend_fx(w, e.position if is_instance_valid(e) else w.position)
	return m


## Knight's Last Stand: about to be brought low, he steels himself. Returns the share of
## the blow he still takes.
func last_stand(w, dmg: float) -> float:
	var lg: Dictionary = w.legend
	if w.laststand_t > 0.0:
		return dmg * float(lg.get("cut", 0.5))
	if w.legend_cd > 0.0 or (w.hp - dmg) > w.max_hp * float(lg["below"]):
		return dmg
	w.legend_cd = float(lg["every"])
	w.laststand_t = float(lg["time"])
	_legend_fx(w, w.position)
	return dmg * float(lg["cut"])


## Assassin's Killing Instinct: a kill takes a share off his cooldowns.
func killing_instinct(w) -> void:
	var k: float = 1.0 - float(w.legend["cut"])
	w.chain_t *= k
	w.smoke_t *= k
	w.kunai_t *= k
	main.effects.spawn_burst(w.position, 18.0, Color(1.0, 0.85, 0.35))


func _legend_buff(w) -> void:
	if w.legend_buff_t > 0.0:
		w.legend_buff_t = float(w.legend["time"])   # (kept going, not stacked)
		return
	w.legend_buff_t = float(w.legend["time"])
	w.legend_buff_k = float(w.legend["mult"])
	w.buff_timer = 0.0
	_legend_fx(w, w.position)


func _legend_fx(w, at: Vector2) -> void:
	if not is_instance_valid(w):
		return
	main.effects.spawn_text(w.position + Vector2(0, -62), w.legend.get("name", "") + "!", Color(1.0, 0.78, 0.3))
	main.effects.spawn_burst(at, 24.0, Color(1.0, 0.85, 0.4))
	main.events.emit("legend", {"unit": w, "name": w.legend.get("name", "")})


## A few times a second: status cooldowns run down; Legendary Bards' encores.
func tick(delta: float) -> void:
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	var dt := 0.25 - _tick_t
	_tick_t = 0.25
	for k in _status_seen.keys():
		_status_seen[k] -= dt
		if _status_seen[k] <= 0.0:
			_status_seen.erase(k)
	if not main.wave_active:
		return
	for w in main.battlefield.get_warriors():
		if w.kind != "bard" or w.legend.is_empty() or w.legend_cd > 0.0 or not w.is_active():
			continue
		var lifted := []
		for a in main.battlefield.warriors_near(w.position, w.aura_reach() + 20.0):
			if a != w and a.is_active() and w.covers(a) and not a.is_emplacement():
				lifted.append(a)
		if lifted.is_empty():
			continue
		w.legend_cd = float(w.legend["every"])
		for a in lifted:
			a.legend_buff_t = float(w.legend["time"])
			a.legend_buff_k = float(w.legend["mult"])
			a.buff_timer = 0.0
		_legend_fx(w, w.position)


const Data = preload("res://scripts/data/data.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
