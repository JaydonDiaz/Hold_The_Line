extends RefCounted
## Achievements (achievements_data.gd): earned once, kept in user://achievements.cfg (with a
## version; "" in tests: only for this run), told in the corner when earned, listed on the
## Medals board. Only for show: nothing here changes how a battle goes.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const AD = preload("res://scripts/data/achievements_data.gd")
const VD = preload("res://scripts/data/veterancy_data.gd")
const VERSION := 1

var main
var path := "user://achievements.cfg"
var earned := {}       # id -> unix time earned
var just: Array = []   # earned this battle (the end screen and tests)


func _init(m) -> void:
	main = m
	if not Campaign.base_path == "user://campaign.cfg":
		path = ""   # (a test, on a save of its own: the player's achievements are left alone)
	_load()
	main.events.on("promoted", func(d): _promoted(d))
	main.events.on("formation_long", func(_d): grant("held_line"))
	main.events.on("focus_kill", func(_d): grant("focus"))
	main.events.on("boss_down", func(d): _boss(d))
	main.events.on("battle_over", func(d): _battle_over(bool(d.get("won", false))))


func _load() -> void:
	earned = {}
	if path == "" or not FileAccess.file_exists(path):
		return
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	for id in cf.get_section_keys("earned") if cf.has_section("earned") else []:
		if AD.LIST.has(id):
			earned[id] = int(cf.get_value("earned", id, 0))


func set_path(p: String) -> void:
	path = p
	_load()


func has(id: String) -> bool:
	return earned.has(id)


func grant(id: String) -> bool:
	if earned.has(id) or not AD.LIST.has(id):
		return false
	earned[id] = int(Time.get_unix_time_from_system())
	just.append(id)
	if path != "":
		var cf := ConfigFile.new()
		cf.load(path)
		cf.set_value("meta", "version", VERSION)
		cf.set_value("earned", id, earned[id])
		cf.save(path)
	main.events.emit("achievement", {"id": id, "name": AD.LIST[id]["name"]})
	return true


func _promoted(d: Dictionary) -> void:
	if int(d.get("rank", 0)) >= VD.LEGENDARY:
		grant("legend")
	var vets: Array = main.battlefield.get_warriors().filter(func(w): return w.soldier != null and w.soldier.rank >= 2 and w.is_active())
	if vets.size() >= 5:
		grant("old_guard")


func _boss(d: Dictionary) -> void:
	var k: String = d.get("kind", "")
	if k.begins_with("ogre_king") or k == "ogre_unbound":
		grant("kingslayer")
	elif k == "ash_marshal":
		grant("ashfall")


func _battle_over(won: bool) -> void:
	if main.freeplay or main.tutorial:
		return
	var survived: int = main.waves.waves_survived()
	if not main.campaign and main.battle_id == "":
		if survived >= 20:
			grant("wave20")
		if survived >= 50:
			grant("wave50")
	if not won:
		return
	if main.campaign:
		grant("first_light")
		if Campaign.beacon_count() > 0:
			grant("beacon")
		if Campaign.fully_united():
			grant("united")
	var long: bool = survived >= 5 or main.campaign
	if long and main.stats.lost == 0:
		grant("none_lost")
	if long and main.stats.downed == 0:
		grant("flawless")
	var kinds := {}
	for w in main.battlefield.get_warriors():
		if VD.is_veteran_kind(w.kind) and not w.summoned and w.clone_of == null and not w.from_allies():
			kinds[w.kind] = int(kinds.get(w.kind, 0)) + 1
	if int(kinds.get("bard", 0)) >= 4:
		grant("chorus")
	if kinds.size() >= 10:
		grant("mixed")
	if long and not kinds.is_empty() and kinds.keys().all(func(k): return k in ["swordsman", "pikeman", "assassin", "martial"]):
		grant("steel")
