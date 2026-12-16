extends RefCounted
## Challenge mode (spec section 20): ten handmade battles, each testing one side of command.
## Every challenge is a mission (the keys of campaign_data.gd's MISSIONS, played like a Battle
## Modes scenario, see scenarios.gd), with a fixed number of waves to survive, at its own
## difficulty, plus a "rules" block that scripts/game/challenge.gd enforces in play:
##   "max_troops": n      no more than n troops hired in the whole battle (rebuys count)
##   "no_downs": true      the first troop downed ends it
##   "only": [kinds]       the only troops that may be hired
##   "abilities": [ids]    the only abilities that may be used ("ability:<id>")
##   "builds": [kinds]     the only emplacements that may be built (barricades aside)
##   "no_build": true      no barricades and no emplacements at all
##   "gold": share         the share of bounty and wave gold paid
##   "hunt": true          every foe goes for the nearest troop rather than the castle
##   "united": true        a win needs a troop (or work) of every faction on the field
## Played as "battle:ch:<id>:<difficulty>". Records (records.cfg, section "challenge"):
## per challenge, its medal, tries, wins, best time and fewest lost. Rewards are for show:
## medals on its card, two achievements; never anything that makes troops stronger.

## Faction -> what it brings to the Line, for United We Stand (the Engineers' and the Miners'
## work counts as theirs).
const FACTION_KINDS := {
	"stonehollow": ["tower", "ballista"], "greenwood": ["archer", "assassin"], "deepdelve": ["cannon", "mine"],
	"mercyvale": ["healer", "medbay"], "frostmarch": ["frost"], "freecities": ["bard", "alchemist", "statue"],
	"monastery": ["martial"], "spires": ["mage", "obelisk"],
}
const MELEE := ["swordsman", "pikeman", "martial", "assassin"]
const ARCANE := ["mage", "frost", "alchemist", "healer", "bard"]
const MEDALS := ["", "Bronze", "Silver", "Gold"]

