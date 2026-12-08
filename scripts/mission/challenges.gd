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


## Challenge `id` as a mission for the battle (Scenarios.get_scenario("ch:<id>")).
static func mission(id: String) -> Dictionary:
	if not CHALLENGES.has(id):
		return {}
	var c: Dictionary = (CHALLENGES[id] as Dictionary).duplicate(true)
	var m := {"type": "castle", "map": "", "allies": [], "lend": [], "notes": {}, "extra": {}}
	m.merge(c, true)
	m["challenge"] = id
	m["notes"] = {1: "%s: %s" % [c["name"], c["desc"]]}
	return m


## A challenge's rules, said plainly (for its card and the briefing).
static func rules_text(id: String) -> String:
	var c: Dictionary = CHALLENGES[id]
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
	if c.has("pace"):
		out.append("No breaks between waves")
	out.append("Survive %d waves; the castle must stand" % c["waves"])
	return "\n".join(out)


## How hard it is, as a word (its "stars": 1 to 3).
const GRADES := ["", "Tough", "Hard", "Brutal"]


static func grade(id: String) -> String:
	return GRADES[int(CHALLENGES[id]["stars"])]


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
