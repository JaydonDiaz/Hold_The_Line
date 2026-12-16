extends RefCounted
## Freeplay's sandbox: custom waves and test controls.
##
## A custom wave is a list of entries, each {"kind", "count", "level", "at", "elite"} ("at":
## "top" anywhere along the top, "left", "centre", "right"; "elite": an elite modifier's id,
## or "" for none: older saves have none, and read as plain), sent `interval` seconds apart, as one
## warband or not, with a blizzard or not. Kept in user://custom_waves.cfg by slot ("1"-"3";
## "" path in tests: kept only for the battle), with a version, read leniently.
##
## Test controls: promote the selected troops to a rank, revive and heal everyone, hold the
## enemies still (to see what a build does to them), and a running count of damage dealt.
## And the battlefield: the open meadow, or a region's map with its terrain (set_field).
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const Data = preload("res://scripts/data/data.gd")
const EliteData = preload("res://scripts/data/elites_data.gd")
const VD = preload("res://scripts/data/veterancy_data.gd")
const Maps = preload("res://scripts/campaign/maps.gd")
const TD = preload("res://scripts/data/terrain_data.gd")
const VERSION := 1
const PLACES := ["top", "left", "centre", "right"]
const MAX_ENTRIES := 8
const MAX_COUNT := 60

var main
var path := "user://custom_waves.cfg"
var entries: Array = [{"kind": "goblin", "count": 10, "level": 5, "at": "top"}]
var interval := 0.6
var warband := false
var blizzard := false
var hold_still := false
var field := ""              # the Sandbox's battlefield: "" the open meadow, else a map id (terrain_data FIELDS)
var queue: Array = []        # [seconds until, kind, level, at (Vector2 or null), band id, elites]
var _mem := {}


func _init(m) -> void:
	main = m
	if not Campaign.base_path == "user://campaign.cfg":
		path = ""   # (a test, on a save of its own: the player's waves are left alone)


func config() -> Dictionary:
	return {"version": VERSION, "entries": entries.duplicate(true), "interval": interval, "warband": warband, "blizzard": blizzard}


## A configuration put back, with anything wrong in it dropped or defaulted.
func set_config(d: Dictionary) -> void:
	var es := []
	for e in d.get("entries", []):
		if not e is Dictionary or not Data.ENEMIES.has(str(e.get("kind", ""))):
			continue
		es.append({"kind": str(e["kind"]), "count": clampi(int(e.get("count", 1)), 1, MAX_COUNT),
				"level": clampi(int(e.get("level", 1)), 1, 60), "at": str(e.get("at", "top")) if PLACES.has(str(e.get("at", "top"))) else "top",
				"elite": str(e.get("elite", "")) if EliteData.ELITES.has(str(e.get("elite", ""))) else ""})
	entries = es.slice(0, MAX_ENTRIES)
	interval = clampf(float(d.get("interval", 0.6)), 0.1, 5.0)
	warband = bool(d.get("warband", false))
	blizzard = bool(d.get("blizzard", false))


func save(slot: String) -> void:
	_mem[slot] = config()
	if path == "":
		return
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value("meta", "version", VERSION)
	cf.set_value("waves", slot, config())
	cf.save(path)


func load_slot(slot: String) -> bool:
	var d = _mem.get(slot)
	if path != "" and FileAccess.file_exists(path):
		var cf := ConfigFile.new()
		if cf.load(path) == OK and cf.has_section_key("waves", slot):
			d = cf.get_value("waves", slot)
	if not d is Dictionary:
		return false
	set_config(d)
	return true


func add_entry() -> void:
	if entries.size() < MAX_ENTRIES:
		entries.append({"kind": "orc", "count": 5, "level": 5, "at": "top"})


## Sends the custom wave: each entry's foes, one after another, `interval` apart (as one
## warband if so set: it forms up and comes on together). A blizzard blows in if set.
func send() -> int:
	if not main.freeplay or main.game_over:
		return 0
	var band := -1
	if warband:
		band = main.waves.next_band
		main.waves.next_band += 1
	var t := 0.0
	var n := 0
	for e in entries:
		for i in int(e["count"]):
			queue.append([t, e["kind"], int(e["level"]), _spot(str(e["at"]), e["kind"]), band, [e["elite"]] if str(e.get("elite", "")) != "" else []])
			t += interval
			n += 1
			if band >= 0:
				main.band_due[band] = int(main.band_due.get(band, 0)) + 1
	_set_blizzard(blizzard)
	main.hud.show_message("Custom wave: %d foes" % n)
	return n