const CHALLENGES := {
	"last_ten": {"name": "The Last Ten", "stars": 2, "difficulty": "normal", "look": "swordsman",
		"desc": "Ten soldiers. No more, ever: a fallen troop bought back counts as a new one.",
		"rules": {"max_troops": 10},
		"waves": 10, "level": 2, "gold": 600, "count": [6, 2],
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["wolf"], 3: ["skeleton_archer"], 5: ["troll", "orc"], 7: ["shieldbearer"]},
		"extra": {6: ["troll"], 9: ["troll", "orc"], 10: ["warlord"]}},
	"unbreakable": {"name": "Unbreakable", "stars": 3, "difficulty": "normal", "look": "healer",
		"desc": "Not one troop may be downed. Keep them alive, behind walls and healers.",
		"rules": {"no_downs": true},
		"waves": 8, "level": 1, "gold": 520, "count": [5, 2],
		"pool": {1: ["goblin", "goblin"], 2: ["orc", "wolf"], 4: ["skeleton_archer"], 6: ["orc"]},
		"extra": {5: ["troll"], 8: ["troll", "orc"]}},
	"steel_blood": {"name": "Steel and Blood", "stars": 2, "difficulty": "normal", "look": "martial",
		"desc": "Blades only: Knights, Pikemen, Martial Artists and Assassins. No bows, no spells, no engines.",
		"rules": {"only": MELEE, "abilities": ["horn"], "builds": []},
		"waves": 10, "level": 2, "gold": 480, "count": [6, 2],
		"pool": {1: ["goblin", "orc"], 2: ["wolf"], 3: ["shieldbearer"], 5: ["troll"], 7: ["oathbreaker"]},
		"extra": {6: ["troll", "orc"], 10: ["troll", "troll"]}},
	"arcane": {"name": "Arcane Supremacy", "stars": 2, "difficulty": "normal", "look": "mage",
		"desc": "Magic only: Mages, Frost Mages, Alchemists, Healers and Bards, their spells and the Obelisk.",
		"rules": {"only": ARCANE, "abilities": ["fireball", "lightning", "frost", "heal"], "builds": ["obelisk"]},
		"waves": 10, "level": 2, "gold": 520, "count": [6, 2],
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["wolf"], 4: ["skeleton_archer", "slime"], 6: ["troll"], 8: ["shadowstalker"]},
		"extra": {7: ["troll"], 10: ["troll", "troll", "orc"]}},
	"no_stone": {"name": "No Stone Left Standing", "stars": 2, "difficulty": "normal", "look": "pikeman",
		"desc": "No walls and no towers: nothing built at all. Flesh and steel hold this line.",
		"rules": {"no_build": true},
		"waves": 10, "level": 2, "gold": 480, "count": [6, 2],
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["wolf"], 3: ["skeleton_archer"], 5: ["troll"], 7: ["bat"]},
		"extra": {5: ["orc", "orc"], 8: ["troll"], 10: ["troll", "warlord"]}},
	"giants": {"name": "Against the Giants", "stars": 3, "difficulty": "normal", "look": "ogre_king",
		"desc": "Few foes, all of them huge, and most of those elites. Hit hard and focus fire.",
		"rules": {},
		"waves": 8, "level": 3, "gold": 600, "count": [3, 1],
		"pool": {1: ["orc", "shieldbearer"], 2: ["troll"], 3: ["ogre"], 4: ["oathbreaker"], 6: ["runestone_golem"]},
		"elites": {1: 1, 2: 2, 3: 2, 4: 3, 5: 3, 6: 4, 7: 4, 8: 5},
		"extra": {5: ["troll"], 8: ["warlord", "troll"]}},
	"hunt": {"name": "The Endless Hunt", "stars": 2, "difficulty": "normal", "look": "wolf",
		"desc": "They don't want the castle. They want your soldiers, every one of them, wherever they stand.",
		"rules": {"hunt": true},
		"waves": 10, "level": 2, "gold": 520, "count": [6, 2],
		"pool": {1: ["goblin", "wolf", "wolf"], 2: ["orc"], 3: ["skeleton_archer"], 5: ["troll"], 7: ["shadowstalker"]},
		"extra": {6: ["wolf", "wolf", "wolf"], 9: ["troll", "orc"]}},
	"poor": {"name": "A Poor Man's War", "stars": 2, "difficulty": "normal", "look": "goblin",
		"desc": "Bounties and wave pay come at less than half. Spend every coin as if it were your last.",
		"rules": {"gold": 0.4},
		"waves": 10, "level": 1, "gold": 360, "count": [6, 2],
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["wolf"], 4: ["skeleton_archer"], 6: ["troll"]},
		"extra": {7: ["orc", "orc"], 10: ["troll", "troll"]}},
	"united": {"name": "United We Stand", "stars": 1, "difficulty": "normal", "look": "bard",
		"desc": "Field every people of the alliance: a troop or work of all eight factions before the last wave falls.",
		"rules": {"united": true},
		"waves": 10, "level": 2, "gold": 700, "count": [6, 2],
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["wolf"], 3: ["skeleton_archer"], 5: ["troll"], 7: ["bat", "sapper"]},
		"extra": {6: ["troll"], 10: ["troll", "warlord"]}},
	"dawn": {"name": "Hold Until Dawn", "stars": 3, "difficulty": "normal", "look": "archer",
		"desc": "No breathing space: each wave comes moments after the last arrives. Hold through the night.",
		"rules": {},
		"pace": {"auto": "forced", "deploy": 25, "window": 8.0},
		"waves": 15, "level": 1, "gold": 520, "count": [5, 1], "level_step": 0.6,
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["wolf"], 4: ["skeleton_archer"], 7: ["troll"], 10: ["bat"]},
		"extra": {8: ["troll"], 12: ["troll", "orc"], 15: ["warlord"]}},
}


# --- Generated trials: Boss Rush, the Daily Siege and Draft -----------------------------
# Played and recorded like the ten (challenge.gd), each from its id alone:
#   "boss_rush"                  every wave a boss, the Ogre King last
#   "daily-<yyyymmdd>"           the day's siege: its foes, its rule and its pay from the date,
#                                the same for everyone who plays that day; scored
#   "draft-<seed>-<k1.k2...>"    the army drafted (hud.gd's draft cards), the foes from the seed
# None of them counts toward "Won: n/10" or the Challenge achievements.

const BOSS_RUSH := {"name": "Boss Rush", "stars": 3, "difficulty": "normal", "look": "ogre_king",
	"desc": "Every wave brings a boss: the Warlord, the Ogre King's five commanders, and at the last the King himself.",
	"rules": {},
	"waves": 10, "level": 2, "gold": 700, "count": [3, 1],
	"pool": {1: ["goblin", "orc"], 3: ["wolf", "skeleton_archer"], 5: ["troll"], 8: ["shieldbearer"]},
	"extra": {1: ["warlord"], 2: ["wyvern", "orc"], 3: ["ash_marshal"], 4: ["hollowfang", "wolf", "wolf"], 5: ["mourning_hand"],
		6: ["iron_butcher"], 7: ["forsaken_magister"], 8: ["pale_colossus"], 9: ["warlord", "wyvern", "troll"], 10: ["ogre_king"]},
	"boss_waves": true}

