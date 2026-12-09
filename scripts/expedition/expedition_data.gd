extends RefCounted
## Expedition mode's content (spec section 21): the kinds of place on the road, the
## companies an expedition can set out with, and how hard it gets. The run itself is
## scripts/expedition/expedition.gd; the screens are scripts/expedition/expedition_view.gd.

const COLUMNS := 8          # columns of the route: the first a battle, the last the boss
const START_GOLD := 220
const SALVAGE := 0.5        # gold back for each emplacement and wall left behind on a field
const INJURED_HP := 0.25    # a troop downed when the battle ends comes on with this much health
const VERSION := 1

## The kinds of node. "battle": the battle type it's fought as (rules.gd), else an event.
## "risk" 0-3 is what the route shows of the danger; "reward" what it promises.
const NODES := {
	"battle": {"name": "Battle", "battle": "castle", "risk": 1, "reward": "Gold", "color": Color(0.95, 0.85, 0.45), "look": "swordsman",
		"text": "A castle on the road, and something coming for it."},
	"ambush": {"name": "Ambush", "battle": "pass", "risk": 1, "reward": "Gold", "color": Color(0.7, 0.85, 1.0), "look": "wolf",
		"text": "They've cut the road. Hold the pass and let none through."},
	"rescue": {"name": "Rescue", "battle": "evac", "risk": 1, "reward": "Gold, and grateful hands", "color": Color(0.75, 1.0, 0.55), "look": "healer",
		"text": "Villagers fleeing ahead of a warband. Get them to safety."},
	"siege": {"name": "Siege", "battle": "siege", "risk": 2, "reward": "Gold", "color": Color(0.8, 0.78, 0.7), "look": "pikeman",
		"text": "A walled keep under siege: ring after ring of gates to hold."},
	"relief": {"name": "Relief", "battle": "relief", "risk": 2, "reward": "Gold, and a defender or two", "color": Color(0.6, 0.9, 0.75), "look": "archer",
		"text": "A town holds out up the valley. March to it before it falls."},
	"counter": {"name": "Counterattack", "battle": "counter", "risk": 2, "reward": "Gold", "color": Color(1.0, 0.7, 0.4), "look": "assassin",
		"text": "Hold, then strike back and take the field position by position."},
	"encircle": {"name": "Encircled", "battle": "encircle", "risk": 2, "reward": "Gold", "color": Color(0.7, 0.7, 1.0), "look": "mage",
		"text": "A hill fort surrounded on every side."},
	"elite": {"name": "Elite foes", "battle": "castle", "risk": 3, "reward": "A relic", "color": Color(1.0, 0.55, 0.4), "look": "troll",
		"text": "Hardened warriors, most of them elites. Win, and a relic is yours."},
	"risky": {"name": "Desperate ground", "battle": "castle", "risk": 3, "reward": "Much gold and a relic", "color": Color(1.0, 0.4, 0.5), "look": "warlord",
		"text": "Too many of them, too strong. The spoils are worth it, if you live."},
	"boss": {"name": "The Warlord's Host", "battle": "castle", "risk": 3, "reward": "The expedition won", "color": Color(1.0, 0.3, 0.3), "look": "ogre_king",
		"text": "The end of the road: a regional terror and its host."},
	"merchant": {"name": "Merchant", "risk": 0, "reward": "Relics, recruits, masons", "color": Color(1.0, 0.8, 0.4), "look": "bard",
		"text": "A trader's wagon at the crossroads. Everything has a price."},
	"rest": {"name": "Rest camp", "risk": 0, "reward": "Walls, drill or a recruit (one)", "color": Color(0.6, 1.0, 0.7), "look": "healer",
		"text": "A fire, a roof, a night's sleep. There's time for one thing."},
	"training": {"name": "Training ground", "risk": 0, "reward": "Upgrades or experience", "color": Color(0.7, 0.85, 1.0), "look": "martial",
		"text": "An old drill yard with a sergeant who'll work for coin."},
	"ruins": {"name": "Abandoned fort", "risk": 0, "reward": "Salvage or stronger walls", "color": Color(0.8, 0.75, 0.65), "look": "engineer",
		"text": "Empty walls and a full storeroom."},
	"envoy": {"name": "Faction envoy", "risk": 0, "reward": "An ally joins", "color": Color(1.0, 0.6, 0.85), "look": "frost",
		"text": "An envoy of one of the peoples, with soldiers to spare."},
	"wounded": {"name": "Wounded soldiers", "risk": 0, "reward": "Recruits, or goodwill", "color": Color(0.9, 0.9, 0.7), "look": "swordsman",
		"text": "Survivors of a lost patrol, hurt but standing."},
	"shrine": {"name": "Old shrine", "risk": 1, "reward": "A relic, at a price", "color": Color(0.8, 0.6, 1.0), "look": "mage",
		"text": "Moss on the steps and something humming in the stone."},
	"relic": {"name": "Relic", "risk": 0, "reward": "A relic", "color": Color(1.0, 0.75, 0.3), "look": "alchemist",
		"text": "Something old glints in the grass."},
}
const BATTLES := ["battle", "ambush", "rescue", "siege", "relief", "counter", "encircle", "elite", "risky"]
const EVENTS := ["merchant", "rest", "training", "ruins", "envoy", "wounded", "shrine", "relic"]
## How likely each kind is in a middle column (battles vs. the rest come in turn, see expedition.gd).
const WEIGHTS := {"battle": 6, "ambush": 3, "rescue": 2, "siege": 2, "relief": 2, "counter": 1, "encircle": 2, "elite": 2, "risky": 1,
	"merchant": 3, "rest": 3, "training": 2, "ruins": 2, "envoy": 2, "wounded": 2, "shrine": 2, "relic": 2}
const FIRST_SAFE := ["elite", "risky", "counter", "siege"]   # never in the first columns (1-2): too much for a fresh company

## Starting companies: who sets out (records like a carried troop's), and a word on them.
const COMPANIES := {
	"line": {"name": "The Line Company", "look": "swordsman", "text": "Knights, a Pikeman and Archers: steady",
		"troops": ["swordsman", "swordsman", "pikeman", "archer", "archer"]},
	"woodland": {"name": "Woodland Scouts", "look": "archer", "text": "Archers, an Assassin and a Healer: quick",
		"troops": ["archer", "archer", "assassin", "healer", "swordsman"]},
	"arcane": {"name": "The Arcane Circle", "look": "mage", "text": "Mages, a Healer and two Knights: fragile",
		"troops": ["mage", "frost", "healer", "swordsman", "swordsman"]},
}

## The battle's level at column c (and the extra for the harder nodes).
static func level(col: int, kind: String) -> int:
	var l := 1 + roundi(col * 0.9)
	match kind:
		"elite":
			l += 1
		"risky":
			l += 2
		"boss":
			l += 1
	return l


## How many waves a battle at column c has.
static func waves(col: int, kind: String) -> int:
	if kind == "boss":
		return 7
	if kind == "counter" or kind == "relief":
		return 6 + col / 3   # (they need time to march and strike)
	return 4 + col / 3


## Gold for winning a battle node.
static func reward_gold(col: int, kind: String) -> int:
	var g := 60 + col * 15
	if kind == "risky":
		g *= 3
	elif kind == "elite":
		g = roundi(g * 1.5)
	return g
