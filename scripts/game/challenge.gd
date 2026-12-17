extends RefCounted
## A Challenge mode battle's restrictions, enforced in play (the challenges themselves are in
## scripts/mission/challenges.gd): what may be hired, built and used, how much gold comes in,
## whom the enemy hunts, what loses it at once and what a win needs; then its record and
## medal at the end. `main.challenge` is null in every other battle, so none of this touches
## Classic, Freeplay, the Tutorial, the campaign or the Battle Modes.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const CH = preload("res://scripts/mission/challenges.gd")
const Data = preload("res://scripts/data/data.gd")
const Share = preload("res://scripts/ui/share.gd")

var main
var id := ""
var def := {}            # its definition (challenges.gd: one of the ten, or a generated one)
var rules := {}
var hired := {}          # instance id -> kind: every troop hired this battle (rebuys too)
var fielded := {}        # faction -> true: those whose troops or works have been on the field
var failed := ""         # why it was lost outright ("" while it isn't)
var time := 0.0          # seconds of battle


## The challenge for this battle's mission, or null when it isn't one.
static func make(m, mission: Dictionary):
	if not mission.has("challenge") or not CH.exists(str(mission["challenge"])):
		return null
	var c = load("res://scripts/game/challenge.gd").new()
	c.main = m
	c.id = str(mission["challenge"])
	c.def = CH.get_def(c.id)
	c.rules = c.def["rules"]
	m.events.on("troop_hired", c._on_hired)
	m.events.on("troop_down", c._on_down)
	return c


# --- What's allowed ---------------------------------------------------------------

func _is_troop(kind: String) -> bool:
	return Data.WARRIORS.has(kind) and not Data.WARRIORS[kind].get("emplacement", false)


func _is_work(kind: String) -> bool:
	return Data.WARRIORS.has(kind) and Data.WARRIORS[kind].get("emplacement", false) and kind != "barricade"


func troops_hired() -> int:
	return hired.values().filter(func(k): return _is_troop(k)).size()


## Whether unlock key `key` ("swordsman", "barricade", "ability:fireball"...) may be used.
func allows(key: String) -> bool:
	return reason(key) == ""


## Why `key` can't be used in this challenge ("" if it can).
func reason(key: String) -> String:
	var name: String = def["name"]
	if key.begins_with("ability:"):
		if rules.has("abilities") and not (rules["abilities"] as Array).has(key.substr(8)):
			return "Not in %s" % name
		return ""
	if key == "barricade":
		return "No walls in %s" % name if rules.get("no_build", false) else ""
	if _is_work(key):
		if rules.get("no_build", false) or (rules.has("builds") and not (rules["builds"] as Array).has(key)):
			return "Nothing of that kind is built in %s" % name
		return ""
	if _is_troop(key):
		if rules.has("only") and not (rules["only"] as Array).has(key):
			return "Not in %s" % name
		if rules.has("max_troops") and troops_hired() >= int(rules["max_troops"]):
			return "All %d troops are hired" % int(rules["max_troops"])
	return ""


## The share of kill and wave gold paid (the battle's own rules' share on top).
func gold_share() -> float:
	return float(rules.get("gold", 1.0))


# --- In play --------------------------------------------------------------------------

func _on_hired(d: Dictionary) -> void:
	var w = d.get("unit")
	if w == null or not is_instance_valid(w):
		return
	hired[w.get_instance_id()] = w.kind
	for f in CH.FACTION_KINDS:
		if (CH.FACTION_KINDS[f] as Array).has(w.kind):
			fielded[f] = true


func _on_down(_d: Dictionary) -> void:
	if rules.get("no_downs", false) and failed == "" and not main.game_over:
		failed = "A troop was downed: Unbreakable is lost."
		(func():
			if not main.game_over:
				main.modes._finish(false)).call_deferred()


## A foe as it comes on: in the Endless Hunt, it hunts troops.
func on_enemy(e) -> void:
	if rules.get("hunt", false):
		e.hunter = true


func process(delta: float) -> void:
	time += delta


## Whether a win counts: United We Stand needs all eight factions fielded.
func met() -> bool:
	if rules.get("united", false) and fielded.size() < CH.FACTION_KINDS.size():
		failed = "Only %d of the 8 factions were fielded: United We Stand needs every one." % fielded.size()
		return false
	return true