## The Daily Siege's ingredients: its rule (one of these, by the date) and its foes.
const DAILY_RULES := [
	["An open field", {}],
	["Twelve soldiers", {"max_troops": 12}],
	["Thin purses", {"gold": 0.6}],
	["The hunt", {"hunt": true}],
	["No stone", {"no_build": true}],
	["Blades only", {"only": MELEE, "abilities": ["horn"], "builds": []}],
	["Magic only", {"only": ARCANE, "abilities": ["fireball", "lightning", "frost", "heal"], "builds": ["obelisk"]}],
	["Elites", {}],
]
const DAILY_FOES := {1: ["goblin", "orc", "wolf"], 3: ["skeleton_archer", "shieldbearer", "bat", "slime", "drummer"],
	5: ["troll", "sapper", "beast_handler", "shadowstalker", "boltflinger"], 7: ["oathbreaker", "runestone_golem", "warmage", "gravebinder", "burrower"]}
const DAILY_BOSSES := ["warlord", "wyvern", "ash_marshal", "hollowfang", "mourning_hand", "iron_butcher", "forsaken_magister", "pale_colossus"]

## What a draft offers: troops in rounds 1-3 and 5, a work in round 4.
const DRAFT_TROOPS := ["swordsman", "pikeman", "archer", "mage", "frost", "martial", "assassin", "healer", "bard", "alchemist"]
const DRAFT_WORKS := ["tower", "cannon", "ballista", "obelisk", "medbay", "statue", "mine", "beacon", "gateway"]
const DRAFT_ROUNDS := 5
const DRAFT_WORK_ROUND := 4


## Today's Daily Siege id (from the clock, or the date given as "yyyy-mm-dd").
static func daily_id(date := "") -> String:
	if date == "":
		date = Time.get_date_string_from_system()
	return "daily-" + date.replace("-", "")


## Every challenge's definition, the ten and the generated ones ({} if there's no such).
static func get_def(id: String) -> Dictionary:
	if CHALLENGES.has(id):
		return CHALLENGES[id]
	if id == "boss_rush":
		return BOSS_RUSH
	if id.begins_with("daily-") and id.length() == 14 and id.substr(6).is_valid_int():
		return _daily(id)
	if id.begins_with("draft-"):
		return _draft(id)
	return {}


static func exists(id: String) -> bool:
	return not get_def(id).is_empty()


## The day's siege, from its date: the same for everyone.
static func _daily(id: String) -> Dictionary:
	var day := int(id.substr(6))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("daily:%d" % day)
	var rule: Array = DAILY_RULES[rng.randi() % DAILY_RULES.size()]
	var d := "%s-%s-%s" % [id.substr(6, 4), id.substr(10, 2), id.substr(12, 2)]
	var out := {"name": "Daily Siege", "stars": 2, "difficulty": "normal", "look": "drummer", "daily": d, "rule": rule[0],
		"desc": "The siege of %s: %s. The same for everyone today; how far you get and how well is your score." % [d, rule[0].to_lower()],
		"rules": (rule[1] as Dictionary).duplicate(true), "waves": 12, "level": 2, "gold": 520 if not (rule[1] as Dictionary).has("gold") else 640,
		"count": [6, 2], "pool": _foes(rng), "extra": {}, "scored": true}
	if rule[0] == "Elites":
		out["elites"] = {}
		for w in range(1, 13):
			out["elites"][w] = 1 + w / 3
	var bosses := DAILY_BOSSES.duplicate()
	for w in [6, 12]:
		out["extra"][w] = [bosses.pop_at(rng.randi() % bosses.size())]
	out["extra"][9] = ["troll", "troll"]
	return out


## A pool of foes from the seed: two of the first rank, then one from each later one.
static func _foes(rng: RandomNumberGenerator) -> Dictionary:
	var pool := {}
	for w in DAILY_FOES:
		var from: Array = (DAILY_FOES[w] as Array).duplicate()
		var n := 2 if w == 1 else 1
		pool[w] = []
		for i in n:
			pool[w].append(from.pop_at(rng.randi() % from.size()))
	return pool