func _spot(at: String, kind: String):
	var r: float = Data.ENEMIES[kind]["radius"]
	match at:
		"left":
			return Vector2(main.FIELD_W * 0.15, -r)
		"centre":
			return Vector2(main.FIELD_W * 0.5, -r)
		"right":
			return Vector2(main.FIELD_W * 0.85, -r)
	return null


func _set_blizzard(on: bool) -> void:
	if on and main.hazards.blizzard.is_empty():
		main.hazards.blizzard = {"first": 4.0, "every": 30.0, "length": 10.0, "warn": 3.0}
		main.hazards.gust_in = 4.0
		main.hazards.visible = true
	elif not on and not main.hazards.blizzard.is_empty() and main.mission.get("weather", {}).is_empty():
		main.hazards.blizzard = {}
		main.gust = 0.0


var _still_t := 0.0


func tick(delta: float) -> void:
	if hold_still:
		_still_t -= delta
		if _still_t <= 0.0:
			_still_t = 0.25
			_still(main.battlefield.get_enemies())   # (whatever's come on since, too)
	if queue.is_empty():
		return
	for q in queue:
		q[0] -= delta
	while not queue.is_empty() and queue[0][0] <= 0.0 and not main.battlefield.crowded():
		var q: Array = queue.pop_front()
		main.waves._spawn_enemy(q[1], q[2], q[3], q[4], q[5] if q.size() > 5 else [])
		if hold_still:
			_still(main.battlefield.get_enemies())


## Test controls.
func promote(units: Array, rank: int) -> void:
	for w in units:
		var s = main.service.soldier_of(w)
		if s == null or not s.veteran:
			continue
		s.xp = float(VD.RANKS[rank]["xp"])
		s.rank = rank
		main.service._apply_rank(w, true)
	main.hud.show_message("Made %s" % VD.RANKS[rank]["name"])


func restore_all() -> void:
	for w in main.battlefield.get_warriors():
		if w.down_timer > 0.0:
			w.revived(1.0)
		elif w.is_active():
			w.hp = w.max_hp


## The battlefield to try things on: the open meadow (""), or a region's map with its terrain
## on (scripts/field/terrain.gd). Troops standing where the ground is now blocked are moved
## to open ground; the foes on the field stay.
func set_field(id: String) -> void:
	if id != "" and not TD.FIELDS.has(id):
		return
	field = id
	main.map_id = id
	main.terrain_open = id != ""
	var map: Dictionary = Maps.get_map(id)
	main.paths.set_map(map)
	main.paths.invalidate()
	main.hazards.setup(main, map, main.mission)
	main.bells.setup(main, main.mission, map)
	main.conduits.setup(main, map)
	main.terrain.setup(main, id)
	main.castle.set_style(map.get("castle", "keep"))
	main.drawing._repaint_ground()
	for w in main.battlefield.get_warriors():
		if w.is_emplacement():
			continue
		if not main.paths.troop_can_stand(w.position):
			w.position = main.paths.open_spot(w.position)
		if not main.paths.troop_can_stand(w.post):
			w.set_post(main.paths.open_spot(w.post))
	main.battlefield.warriors_changed()


## The battlefields the Sandbox offers: [id, name], the open meadow first.
static func fields() -> Array:
	var out := [["", "Open meadow"]]
	for id in TD.FIELDS:
		out.append([id, str(Maps.get_map(id).get("name", id))])
	return out


func set_hold_still(on: bool) -> void:
	hold_still = on
	_still(main.battlefield.get_enemies())


func _still(es: Array) -> void:
	for e in es:
		if hold_still:
			if not e.has_meta("sandbox_speed"):
				e.set_meta("sandbox_speed", e.speed)
			e.speed = 0.0
		elif e.has_meta("sandbox_speed"):
			e.speed = float(e.get_meta("sandbox_speed"))
			e.remove_meta("sandbox_speed")