## The line under the wave counter: what the challenge is counting.
func status() -> String:
	if rules.has("max_troops"):
		return "Troops %d/%d" % [troops_hired(), int(rules["max_troops"])]
	if rules.get("united", false):
		return "Factions %d/8" % fielded.size()
	if rules.get("no_downs", false):
		return "No troop downed"
	return ""


# --- The end: record and medal ------------------------------------------------------------

## The medal a win earns: Bronze for any win; Silver with no more than two lost for good and
## half the castle standing; Gold with none lost and three quarters standing.
func medal(won: bool) -> int:
	if not won:
		return 0
	var castle: float = main.castle_hp / maxf(1.0, main.castle_max)
	if main.stats.lost == 0 and castle >= 0.75:
		return 3
	if main.stats.lost <= 2 and castle >= 0.5:
		return 2
	return 1


var last_score := 0      # the Daily Siege's score, once it's over


## The result to share: the Daily Siege's with its score, any other's with its medal.
func share_text(won: bool) -> String:
	if not def.get("scored", false):
		return Share.challenge_text(def, main.wave if won else main.waves.waves_survived(), won, time, medal(won))
	return Share.text(def, main.wave if won else main.waves.waves_survived(), won, last_score, medal(won))


## Keeps the battle in records.cfg; returns the end screen's record line.
func finish(won: bool) -> String:
	var got := medal(won)
	var line := ("%s medal" % CH.MEDALS[got]) if won else "Not this time"
	if def.get("scored", false):
		last_score = CH.score(main.wave if won else main.waves.waves_survived(), won, main.castle_hp / maxf(1.0, main.castle_max), time, main.stats.lost)
		line = "Score %d" % last_score + (" (%s medal)" % CH.MEDALS[got] if won else "")
	if main.records_path == "":
		return line
	var cfg := ConfigFile.new()
	cfg.load(main.records_path)
	var rec: Dictionary = CH.record(cfg, id)
	var before := CH.won_count(cfg)
	rec["tries"] = int(rec.get("tries", 0)) + 1
	if won:
		rec["wins"] = int(rec.get("wins", 0)) + 1
		if got > int(rec.get("medal", 0)):
			if int(rec.get("medal", 0)) > 0:
				line += " (up from %s)" % CH.MEDALS[int(rec["medal"])]
			rec["medal"] = got
		if not rec.has("best_time") or time < float(rec["best_time"]):
			rec["best_time"] = time
		if not rec.has("fewest_lost") or main.stats.lost < int(rec["fewest_lost"]):
			rec["fewest_lost"] = main.stats.lost
	rec["best_waves"] = maxi(int(rec.get("best_waves", 0)), main.waves.waves_survived() if not won else main.wave)
	if def.get("scored", false):
		if last_score > int(rec.get("best_score", -1)):
			if rec.has("best_score"):
				line += ", a new best (was %d)" % int(rec["best_score"])
			rec["best_score"] = last_score
		elif rec.has("best_score"):
			line += " (today's best: %d)" % int(rec["best_score"])
		cfg.set_value("daily", "days", int(cfg.get_value("daily", "days", 0)) + (1 if int(rec["tries"]) == 1 else 0))
	cfg.set_value("challenge", id, rec)
	cfg.save(main.records_path)
	if won and before == 0 and CH.CHALLENGES.has(id):   # (the ten only)
		main.achieve.grant("challenger")
	if CH.won_count(cfg) >= CH.CHALLENGES.size():
		main.achieve.grant("trials")
	return line


## How it went, for the end screen.
func summary(won: bool) -> String:
	if not won:
		return (failed if failed != "" else "%s: you held %d of %d waves." % [def["name"], main.waves.waves_survived(), def["waves"]]) \
				+ ("  Score %d." % last_score if def.get("scored", false) else "")
	var won_line := "%s won in %d:%02d, %d lost for good, the castle at %d%%." % [def["name"], int(time) / 60, int(time) % 60,
			main.stats.lost, roundi(100.0 * main.castle_hp / maxf(1.0, main.castle_max))]
	return won_line + ("  Score %d." % last_score if def.get("scored", false) else "")