## A draft's battle: only the troops and works drafted, foes from its seed.
static func _draft(id: String) -> Dictionary:
	var parts := id.split("-")
	if parts.size() != 3 or not parts[1].is_valid_int():
		return {}
	var kinds: Array = Array(parts[2].split(".", false))
	if kinds.is_empty() or kinds.any(func(k): return not (DRAFT_TROOPS.has(k) or DRAFT_WORKS.has(k))):
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("draft:" + parts[1])
	var troops: Array = kinds.filter(func(k): return DRAFT_TROOPS.has(k))
	var works: Array = kinds.filter(func(k): return DRAFT_WORKS.has(k))
	return {"name": "Draft", "stars": 2, "difficulty": "normal", "look": "bard", "drafted": kinds,
		"desc": "The army you drafted, and nothing else: " + ", ".join(kinds.map(func(k): return str(Data.WARRIORS[k]["name"]))) + ".",
		"rules": {"only": troops, "builds": works}, "waves": 10, "level": 2, "gold": 560, "count": [6, 2],
		"pool": _foes(rng), "extra": {6: ["troll"], 10: [DAILY_BOSSES[rng.randi() % DAILY_BOSSES.size()]]}}


## Round `r`'s three offers in draft `seed`, none already picked.
static func draft_offers(seed_n: int, r: int, picked: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("draft:%d:%d" % [seed_n, r])
	var from: Array = (DRAFT_WORKS if r == DRAFT_WORK_ROUND else DRAFT_TROOPS).filter(func(k): return not picked.has(k))
	var out := []
	while out.size() < 3 and not from.is_empty():
		out.append(from.pop_at(rng.randi() % from.size()))
	return out


## The Daily Siege's score: a hundred a wave held, and for a win 500 more, the castle's
## share and quickness; less for troops lost for good.
static func score(waves_held: int, won: bool, castle_share: float, seconds: float, lost: int) -> int:
	var s := waves_held * 100 - lost * 25
	if won:
		s += 500 + roundi(castle_share * 300.0) + maxi(0, 900 - int(seconds)) / 3
	return maxi(0, s)


## Challenge `id` as a mission for the battle (Scenarios.get_scenario("ch:<id>")).
static func mission(id: String) -> Dictionary:
	if not exists(id):
		return {}
	var c: Dictionary = get_def(id).duplicate(true)
	var m := {"type": "castle", "map": "", "allies": [], "lend": [], "notes": {}, "extra": {}}
	m.merge(c, true)
	m["challenge"] = id
	m["notes"] = {1: "%s: %s" % [c["name"], c["desc"]]}
	return m


## A challenge's rules, said plainly (for its card and the briefing).
static func rules_text(id: String) -> String:
	var c: Dictionary = get_def(id)
	var r: Dictionary = c["rules"]
	var out := []
	if r.has("max_troops"):
		out.append("No more than %d troops in all" % r["max_troops"])
	if r.get("no_downs", false):
		out.append("Any troop downed: the challenge is lost")
	if r.has("only"):
		out.append("Troops: " + ", ".join(r["only"].map(func(k): return str(Data.WARRIORS[k]["name"]))))
	if r.get("no_build", false):
		out.append("No barricades or emplacements")
	elif r.has("builds"):
		out.append("No emplacements" if r["builds"].is_empty() else "Emplacements: " + ", ".join(r["builds"].map(func(k): return str(Data.WARRIORS[k]["name"]))))
	if r.has("gold"):
		out.append("Gold from kills and waves: %d%%" % roundi(float(r["gold"]) * 100.0))
	if r.get("hunt", false):
		out.append("Every foe hunts your troops")
	if r.get("united", false):
		out.append("Win only with all eight factions fielded")
	if c.has("elites"):
		out.append("Most foes are elites")
	if c.get("boss_waves", false):
		out.append("A boss every wave")
	if c.has("pace"):
		out.append("No breaks between waves")
	out.append("Survive %d waves; the castle must stand" % c["waves"])
	return "\n".join(out)


## How hard it is, as a word (its "stars": 1 to 3).
const GRADES := ["", "Tough", "Hard", "Brutal"]


static func grade(id: String) -> String:
	return GRADES[int(get_def(id)["stars"])]


## A challenge's record from records.cfg ({} if never tried).
static func record(cfg: ConfigFile, id: String) -> Dictionary:
	return cfg.get_value("challenge", id, {})


## How many challenges have been won, in records.cfg.
static func won_count(cfg: ConfigFile) -> int:
	var n := 0
	for id in CHALLENGES:
		if int(record(cfg, id).get("medal", 0)) > 0:
			n += 1
	return n


const Data = preload("res://scripts/data/data.gd")
