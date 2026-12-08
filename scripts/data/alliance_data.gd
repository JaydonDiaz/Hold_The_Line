extends RefCounted
## Phase 4, strengthening the alliance (expansion spec sections 15-18), as plain data:
##   OPERATIONS      optional battles before a main one; each one won changes that battle
##   REINFORCEMENTS  each allied people's own call for help in battle (campaign only)
##   CHAMPIONS       named leaders who take the field themselves, one a battle
##   MEMORIAL        the Hall of Remembrance's words
## The rest is in campaign_data.gd (the operations' own battles and story) and the code that
## reads this: campaign.gd (what's been done), game/alliance.gd (in battle).

## OPERATIONS: op mission id -> {"for": the main mission it prepares, "gives": what it does
## there (the map and the battle's opening say so), "effect": {...}}. Effects, all optional:
##   no_kinds   [kinds]   none of these come in the main battle's waves
##   no_squads  [names]   none of these squads march
##   gold       int       more starting gold
##   intel      int       the scouts' report that many levels better (intel.gd)
## An operation's own battle is in campaign_data MISSIONS ("operation": true), in the
## territory of the battle it prepares ("operations" there lists them). Skipping them all
## leaves the main battle as it always was.
const OPERATIONS := {
	"op_siege_camp": {"for": "sable_crossing", "gives": "No Sappers or Breaching Parties at Sable Crossing",
		"effect": {"no_kinds": ["sapper"], "no_squads": ["Breaching Party"]}},
	"op_depot": {"for": "sable_crossing", "gives": "150 more gold at Sable Crossing",
		"effect": {"gold": 150}},
	"op_scouts": {"for": "sable_crossing", "gives": "Fuller scouts' reports at Sable Crossing (two levels)",
		"effect": {"intel": 2}},
}



## REINFORCEMENTS: key -> each allied people's call for help, open in campaign battles once
## that faction has joined the Line (Campaign.allied). Called from the bar under the
## castle's abilities, only while a wave is on; each can be called `uses` times a battle,
## then waits `cooldown` seconds before the next call. Troops it brings are existing troop
## kinds, free and temporary: they leave after `lasts` seconds, when the wave ends, or when
## they're downed (no graves, no service records, nothing lost for good).
##   faction   the people who answer (campaign_data FACTIONS)
##   cast      "instant", or "target" (a click on the field, like a castle ability)
##   troops    [[kind, count, tiers]...]   who comes (posted round the click, or the gate)
##   anywhere  true: they can be posted beyond the deploy line (behind enemy lines)
##   icon      the troop kind whose picture is on its button
## The rest are its own numbers (alliance.gd reads them).
const REINFORCEMENTS := {
	"fortify": {"faction": "stonehollow", "name": "Emergency Fortification", "cast": "instant", "uses": 2, "cooldown": 60.0, "icon": "engineer",
		"repair": 0.15, "walls": 1.0, "shield": 0.5, "duration": 20.0,
		"desc": "Stonehollow's masons shore up the castle: repairs 15% of its health and every wall, and the castle takes half damage for 20s."},
	"shadows": {"faction": "greenwood", "name": "From the Shadows", "cast": "target", "uses": 2, "cooldown": 45.0, "icon": "assassin",
		"troops": [["assassin", 3, [2, 1, 0, 0]]], "anywhere": true, "lasts": 40.0,
		"desc": "Three Elven Assassins step out of hiding where you click, even behind enemy lines. They leave after 40s or when the wave ends."},
	"mercy": {"faction": "mercyvale", "name": "Mercy's Intervention", "cast": "instant", "uses": 2, "cooldown": 60.0, "icon": "healer",
		"troops": [["healer", 3, [2, 0, 0, 0]]], "revive": 0.5, "heal": 0.3, "lasts": 45.0,
		"desc": "Sisters of the Sanctuary run out from the gate: every downed troop gets back up (50% health), every troop heals 30%, and three Healers stay to tend the wounded for 45s."},
	"battery": {"faction": "deepdelve", "name": "Grand Battery", "cast": "target", "uses": 1, "cooldown": 90.0, "icon": "cannon",
		"troops": [["cannon", 3, [1, 1, 0, 0]]], "lasts": 45.0,
		"desc": "Deepdelve hauls up three mortars (Cannoneers, mortar tubes fitted) where you click, already built. They're towed away after 45s or when the wave ends."},
	"winter": {"faction": "frostmarch", "name": "Winter's Wrath", "cast": "instant", "uses": 1, "cooldown": 90.0, "icon": "frost",
		"duration": 12.0, "slow": 0.45, "dps": 10.0,
		"desc": "The Covenant calls a blizzard down on the field for 12s: every enemy is slowed hard and chilled for damage. Your troops are wrapped against it and unharmed."},
	"vanguard": {"faction": "monastery", "name": "Order's Vanguard", "cast": "target", "uses": 2, "cooldown": 50.0, "icon": "martial",
		"troops": [["martial", 3, [3, 1, 0, 0]]], "lasts": 40.0,
		"desc": "Three elite Martial Artists of the Order, well trained, join the fight where you click. They leave after 40s or when the wave ends."},
	"golden": {"faction": "freecities", "name": "Golden Company", "cast": "target", "uses": 2, "cooldown": 50.0, "icon": "swordsman",
		"troops": [["swordsman", 2, [1, 1, 0, 0]], ["pikeman", 2, [1, 0, 0, 0]], ["archer", 2, [1, 0, 0, 0]]], "lasts": 45.0,
		"desc": "Free Cities mercenaries, paid in advance: two Swordsmen, two Pikemen and two Archers where you click. Their contract ends after 45s or when the wave does."},
	"convergence": {"faction": "spires", "name": "Arcane Convergence", "cast": "target", "uses": 2, "cooldown": 60.0, "icon": "mage",
		"duration": 15.0, "radius": 150.0, "damage": 14.0, "pulse": 1.0, "slow": 0.25,
		"desc": "The Conclave opens a magical nexus where you click: for 15s it strikes every enemy within 15 ft once a second and slows them."},
}


