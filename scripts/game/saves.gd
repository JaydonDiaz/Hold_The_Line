extends RefCounted
## Battles kept to come back to (Classic, the Battle Modes, the Challenges): a battle is
## written down as it stands at any moment, wave and all, and taken up again from there.
## It's saved by itself (as each wave starts and ends, every AUTOSAVE seconds between, and
## as the game's put away or closed) and from the Menu button, and goes once the battle's
## over. Each battle has a file of its own in `dir`, so a new one never replaces another;
## the KEEP latest stay. The title screen's Continue lists them (hud.gd).
##
## Kept: gold, wave and its foes still to come, the castle and its upgrades, walls, troops
## (upgrades, orders, formations, records, the downed), graves, foes (kind, level, health,
## place), what the battle's rules count (rules.save_state), the challenge, the statistics
## and the next wave as scouted. Not kept: what's in the air that second (shots, smoke,
## spells, stuns, half-dug tunnels), and foes a Gravebinder raised. Places are kept on a field
## 640 wide, so a battle saved on a wide window opens on a narrow one.
## Not for the campaign (it keeps itself between battles), an Expedition's battles (the
## same), Freeplay or the Tutorial.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const Data = preload("res://scripts/data/data.gd")
const Barricade = preload("res://scripts/troops/barricade.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
const Grave = preload("res://scripts/troops/grave.gd")
const Wardrobe = preload("res://scripts/game/wardrobe.gd")
const Maps = preload("res://scripts/campaign/maps.gd")

const VERSION := 1
const KEEP := 7            # battles kept at once (the list's one page)
const AUTOSAVE := 15.0     # seconds (real ones) between saves while it's being fought
const EXT := ".battle"
const STORE := "hold_the_line_battle"   # (the web page's own copy of the battle it was closed on)
## main.gd's own state that's kept just as it is.
const MAIN_VARS := ["gold", "wave", "wave_active", "endless", "spawn_queue", "spawn_timer", "spawn_interval", "auto_play", "auto_timer",
	"deploying", "wave_clock", "gates_warned", "castle_warned", "castle_max", "band_due", "_foes_seen", "obj_hits", "wave_squads", "song_on", "last_priority"]
const WAVE_VARS := ["boss_spawned", "beat_best", "boss_down", "next_band"]
const STAT_VARS := ["by_kind", "gold_in", "gold_out", "castle_damage", "causes", "formations", "downed", "lost"]

static var dir := "user://battles" if Wardrobe.for_player() else ""   # ("" keeps none: tests, unless they name one of their own)
static var _looked := false   # (whether the page's copy has been looked for)
static var _page = null       # (the web page's going-away callback: kept, or it's freed)
static var _now = null        # the saves of the battle on screen

var main
var id := ""           # this battle's file
var _left := AUTOSAVE


func _init(m) -> void:
	main = m
	_now = self
	main.events.on("wave_started", func(_d): save.call_deferred())
	main.events.on("wave_cleared", func(_d): save.call_deferred())
	main.events.on("battle_over", func(_d): forget())
	if OS.has_feature("web") and _page == null and Wardrobe.for_player():
		# A phone's browser may drop a page it's put away, with no other word of it.
		_page = JavaScriptBridge.create_callback(func(_a):
			if _now != null:
				_now.put_away())
		JavaScriptBridge.get_interface("window").holdTheLineAway = _page
		JavaScriptBridge.eval("document.addEventListener('visibilitychange', function () { if (document.hidden) { window.holdTheLineAway(); } }); window.addEventListener('pagehide', function () { window.holdTheLineAway(); });", true)


# --- The files ---------------------------------------------------------------------------

static func _file(run: String) -> String:
	return dir.path_join(run + EXT)


## The battles kept, the latest first: each its header ({"id", "key", "name", "place",
## "difficulty", "wave", "troops", "at"}). What can't be read, or is from a later version of
## the game, is left out (and left alone).
static func list() -> Array:
	_look_back()
	var out := []
	if dir == "" or not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(EXT):
			var head := _read(f.trim_suffix(EXT), false)
			if not head.is_empty():
				out.append(head)
	out.sort_custom(func(a, b): return float(a["at"]) > float(b["at"]))
	return out


## Battle `run`'s header, or with `whole` everything kept of it ({} if it can't be read).
static func _read(run: String, whole: bool) -> Dictionary:
	if dir == "" or not FileAccess.file_exists(_file(run)):
		return {}
	var f := FileAccess.open(_file(run), FileAccess.READ)
	if f == null or f.get_length() < 16:
		return {}
	var head = _next(f)
	if not head is Dictionary or not (head.get("v") is int) or int(head["v"]) > VERSION or not (head.get("key") is String) or not (head.get("at") is float):
		return {}
	head["id"] = run
	if not whole:
		return head
	var body = _next(f)
	if not body is Dictionary or not body.get("main") is Dictionary:
		return {}
	body["head"] = head
	return body


## The next value stored in `f`, or null when what's there is cut short (asked for by its
## length first: a broken file would otherwise fill the log with errors).
static func _next(f: FileAccess):
	if f.get_position() + 4 > f.get_length():
		return null
	var n := f.get_32()
	if n < 4 or f.get_position() + n > f.get_length():
		return null
	f.seek(f.get_position() - 4)
	return f.get_var()


static func remove(run: String) -> void:
	if dir != "" and run != "" and FileAccess.file_exists(_file(run)):
		DirAccess.remove_absolute(_file(run))
		_drop_copy(run)


# --- Saving --------------------------------------------------------------------------------

## Whether this is a battle that's kept at all.
func kept() -> bool:
	return dir != "" and main.started and not main.game_over and not main.campaign and not main.freeplay and not main.tutorial \
			and main.expedition == null and not main.battle_id.begins_with("exp:")


## Whether it can be written down this moment: something's been done in it, and the field
## isn't changing under it.
func _can() -> bool:
	return kept() and is_instance_valid(main) and main.is_inside_tree() and main.rules.get("moving_on") != true and main.rules.get("over") != true \
			and (main.wave > 0 or main.stats.gold_out > 0) and (not main.rules.has_castle() or main.castle_hp > 0.0)


## Each frame the battle's on (real seconds, whatever the speed).
func tick(delta: float) -> void:
	_left -= delta / maxf(Engine.time_scale, 1.0)
	if _left <= 0.0:
		save()


## Writes the battle down; whether it did. (Written beside the last one, then put in its
## place: a save cut short never costs the one before it.)
func save() -> bool:
	_left = AUTOSAVE
	if not _can():
		return false
	if id == "":
		id = "%d_%04d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec() % 10000]
	DirAccess.make_dir_recursive_absolute(dir)
	var part := dir.path_join(id + ".part")
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(header())
	f.store_var(snapshot())
	var ok := f.get_error() == OK
	f.close()
	if not ok or DirAccess.rename_absolute(part, _file(id)) != OK:
		DirAccess.remove_absolute(part)
		return false
	for h in list().slice(KEEP):
		if h["id"] != id:
			remove(h["id"])
	return true


## The game's being put away or closed: saved now. On the web the files only reach the
## browser's storage on the game's next frame, and a page going away has none: so a copy goes
## straight into the page's own store, which is written at once (see take_back).
func put_away() -> void:
	if is_instance_valid(main) and save() and OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem('%s', '%s'); } catch (e) {}" % [STORE, carried(id)], true)


