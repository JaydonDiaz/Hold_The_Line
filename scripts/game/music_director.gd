extends RefCounted
## The dynamic music (Phase 7): decides, from what's happening in the battle, which of the
## battle state layers play over the battle piece (audio.gd set_state; line_music.gd makes
## them), plays the breach and boss stings, and the victory or defeat cadence at the end.
##
## States, from the lowest priority to the highest; a higher one shapes the mix while it lasts:
##   prep        between waves: the map's calm music, no layers (audio.gd's track switch)
##   wave        a wave has begun: the drums come in over its first seconds
##   heavy       many foes at grips with the troops (or the enemy at the gates): the heavy layer
##   boss        a boss on the field: its sting, then the dread layer
##   last stand  the castle, an objective or the army nearly gone: the Line motif, in the
##               region's people's arrangement, with everything under it
## No flicker: a layer that comes on stays on at least HOLD seconds, and goes off only once
## its cause has been gone for RELEASE seconds; fades are slow (FADE). Stings are rate-limited
## and never play while a story scene (dialogue) is on. The volumes are the music slider's:
## everything here is on the music bus.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const LineMusic = preload("res://scripts/audio/line_music.gd")
var main
var enabled := true
const TICK := 0.5          # how often (real seconds) the mix is looked at
const RAMP := 8.0          # the wave's drums come in over this long
const HOLD := 10.0         # a layer stays on at least this long
const RELEASE := 6.0       # ...and goes off only after its cause is gone this long
const FADE := 2.5
const HEAVY_ON := 10       # foes at grips with troops for heavy combat
const HEAVY_OFF := 5
const STING_GAP := 20.0    # a sting of one kind at most this often
const ANY_STING_GAP := 6.0
const PRESSURE := 0.3      # castle / objective health share under which it's a last stand

var state := "prep"        # the top state now (tests and the codex read it)
var levels := {}           # layer -> level asked for now
var _since := 0.0          # seconds into this wave
var _t := 0.0
var _on_at := {}           # layer -> when it came on
var _calm_for := {}        # layer -> how long its cause has been gone
var _boss := false
var _breach_until := -1.0
var _sting_at := {}        # sting -> when it last played
var _last_sting := -99.0
var _clock := 0.0          # real seconds since the battle began
var finished := ""         # the cadence played at the end ("" none yet)


func _init(m) -> void:
	main = m
	main.events.on("wave_started", func(_d): _wave_started())
	main.events.on("wave_cleared", func(_d): _reset())
	main.events.on("boss_arrived", func(_d): _boss_arrived())
	main.events.on("boss_down", func(_d): _boss = _boss_alive())
	main.events.on("breach", func(_d): _breach())


## Every frame of the battle (real time, so the speed buttons don't hurry the music).
func tick(real_delta: float) -> void:
	_clock += real_delta
	_t -= real_delta
	if _t > 0.0:
		return
	_t = TICK
	if not enabled or main.game_over or main.audio == null:
		return
	if not main.rules.battle_on():
		if state != "prep":
			_reset()
		return
	_since += TICK
	var want := {}
	want["drums"] = clampf(_since / RAMP, 0.15, 1.0) * 0.8
	var engaged := _engaged()
	var heavy_cause: bool = engaged >= HEAVY_ON or (_keep("heavy") and engaged >= HEAVY_OFF) or _clock < _breach_until
	var stand_cause := _pressure()
	if _boss and not _boss_alive():
		_boss = false
	_hold("heavy", heavy_cause)
	_hold("dread", _boss)
	_hold("line", stand_cause)
	if _keep("heavy"):
		want["heavy"] = 0.75
	if _keep("dread"):
		want["dread"] = 0.8
		want["heavy"] = maxf(float(want.get("heavy", 0.0)), 0.5)
	if _keep("line"):
		# The last stand leads: the Line over the drums and the heavy pulse; a boss's dread
		# kept under it, quieter, so the motif stays clear.
		want["line"] = 1.0
		want["heavy"] = 0.8
		want["drums"] = 1.0
		if want.has("dread"):
			want["dread"] = 0.4
	state = "last_stand" if want.has("line") else ("boss" if want.has("dread") else ("heavy" if want.has("heavy") else "wave"))
	levels = want
	main.audio.set_state(want, FADE)


