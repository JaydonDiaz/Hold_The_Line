extends RefCounted
## One soldier's identity and service record: a name, when they joined, what they've
## done, their veterancy. Kept on the troop (`warrior.soldier`), carried with it through an
## operation's fields and checkpoints (rules._unit_record), and kept while it's downed and
## revived. A soldier lost for good is gone, record and all (game/service.gd keeps a last
## copy of the fallen for the battle report).
##
## Emplacements have a record too (their battle stats), but no name and no ranks.

const VD = preload("res://scripts/data/veterancy_data.gd")

const STAT_KEYS := ["kills", "damage", "absorbed", "healed", "revives", "downed", "revived", "waves", "battles", "status", "intercepts"]

var id := 0                 # unique in this battle (and kept in records)
var kind := ""
var name := ""
var veteran := true         # a soldier who ranks up (the ten troops); false for emplacements
var joined := ""            # "Wave 3", "Ashwatch: The First Night"...
var xp := 0.0
var rank := 0
var stats := {}             # STAT_KEYS -> number, over the soldier's whole service
var deeds: Array = []       # accomplishments, in order (VD.DEEDS lines filled in)
var deed_keys := {}         # which DEEDS have been had (once each)
var battle := {}            # STAT_KEYS -> number, this battle only (the battle report)
var battle_xp := 0.0
var steady_xp := 0.0        # XP from steady deeds this wave (VD.STEADY_CAP)
var promoted_from := -1     # rank at the start of this battle (the report shows promotions)
var cause := ""             # what brought them down last (the report's causes of death)
var battle_deeds: Array = []   # deeds had this battle (the report)


func _init() -> void:
	for k in STAT_KEYS:
		stats[k] = 0.0
		battle[k] = 0.0


func add(stat: String, amount: float) -> void:
	stats[stat] = float(stats.get(stat, 0.0)) + amount
	battle[stat] = float(battle.get(stat, 0.0)) + amount


func rank_name() -> String:
	return VD.RANKS[rank]["name"] if veteran else ""


## XP still to go to the next rank, and how far along (0-1). [0, 1] at Legendary.
func next_rank_progress() -> Array:
	if rank >= VD.RANKS.size() - 1:
		return [0.0, 1.0]
	var a: float = VD.RANKS[rank]["xp"]
	var b: float = VD.RANKS[rank + 1]["xp"]
	return [b - xp, clampf((xp - a) / maxf(b - a, 1.0), 0.0, 1.0)]


func add_deed(key: String, arg := "") -> bool:
	if deed_keys.has(key):
		return false
	deed_keys[key] = true
	var line: String = VD.DEEDS.get(key, key)
	deeds.append(line % arg if "%s" in line else line)
	battle_deeds.append(deeds[deeds.size() - 1])
	return true


## The service record as lines of text (the troop's card, the army overview).
func record_lines() -> Array:
	var out := []
	if veteran:
		var p := next_rank_progress()
		out.append("%s  -  %s%s" % [name, rank_name(), ("" if rank >= VD.LEGENDARY else "  (%d XP to %s)" % [ceili(p[0]), VD.RANKS[rank + 1]["name"]])])
	out.append("Joined: %s" % joined)
	var bits := []
	for pair in [["kills", "kills"], ["damage", "damage dealt"], ["absorbed", "damage taken"], ["healed", "healed"],
			["revives", "revives"], ["intercepts", "intercepts"], ["status", "effects applied"], ["downed", "times downed"],
			["waves", "waves held"]]:
		var v: float = stats.get(pair[0], 0.0)
		if v >= 1.0:
			bits.append("%s %s" % [_num(v), pair[1]])
	if not bits.is_empty():
		out.append(", ".join(bits))
	if not deeds.is_empty():
		out.append("Deeds: " + "; ".join(deeds.slice(maxi(0, deeds.size() - 3))))
	return out


static func _num(v: float) -> String:
	return "%.1fk" % (v / 1000.0) if v >= 10000.0 else str(roundi(v))


func to_save() -> Dictionary:
	return {"id": id, "kind": kind, "name": name, "veteran": veteran, "joined": joined, "xp": xp, "rank": rank,
			"stats": stats.duplicate(), "deeds": deeds.duplicate(), "deed_keys": deed_keys.keys()}


## A record back from its saved form; anything missing or odd gets a sensible default
## (records from before veterancy have none at all: the troop gets a fresh one instead).
static func from_save(d: Dictionary):
	var s = load("res://scripts/troops/soldier.gd").new()
	s.id = int(d.get("id", 0))
	s.kind = str(d.get("kind", ""))
	s.name = str(d.get("name", ""))
	s.veteran = bool(d.get("veteran", VD.is_veteran_kind(s.kind)))
	s.joined = str(d.get("joined", ""))
	s.xp = maxf(0.0, float(d.get("xp", 0.0)))
	s.rank = VD.rank_of(s.xp) if s.veteran else 0
	var st = d.get("stats", {})
	if st is Dictionary:
		for k in STAT_KEYS:
			if st.get(k) is float or st.get(k) is int:
				s.stats[k] = float(st[k])
	var dl = d.get("deeds", [])
	if dl is Array:
		for x in dl:
			if x is String:
				s.deeds.append(x)
	var dk = d.get("deed_keys", [])
	if dk is Array:
		for x in dk:
			if x is String:
				s.deed_keys[x] = true
	s.promoted_from = s.rank
	return s