## CHAMPIONS: id -> a named leader who takes the field herself (or himself), one a campaign
## battle, once their people are in the Line ("needs": a faction; "" = from the start).
## Built on an existing troop kind (`kind`, trained to `tiers`), tougher (`hp`, `damage`:
## multipliers) and never one of the four-path upgrades: their own ability instead.
## Downed, a champion is carried back to the castle and can be sent out again `back`
## seconds later: never lost for good, so no death can break the story.
##   speaker   campaign_data SPEAKERS (name, colour, portrait)
##   aura      {stat: share} for `for` kinds of troops within `aura_r` (all troops: [])
##   ability   name; "cooldown" between uses; its own numbers, read by game/alliance.gd
##   lines     what they say: deploy, ability, down, back
const CHAMPIONS := {
	"hale": {"speaker": "hale", "needs": "", "kind": "swordsman", "tiers": [3, 2, 0, 0], "hp": 2.2, "damage": 1.4,
		"for": ["swordsman", "pikeman"], "aura": {"damage": 0.1, "defense": 0.1}, "aura_r": 170.0,
		"ability": "Hold the Line!", "cooldown": 45.0, "radius": 240.0, "duration": 12.0, "buff": {"damage": 0.3, "defense": 0.3}, "revive": 0.5,
		"desc": "Knights and Pikemen near her fight 10% harder and take 10% less. Hold the Line!: for 12s every Knight and Pikeman within 24 ft deals 30% more and takes 30% less, and the downed among them get back up.",
		"lines": {"deploy": "To your posts! We hold here.", "ability": "Shields up! Hold the Line!", "down": "Get me to the wall... I'm not done.", "back": "Back on my feet. Where do you need me?"}},
	"dagna": {"speaker": "dagna", "needs": "deepdelve", "kind": "alchemist", "tiers": [2, 2, 0, 0], "hp": 2.4, "damage": 1.3,
		"for": ["cannon", "ballista", "tower", "obelisk", "medbay", "statue", "mine"], "aura": {"rate": 0.15}, "aura_r": 200.0,
		"ability": "Grand Repairs", "cooldown": 50.0, "radius": 260.0, "duration": 15.0, "repair": 0.5, "buff": {"rate": 0.4},
		"desc": "Emplacements near her fire 15% faster. Grand Repairs: every emplacement and wall within 26 ft standing is patched up by half, and they fire 40% faster for 15s.",
		"lines": {"deploy": "Right! Who's been treating my guns like firewood?", "ability": "Hammers out, lads! Patch her up!", "down": "Ow. Drag me back, and mind the powder.", "back": "Patched. Now, where were we?"}},
	"ilse": {"speaker": "ilse", "needs": "mercyvale", "kind": "healer", "tiers": [3, 2, 0, 0], "hp": 2.0, "damage": 1.0,
		"for": [], "aura": {"defense": 0.08}, "aura_r": 160.0,
		"ability": "Mass Mending", "cooldown": 55.0, "radius": 320.0, "heal": 0.4, "revive": 0.6,
		"desc": "Every troop near her takes 8% less damage. Mass Mending: every troop on the field heals 40% of its health, and the downed within 32 ft get back up.",
		"lines": {"deploy": "No one is turned away. Not today.", "ability": "Rise. All of you, rise.", "down": "Carry me back... tend the others first.", "back": "I am well enough. Bring me the wounded."}},
	"kaito": {"speaker": "kaito", "needs": "monastery", "kind": "martial", "tiers": [3, 3, 0, 0], "hp": 2.0, "damage": 1.5,
		"for": ["martial"], "aura": {"damage": 0.15, "speed": 0.1}, "aura_r": 180.0,
		"ability": "Hundred Palms", "cooldown": 40.0, "radius": 130.0, "damage_hit": 60.0, "stun": 2.0,
		"desc": "Martial Artists near him strike 15% harder and move 10% faster. Hundred Palms: every enemy within 13 ft is struck hard and stunned for 2s.",
		"lines": {"deploy": "Breathe. Then begin.", "ability": "A hundred palms. One stillness.", "down": "Even the mountain rests. Take me back.", "back": "Rested. Let us continue."}},
	"thorne": {"speaker": "thorne", "needs": "greenwood", "kind": "archer", "tiers": [3, 2, 0, 0], "hp": 2.0, "damage": 1.5,
		"for": ["archer", "assassin"], "aura": {"damage": 0.1}, "aura_r": 200.0,
		"ability": "Warden's Volley", "cooldown": 40.0, "radius": 400.0, "arrows": 12, "damage_hit": 35.0,
		"desc": "Archers and Assassins near her strike 10% harder. Warden's Volley: an arrow into each of the 12 enemies nearest her, hard.",
		"lines": {"deploy": "The Watch keeps its word. Show me the enemy.", "ability": "Loose!", "down": "Back to the trees... I'll find you again.", "back": "The Watch returns."}},
	"ysra": {"speaker": "ysra", "needs": "frostmarch", "kind": "frost", "tiers": [3, 2, 0, 0], "hp": 2.0, "damage": 1.4,
		"for": ["frost"], "aura": {"damage": 0.15}, "aura_r": 200.0,
		"ability": "Frozen Pact", "cooldown": 50.0, "radius": 200.0, "freeze": 3.0, "damage_hit": 25.0,
		"desc": "Frost Witches near her strike 15% harder. Frozen Pact: every enemy within 20 ft is frozen solid for 3s.",
		"lines": {"deploy": "Winter keeps its promises. So do I.", "ability": "Be still.", "down": "The cold will carry me back.", "back": "Winter returns."}},
}