## Whether layer `layer` is (still) on.
func _keep(layer: String) -> bool:
	return _on_at.has(layer)


## A layer's cause now: turns it on at once; turns it off only after HOLD on and RELEASE gone.
func _hold(layer: String, cause: bool) -> void:
	if cause:
		_calm_for[layer] = 0.0
		if not _on_at.has(layer):
			_on_at[layer] = _clock
		return
	if not _on_at.has(layer):
		return
	_calm_for[layer] = float(_calm_for.get(layer, 0.0)) + TICK
	if _clock - float(_on_at[layer]) >= HOLD and float(_calm_for[layer]) >= RELEASE:
		_on_at.erase(layer)


## Foes at grips with the troops: in reach of one (or fighting), on the field.
func _engaged() -> int:
	var troops: Array = main.battlefield.get_warriors().filter(func(w): return w.is_active() and not w.is_emplacement())
	var n := 0
	for e in main.battlefield.get_enemies():
		if e.dead:
			continue
		if e.fighting:
			n += 1
			continue
		for w in troops:
			if e.position.distance_squared_to(w.position) < 70.0 * 70.0:
				n += 1
				break
	return n


## Severe pressure: the castle or an objective nearly fallen, or the army nearly gone with
## foes still coming.
func _pressure() -> bool:
	if main.rules.has_castle() and main.castle_max > 0.0 and main.castle_hp < main.castle_max * PRESSURE:
		return true
	for o in main.rules.objectives():
		if is_instance_valid(o) and o.max_hp > 0.0 and o.hp > 0.0 and o.hp < o.max_hp * PRESSURE:
			return true
	var army := 0
	for w in main.battlefield.get_warriors():
		if not w.is_emplacement() and w.is_active():
			army += 1
	_peak = maxi(_peak, army)
	return _peak >= 4 and army <= maxi(1, _peak / 4) and main.battlefield.get_enemies().size() >= 6
var _peak := 0   # the most troops standing this wave


func _boss_alive() -> bool:
	for e in main.battlefield.get_enemies():
		if e.boss and not e.dead:
			return true
	return false


func _wave_started() -> void:
	_since = 0.0
	_peak = 0
	_t = 0.0


func _reset() -> void:
	state = "prep"
	levels = {}
	_on_at.clear()
	_calm_for.clear()
	_boss = false
	_since = 0.0
	if main.audio != null:
		main.audio.set_state({}, FADE * 1.6)


func _boss_arrived() -> void:
	_boss = true
	_sting("boss")


func _breach() -> void:
	if not main.rules.battle_on():
		return
	_breach_until = _clock + 15.0
	_sting("breach")


## Plays a sting, unless one did lately or someone's talking (a story scene).
func _sting(name: String) -> void:
	if not enabled or main.audio == null or main.game_over or not main.started:
		return
	if main.hud != null and main.hud.story != null:
		return
	if _clock - float(_sting_at.get(name, -99.0)) < STING_GAP or _clock - _last_sting < ANY_STING_GAP:
		return
	if main.audio.play_sting("sting:" + name):
		_sting_at[name] = _clock
		_last_sting = _clock


## The battle is over: the music fades, and the region's people's cadence plays (the old
## victory / defeat sound if it isn't ready, or the music is off).
func finish(won: bool) -> void:
	_reset()
	if main.audio == null:
		return
	main.audio.set_track("")
	var fac: String = LineMusic.faction_of(main.battle_music)
	var piece := "cadence:%s:%s" % [fac, "win" if won else "lose"]
	if enabled and main.audio.play_sting(piece, 0.0):
		finished = piece
	else:
		finished = "victory" if won else "defeat"
		main.effects.sfx(finished)