## Battle `run`'s file as one line of text.
static func carried(run: String) -> String:
	return run + "|" + Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(_file(run)))


## Puts a battle carried as text back among the files, unless the one there is as new;
## whether it did.
static func take_back(text: String) -> bool:
	var run := text.get_slice("|", 0)
	if dir == "" or not "|" in text or run == "" or not run.is_valid_filename():
		return false
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(_file("carried"), FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(Marshalls.base64_to_raw(text.get_slice("|", 1)))
	f.close()
	var new := _read("carried", true)
	var old := _read(run, false)
	if not new.is_empty() and (old.is_empty() or float(new["head"]["at"]) > float(old["at"])):
		return DirAccess.rename_absolute(_file("carried"), _file(run)) == OK
	DirAccess.remove_absolute(_file("carried"))
	return false


## On the web, as the game opens: what the page kept as it last went away.
static func _look_back() -> void:
	if _looked or not OS.has_feature("web") or dir == "":
		return
	_looked = true
	var text = JavaScriptBridge.eval("(function () { try { return localStorage.getItem('%s') || ''; } catch (e) { return ''; } })()" % STORE, true)
	if text is String and text != "":
		take_back(text)
		_drop_copy("")


## The page's copy isn't wanted any more (`run`: only if it's that battle's).
static func _drop_copy(run: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { if ((localStorage.getItem('%s') || '').indexOf('%s') === 0) { localStorage.removeItem('%s'); } } catch (e) {}" % [STORE, run, STORE], true)


## The battle's over: nothing to come back to.
func forget() -> void:
	remove(id)
	id = ""


func header() -> Dictionary:
	var key: String = main.difficulty + ("|" + main.classic_map if main.classic_map != "" else "")
	var name := "Classic"
	var place: String = Maps.get_map(main.classic_map).get("name", "The Meadow")
	if main.battle_id != "":
		key = "battle:%s:%s" % [main.battle_id, main.difficulty]
		name = str(main.mission.get("name", "Battle"))
		place = main.challenge.def.get("daily", "Challenge") if main.challenge != null else preload("res://scripts/mission/scenarios.gd").TYPES.get(main.mission.get("type", ""), {}).get("name", "")
	var grade: String = Data.DIFFICULTIES[main.difficulty]["name"]
	if main.challenge != null:
		grade = preload("res://scripts/mission/challenges.gd").grade(main.challenge.id)   # (as its own page puts it)
	return {"v": VERSION, "key": key, "name": name, "grade": grade, "place": place, "difficulty": main.difficulty, "wave": main.wave, "held": main.waves.waves_survived(),
		"troops": main.battlefield.get_warriors().filter(func(w): return not w.is_emplacement() and not w.summoned and w.clone_of == null).size(),
		"at": Time.get_unix_time_from_system()}


# --- What's written ---------------------------------------------------------------------------

## The plain values among `o`'s own variables (numbers, words, yes or no, a point, the state
## of its dice).
static func pack(o: Object) -> Dictionary:
	var out := {}
	for p in o.get_property_list():
		if not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var v = o.get(p["name"])
		if typeof(v) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING]:
			out[p["name"]] = v
		elif v is RandomNumberGenerator:
			out[p["name"]] = {"dice": v.state}
	return out


static func unpack(o: Object, d: Dictionary) -> void:
	for k in d:
		if not k in o:
			continue
		var v = o.get(k)
		if v is RandomNumberGenerator and d[k] is Dictionary:
			v.state = int(d[k].get("dice", v.state))
		elif typeof(v) == typeof(d[k]):
			o.set(k, d[k])


## A copy of `v` with anything that isn't plain data left out.
static func plain(v):
	if v is Dictionary:
		var out := {}
		for k in v:
			if typeof(k) != TYPE_OBJECT and typeof(v[k]) != TYPE_OBJECT and typeof(v[k]) != TYPE_CALLABLE:
				out[k] = plain(v[k])
		return out
	if v is Array:
		return v.filter(func(x): return typeof(x) != TYPE_OBJECT).map(func(x): return plain(x))
	return v


func _k() -> float:
	return main.FIELD_W / 640.0


func _in(p: Vector2) -> Vector2:
	return Vector2(p.x / _k(), p.y)


func _out(p: Vector2) -> Vector2:
	return Vector2(p.x * _k(), p.y)


func _area_in(r: Rect2) -> Rect2:
	return Rect2(_in(r.position), _in(r.size))


func _area_out(r: Rect2) -> Rect2:
	return Rect2(_out(r.position), _out(r.size))


## A troop or an objective by its number in its list ([] for neither).
func _ref(x, troops: Array) -> Array:
	if x == null or not is_instance_valid(x):
		return []
	if troops.has(x):
		return ["troop", troops.find(x)]
	var i: int = main.rules.objectives().find(x)
	return ["objective", i] if i >= 0 else []


func _deref(r, troops: Array):
	if not r is Array or r.size() != 2:
		return null
	var from: Array = troops if r[0] == "troop" else main.rules.objectives()
	var i := int(r[1])
	return from[i] if i >= 0 and i < from.size() else null


func snapshot() -> Dictionary:
	var troops: Array = main.warrior_layer.get_children().filter(func(w): return not w.is_queued_for_deletion() and not w.summoned and w.clone_of == null and not w.from_allies())
	var m := {}
	for v in MAIN_VARS:
		m[v] = plain(main.get(v))
	# (The Engineers' repair is taken as done: it's paid for.)
	m["castle_hp"] = minf(main.castle_max, main.castle_hp + float(main.castle_ctl.repair_job.get("left", 0.0)))
	var orders := {}
	for kind in main.last_orders:
		orders[kind] = plain(main.last_orders[kind])
		orders[kind]["guard_area"] = _area_in(orders[kind].get("guard_area", Rect2()))
	m["last_orders"] = orders
	var out := {"main": m, "map": main.map_id, "waves": _some(main.waves, WAVE_VARS), "stats": _some(main.stats, STAT_VARS),
		"events": main.events.counts.duplicate(), "scouts": {"salt": main.intel.salt, "preview": plain(main.intel.preview)},
		"service": {"next_id": main.service.next_id, "dice": main.service.rng.state, "fallen": plain(main.service.fallen), "promotions": plain(main.service.promotions)},
		"castle": {"owned": main.powers.owned.duplicate(), "tiers": main.powers.tiers.duplicate(), "cooldown": main.powers.cooldown.duplicate(), "rally_left": main.powers.rally_left},
		"troops": troops.map(func(w): return _troop(w, troops)), "walls": [], "graves": [], "foes": [], "formations": [], "links": []}
	for b in main.wall_layer.get_children():
		if not b.is_queued_for_deletion():
			out["walls"].append({"a": _in(b.seg_a()), "b": _in(b.seg_b()), "hp": b.hp / maxf(b.max_hp, 1.0), "tiers": b.tiers.duplicate(), "spent": b.spent,
				"built": b.built_length, "rubble": b.rubble_left, "last_path": b.last_path, "log": b.upgrade_log.duplicate()})
	for g in main.battlefield.get_graves():
		if not g.is_queued_for_deletion():
			out["graves"].append({"kind": g.kind, "tiers": g.tiers.duplicate(), "at": _in(g.position), "wave": g.fell_wave, "rebuyable": g.rebuyable, "replaced": g.replaced})
	for e in main.enemy_layer.get_children():
		if e.is_queued_for_deletion() or e.dead or e.corrupted:
			continue
		out["foes"].append({"kind": e.kind, "level": e.level, "hp": e.hp / maxf(e.max_hp, 1.0), "at": _in(e.position), "elites": e.elites.duplicate(),
			"rune": e.rune_hp, "goal": _ref(e.goal, troops)})
	for f in main.formation_ctl.formations:
		out["formations"].append({"id": f.id, "layout": f.layout, "facing": f.facing, "anchor": _in(f.anchor), "follow": _ref(f.follow, troops),
			"slots": f.members().filter(func(w): return troops.has(w)).map(func(w): return [troops.find(w), f.slots[w]])})
	for g in troops:
		if g.kind == "gateway":
			var o = main.gateways.linked(g)
			if o != null and troops.find(g) < troops.find(o):
				out["links"].append([troops.find(g), troops.find(o)])
	out["rules"] = main.rules.save_state(troops)
	if main.challenge != null:
		out["challenge"] = {"hired": main.challenge.hired.values(), "fielded": main.challenge.fielded.duplicate(), "time": main.challenge.time}
	if not main.contracts.contract.is_empty() or not main.contracts.mercs.is_empty():
		out["contracts"] = pack(main.contracts)
	if not main.bells.towers.is_empty():
		out["bells"] = main.bells.towers.map(func(b): return int(b["rung_wave"]))
	if main.hazards.active():
		out["ice"] = main.hazards.ice.map(func(p): return plain(p))
		out["blizzard"] = [main.hazards.gust_in, main.hazards.gust_left, main.hazards.warned]
	if main.terrain.active():
		out["terrain"] = {"feats": main.terrain.feats.map(_feature), "blockers": main.terrain.blockers.duplicate()}
	return out


static func _some(o: Object, names: Array) -> Dictionary:
	var out := {}
	for n in names:
		out[n] = plain(o.get(n))
	return out


## A piece of the map's terrain as it is now (its tuning, "k", comes from the game).
func _feature(f: Dictionary) -> Dictionary:
	var d: Dictionary = plain(f)
	d.erase("k")
	return d


func _troop(w, troops: Array) -> Dictionary:
	var rec: Dictionary = main.rules._unit_record(w)
	rec.erase("formation")   # (kept with the formations, whole)
	var x := {"at": _in(w.position), "post": _in(w.post), "hp": w.hp / maxf(w.max_hp, 1.0), "call_help": w.call_help, "answer": w.answer, "down": w.down_timer,
		"independent": w.independent, "last_path": w.last_path, "hauls_done": w.hauls_done, "protect": _ref(w.protect, troops),
		"anchor": _ref(w.anchor, troops), "anchor_off": _in(w.anchor_off), "wards": w.wards.map(func(o): return _ref(o, troops))}
	if w.guard_area.has_area():
		x["area"] = _area_in(w.guard_area)
	if w.fallback_post != Vector2.INF:
		x["fallback"] = _in(w.fallback_post)
	if w.garrison != null and is_instance_valid(w.garrison):
		x["tower"] = troops.find(w.garrison)
	if w.soldier != null:
		var s = w.soldier
		x["service"] = {"battle": s.battle.duplicate(), "battle_xp": s.battle_xp, "steady_xp": s.steady_xp, "promoted_from": s.promoted_from, "cause": s.cause, "battle_deeds": s.battle_deeds.duplicate()}
	rec["now"] = x
	return rec


# --- Taking it up again ----------------------------------------------------------------------

## Battle `run`, from the title screen: set up as any battle of its kind, then put back as it
## stood. False if it can't be read.
func resume(run: String) -> bool:
	var d := _read(run, true)
	if d.is_empty():
		return false
	main.missions._on_mode_chosen(d["head"]["key"])
	if not main.started:
		return false
	id = run
	restore(d)
	return true


func restore(d: Dictionary) -> void:
	var m: Dictionary = d["main"]
	if str(d.get("map", main.map_id)) != main.map_id:
		main.rules.change_field(str(d["map"]))   # (a convoy or a retreat further down its road)
	_clear_field()
	for v in MAIN_VARS:
		if m.has(v) and typeof(m[v]) == typeof(main.get(v)):
			main.set(v, m[v])
	for v in d.get("waves", {}):
		main.waves.set(v, d["waves"][v])
	main.castle_hp = clampf(float(m.get("castle_hp", main.castle_max)), 1.0, main.castle_max)
	for kind in m.get("last_orders", {}):
		var o: Dictionary = m["last_orders"][kind]
		o["guard_area"] = _area_out(o.get("guard_area", Rect2()))
		main.last_orders[kind] = o
	_castle(d.get("castle", {}))
	_ground(d)
	main.rules.load_state(d.get("rules", {}), [])   # (its objectives first: foes and troops go by them)
	var troops := _troops(d)
	for b in d.get("walls", []):
		_wall(b)
	main.battlefield.walls_changed()
	for g in d.get("graves", []):
		_grave(g)
	for e in d.get("foes", []):
		_foe(e, troops)
	main.rules.load_state(d.get("rules", {}), troops)   # (again: putting the foes on counts for some rules)
	for v in MAIN_VARS:
		if v in ["band_due", "gold"] and m.has(v):
			main.set(v, m[v])
	var s: Dictionary = d.get("service", {})
	main.service.next_id = maxi(main.service.next_id, int(s.get("next_id", 0)))
	main.service.rng.state = int(s.get("dice", main.service.rng.state))
	main.service.fallen = s.get("fallen", [])
	main.service.promotions = s.get("promotions", [])
	for v in d.get("stats", {}):
		main.stats.set(v, d["stats"][v])
	main.stats._last_gold = -1
	main.events.counts = d.get("events", {})
	main.intel.salt = int(d.get("scouts", {}).get("salt", main.intel.salt))
	main.intel.preview = d.get("scouts", {}).get("preview", {})
	if main.challenge != null and d.has("challenge"):
		var c: Dictionary = d["challenge"]
		main.challenge.hired = {}
		for i in (c["hired"] as Array).size():
			main.challenge.hired[-1 - i] = c["hired"][i]   # (only how many, and of what, matter)
		main.challenge.fielded = c["fielded"]
		main.challenge.time = float(c["time"])
	if d.has("contracts"):
		unpack(main.contracts, d["contracts"])
	main.paths.invalidate()
	main.battlefield.warriors_changed()
	main.battlefield.enemies_changed()
	main.hud.foe_queue.clear()
	if main.auto_play and not main.forced_auto:
		main.auto_timer = maxf(main.auto_timer, main.AUTO_DELAY)
	# Back in the middle of it, with time to look round: it goes on when the player says so.
	if main.wave_active or main.auto_play:
		main.modes.set_paused(true)
		main.hud.show_message("Wave %d: press > to go on" % main.wave)
	else:
		main.hud.show_message("Welcome back")


## Whatever the battle's own start put out, off the field: what was saved takes its place.
func _clear_field() -> void:
	for layer in [main.enemy_layer, main.warrior_layer, main.wall_layer, main.grave_layer, main.corpse_layer, main.fx_layer]:
		for n in layer.get_children():
			if layer == main.enemy_layer:
				n.dead = true
			layer.remove_child(n)
			n.queue_free()
	main.missions.temp_allies.clear()
	main.formation_ctl.formations.clear()
	main.groups.control.clear()
	main.bands.clear()
	main.spawn_queue.clear()
	main.fallen = []
	main.battlefield.enemies_changed()
	main.battlefield.warriors_changed()
	main.battlefield.walls_changed()


func _castle(c: Dictionary) -> void:
	main.powers.owned = c.get("owned", {})
	var tiers: Array = c.get("tiers", [])
	for p in mini(tiers.size(), main.powers.tiers.size()):
		main.powers.tiers[p] = clampi(int(tiers[p]), 0, (Data.CASTLE_PATHS[p]["tiers"] as Array).size())
	main.powers.cooldown = c.get("cooldown", {})
	main.powers.rally_left = float(c.get("rally_left", 0.0))
	if main.rules.has_castle():
		main.powers._post_guards()


## The ground itself: broken ice, felled boulders, raised bridges, bells rung.
func _ground(d: Dictionary) -> void:
	var ice: Array = d.get("ice", [])
	for i in mini(ice.size(), main.hazards.ice.size()):
		main.hazards.ice[i].merge(ice[i], true)
		if ice[i]["state"] == "broken":
			main.hazards.raw["terrain"][main.hazards.ice[i]["i"]]["kind"] = "water"
	if not ice.is_empty():
		main.paths.set_map(main.hazards.raw)
	if d.has("blizzard"):
		main.hazards.gust_in = d["blizzard"][0]
		main.hazards.gust_left = d["blizzard"][1]
		main.hazards.warned = d["blizzard"][2]
	if d.has("terrain") and main.terrain.active():
		for f in d["terrain"]["feats"]:
			var now: Dictionary = main.terrain.feat(str(f.get("id", "")))
			if not now.is_empty():
				now.merge(f, true)
		var was: Dictionary = main.terrain.blockers
		main.terrain.blockers = d["terrain"]["blockers"]
		if not was.is_empty() or not main.terrain.blockers.is_empty():
			main.terrain._rebuild()
	var rung: Array = d.get("bells", [])
	if not rung.is_empty():
		main.bells._gather()
		for i in mini(rung.size(), main.bells.towers.size()):
			main.bells.towers[i]["rung_wave"] = int(rung[i])


## The troops back at their posts; returns them in the order they were kept (null for any
## the game no longer has).
func _troops(d: Dictionary) -> Array:
	var recs: Array = d.get("troops", [])
	var out := []
	for rec in recs:
		var w = main.rules._make_unit(rec)
		out.append(w)
		if w == null:
			continue
		var x: Dictionary = rec.get("now", {})
		w.post = _out(x["post"])
		w.position = _out(x["at"])
		w.fitted_post = Vector2.INF
		w.call_help = bool(x["call_help"])
		w.answer = str(x["answer"])
		w.independent = bool(x["independent"])
		w.last_path = int(x["last_path"])
		w.hauls_done = int(x["hauls_done"])
		w.anchor_off = _out(x["anchor_off"])
		w.guard_area = _area_out(x["area"]) if x.has("area") else Rect2()
		if x.has("fallback"):
			w.fallback_post = _out(x["fallback"])
		if x.has("service") and w.soldier != null:
			var s: Dictionary = x["service"]
			for v in s:
				w.soldier.set(v, s[v])
		if not w.broken:
			w.hp = w.max_hp * clampf(float(x["hp"]), 0.0, 1.0)
			if float(x["down"]) > 0.0:
				w.down_timer = float(x["down"])
				w.down_for = 5.0   # (already lying there)
			elif w.hp <= 0.0:
				w.hp = 1.0
	for i in out.size():
		var w = out[i]
		if w == null:
			continue
		var x: Dictionary = recs[i].get("now", {})
		w.anchor = _deref(x["anchor"], out)
		w.protect = _deref(x["protect"], out)
		w.wards = (x["wards"] as Array).map(func(r): return _deref(r, out)).filter(func(o): return o != null)
		var t = _deref(["troop", int(x.get("tower", -1))], out)
		if t != null and t.kind == "tower":
			w.enter_tower(t)
	for f in d.get("formations", []):
		var form = null
		for pair in f["slots"]:
			var w = _deref(["troop", pair[0]], out)
			if w == null:
				continue
			main.formation_ctl.join_formation(w, {"id": f["id"], "layout": f["layout"], "facing": [f["facing"].x, f["facing"].y], "slot": [pair[1].x, pair[1].y]})
			form = main.formation_ctl.formation_of(w)
		if form != null:
			form.anchor = _out(f["anchor"])
			form.follow = _deref(f["follow"], out)
	for pair in d.get("links", []):
		var a = _deref(["troop", pair[0]], out)
		var b = _deref(["troop", pair[1]], out)
		if a != null and b != null:
			main.gateways._link[a.get_instance_id()] = b
			main.gateways._link[b.get_instance_id()] = a
	main.battlefield.warriors_changed()
	main.gateways._list = main.gateways._working()   # (else they'd count as unlinked till its next look round)
	return out


func _wall(d: Dictionary) -> void:
	var a := _out(d["a"])
	var b := _out(d["b"])
	var wall := Barricade.new()
	wall.half = (b - a) / 2.0
	wall.setup("barricade", Data.WARRIORS["barricade"], main, (a + b) / 2.0)
	wall.spent = int(d["spent"])
	wall.tiers = (d["tiers"] as Array).duplicate()
	wall.last_path = int(d["last_path"])
	wall.upgrade_log = d["log"]
	wall.built_length = float(d["built"])
	wall._apply_upgrades()
	wall.hp = wall.max_hp * clampf(float(d["hp"]), 0.0, 1.0)
	wall.rubble_left = float(d["rubble"])
	wall.position = wall.post
	main.wall_layer.add_child(wall)


func _grave(d: Dictionary) -> void:
	if not Data.WARRIORS.has(d["kind"]):
		return
	var w := Warrior.new()   # (who lies there, for the stone: never on the field)
	w.setup(d["kind"], Data.WARRIORS[d["kind"]], main, _out(d["at"]))
	w.tiers = (d["tiers"] as Array).duplicate()
	w._apply_upgrades()
	w.position = w.post
	var g := Grave.new()
	g.setup_from(w)
	g.fell_wave = int(d["wave"])
	g.rebuyable = bool(d["rebuyable"])
	g.replaced = bool(d["replaced"])
	g.age = 10.0
	main.grave_layer.add_child(g)
	w.free()


func _foe(d: Dictionary, troops: Array) -> void:
	if not Data.ENEMIES.has(d["kind"]):
		return
	var n: int = main.enemy_layer.get_child_count()
	main.waves._spawn_enemy(d["kind"], int(d["level"]), _out(d["at"]), -1, d["elites"])
	if main.enemy_layer.get_child_count() <= n:
		return
	var e = main.enemy_layer.get_child(-1)
	e.hp = maxf(1.0, e.max_hp * clampf(float(d["hp"]), 0.0, 1.0))
	e.rune_hp = float(d["rune"])
	e.goal = _deref(d["goal"], troops)