## The Hall of Remembrance (world map): its closing words.
const MEMORIAL_TEXT := "Their names are kept here, and what they did. No one holds the line alone."


## The main mission `m` as the operations won before it leave it (a copy; `m` itself is
## never changed). `won`: the operation ids won.
static func with_operations(m: Dictionary, id: String, won: Array) -> Dictionary:
	var out := m.duplicate(true)
	var done := []
	for op in OPERATIONS:
		if OPERATIONS[op]["for"] != id or not won.has(op):
			continue
		done.append(op)
		var fx: Dictionary = OPERATIONS[op]["effect"]
		var gone: Array = fx.get("no_kinds", [])
		if not gone.is_empty():
			for key in ["pool", "extra"]:
				for w in out.get(key, {}):
					out[key][w] = (out[key][w] as Array).filter(func(k): return not gone.has(k))
			if out.has("pool") and (out["pool"].get(1, []) as Array).is_empty():
				out["pool"][1] = ["goblin"]
		var sq: Array = fx.get("no_squads", [])
		for w in out.get("squads", {}):
			out["squads"][w] = (out["squads"][w] as Array).filter(func(q): return not sq.has(q))
		out["gold"] = int(out.get("gold", 0)) + int(fx.get("gold", 0))
		out["op_intel"] = int(out.get("op_intel", 0)) + int(fx.get("intel", 0))
	out["ops_done"] = done
	return out
