extends RefCounted
## Elite modifiers (expansion spec section 12): reusable traits put on a foe as it spawns,
## each changing how it fights, not only its numbers. Behaviour in scripts/enemies/elites.gd.
##
## Every elite has: name, desc (for its hover card and the codex), color (its ring, glyph
## and name), glyph (a 5x5 pixel mark drawn over its head: rows of "#" and "."), and:
##   needs  "blows": only foes that fight hand to hand and do damage with it
##   not    kinds it can't go on (beyond the rules for all: no bosses, nothing above tier 4,
##          which is where the Warlord, the Wyvern and the bosses are)
## and its own numbers. Any elite also has ELITE_HP more health and ELITE_BOUNTY more bounty.
## Standard play gives a foe at most one (STANDARD_MAX); more are for special challenges.

const STANDARD_MAX := 1
const ELITE_HP := 1.2
const ELITE_BOUNTY := 1.75
const MAX_TIER := 4
## Where elites turn up in the waves (waves.gd elite_count). Classic: one from wave
## CLASSIC_FROM, one more every CLASSIC_EVERY waves. The campaign, by the mission's act (a
## mission's own "elites" {wave: count} instead, where it has one): `count` on waves from
## `from`, every `every`, one more on each multiple of `more_every`; acts 1 and 2 none. The
## difficulty adds DIFFICULTY_STEP to any wave that has some. Hard, from DOUBLE_FROM (past
## Classic's final wave), lets a wave's first elite carry two modifiers.
const CLASSIC_FROM := 10
const CLASSIC_EVERY := 5
const CAMPAIGN := {3: {"from": 3, "every": 2, "count": 1}, 4: {"from": 2, "every": 1, "count": 1, "more_every": 3}}
const DIFFICULTY_STEP := {"easy": -1, "normal": 0, "hard": 1}
const DOUBLE_FROM := 21

const ELITES := {
	# The more it's hurt, the harder and faster it fights: `rage` at none left (in between, in
	# step with the health it's lost). Finish it quickly, or from range.
	"berserk": {"name": "Berserk", "color": Color(0.95, 0.25, 0.2), "needs": "blows", "not": [],
		"desc": "Fights harder and faster the more it's hurt (up to +80% damage, +45% attack speed, +25% speed near death). Finish it quickly, or from range.",
		"rage": {"damage": 0.8, "rate": 0.45, "speed": 0.25},
		"glyph": ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"]},
	# A shield of runes (`shield` of its health) takes blows first; `wait` s after the last
	# hit it comes back, `regen` of it a second. Keep the pressure on, or break it in a burst.
	"runebound": {"name": "Runebound", "color": Color(0.45, 0.75, 1.0), "needs": "", "not": ["slime", "runestone_golem", "burrower"],
		"desc": "A shield of runes takes blows first, and comes back if it's left alone a few seconds. Keep up the pressure, or break it in one burst.",
		"shield": 0.35, "wait": 4.0, "regen": 0.25,
		"glyph": [".###.", "#...#", "#.#.#", "#...#", ".###."]},
	# A war leader: foes within `radius` hit `damage` harder and come on `pace` quicker, and go
	# for whatever it's fighting (or the troop nearest it). Kill it and they're on their own.
	"commander": {"name": "Commander", "color": Color(1.0, 0.8, 0.3), "needs": "",
		"not": ["bat", "sapper", "burrower", "drummer", "beast_handler", "skeleton_archer", "slime", "wolf"],
		"desc": "Foes round it hit harder, come on quicker, and go together for whatever it's fighting. Kill it first and they're on their own.",
		"radius": 120.0, "damage": 0.15, "pace": 0.1, "seek": 200.0,
		"glyph": ["#.#.#", "#####", "#####", ".....", "....."]},
	# Each blow it lands heals it `drain` of what it did. Burning stops it (as with a Troll).
	"vampiric": {"name": "Vampiric", "color": Color(0.75, 0.1, 0.25), "needs": "blows", "not": [],
		"desc": "Heals itself by half of what its blows do. Fire stops it; so does not letting it land them.",
		"drain": 0.5,
		"glyph": ["#...#", "##.##", ".###.", "..#..", "....."]},
	# Stuns, freezes, roots and confusion land `cc` as long; knocks `knock` as far; and it can't
	# be pinned or blacked out. Bring damage, not control.
	"unyielding": {"name": "Unyielding", "color": Color(0.7, 0.72, 0.78), "needs": "", "not": [],
		"desc": "Stuns, freezes, roots and confusion barely hold it, knocks barely move it, and it can't be pinned or blacked out. Bring damage, not control.",
		"cc": 0.35, "knock": 0.25,
		"glyph": ["#####", "#...#", "#...#", "#...#", "#####"]},
	# Dying, it leaves a curse on the ground: `radius`, for `time` s, `dps` to troops in it (magic).
	# Kill it away from your line, or step out.
	"cursed": {"name": "Cursed", "color": Color(0.55, 0.85, 0.3), "needs": "", "not": ["sapper", "slime", "burrower"],
		"desc": "Where it dies it leaves a curse on the ground for a few seconds, hurting troops in it. Kill it away from your line, or step out.",
		"radius": 55.0, "time": 5.0, "dps": 8.0,
		"glyph": ["..#..", ".###.", "#.#.#", "..#..", ".#.#."]},
	# Quicker (`speed`), quicker to strike (`rate` of the cooldown), and it runs at the nearest
	# troop it sees within `seek` rather than marching past; but it takes `vuln` more.
	"frenzied": {"name": "Frenzied", "color": Color(1.0, 0.55, 0.15), "needs": "blows", "not": ["siege_crew", "burrower", "oathbreaker"],
		"desc": "Faster, quicker to strike, and it rushes the nearest troop it sees instead of marching past; but it takes 30% more from everything.",
		"speed": 1.35, "rate": 0.7, "vuln": 0.3, "seek": 180.0,
		"glyph": ["..#..", ".#...", "#####", "...#.", "..#.."]},
}
