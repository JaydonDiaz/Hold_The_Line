extends RefCounted
## Relics (spec section 22): old things of the peoples of the Line, found on an Expedition.
## Each changes how a battle plays rather than raising everything at once. Applied in battle
## by scripts/game/relics.gd (`main.relics`); held by the Expedition (scripts/expedition/).
##
## Stacking: a relic is unique (never two of one), and no two relics change the same thing
## the same way except through Modifiers' fixed order (each relic's troop modifier has its
## own id, "relic:<id>", so it can't stack with itself). At most MAX_HELD are carried; taking
## another past that means leaving one behind.
## Rarity: how often it's offered (RARITY weights) and what a merchant asks for it.
## Safeguards: the Banner revives once a wave, never again until the next; gold relics
## are a share of what's earned (never gold from nothing, never above +25%); no relic
## lowers an ability's cooldown below half.
##
## "effect" keys (all optional):
##   "mods": {"kinds": [..] or ["all"], "mod": {stat: value}}   troop modifiers (modifiers.gd)
##   "wall_hp": mult        barricades' health
##   "freeze": mult         freezing and chill times (Frost Mages, the Frost ability)
##   "ward": [armor, s]     a troop healed gets this armor for s seconds
##   "sell": mult           gold back from selling
##   "ability_cd": mult     castle abilities' cooldowns
##   "foe_hp": mult         foes' health
##   "bounty": mult         gold from kills
##   "castle": mult         the castle's health
##   "xp": mult             veterancy XP earned
##   "build": mult          emplacements' and walls' cost
##   "oath": true           the first troop downed each wave gets straight back up
##   "rest": mult           healing at an Expedition's rest camp

const MAX_HELD := 6
const RARITY := {"common": 60, "rare": 30, "legendary": 10}
const PRICE := {"common": 90, "rare": 160, "legendary": 260}
const RARITY_COLORS := {"common": Color(0.85, 0.85, 0.85), "rare": Color(0.5, 0.75, 1.0), "legendary": Color(1.0, 0.75, 0.3)}

const RELICS := {
	# The eight of the spec.
	"first_oath": {"name": "Banner of the First Oath", "rarity": "legendary", "kind": "defense",
		"text": "The first troop downed each wave rises again at once, at half health.",
		"lore": "Carried at Ashwatch when the Line was first sworn.", "effect": {"oath": true}},
	"greenwood_fang": {"name": "Greenwood's Fang", "rarity": "rare", "kind": "troop",
		"text": "Assassins strike 25% harder and move 10% faster.",
		"lore": "A wolf's tooth on a cord, from the Woodland Watch.", "effect": {"mods": {"kinds": ["assassin"], "mod": {"damage": 1.25, "speed": 1.1}}}},
	"mountain_heart": {"name": "Heart of the Mountain", "rarity": "common", "kind": "emplacement",
		"text": "Barricades have 50% more health.",
		"lore": "A stone from the deepest seam of Stonehollow.", "effect": {"wall_hp": 1.5}},
	"frozen_tear": {"name": "Frozen Tear", "rarity": "rare", "kind": "troop",
		"text": "Freezing and chill last 40% longer.",
		"lore": "It has never melted, not even in Dawnspire's forges.", "effect": {"freeze": 1.4}},
	"bell_of_mercy": {"name": "Bell of Mercy", "rarity": "rare", "kind": "support",
		"text": "A troop healed takes 25% less damage for 3 seconds.",
		"lore": "Rung over the wounded at Mercy Vale.", "effect": {"ward": [0.25, 3.0]}},
	"free_coin": {"name": "Coin of the Free Cities", "rarity": "common", "kind": "economy",
		"text": "Selling gives back 25% more gold.",
		"lore": "Good in any market from here to the sea.", "effect": {"sell": 1.25}},
	"dawn_ember": {"name": "Ember of Dawnspire", "rarity": "rare", "kind": "offense",
		"text": "The castle's abilities recharge 25% faster.",
		"lore": "A coal from the great beacon, still warm.", "effect": {"ability_cd": 0.75}},
	"broken_crown": {"name": "Broken Crown", "rarity": "legendary", "kind": "risk",
		"text": "Your troops deal 30% more damage; every foe has 20% more health.",
		"lore": "Half of the Ogre King's crown. It wants to be whole.", "effect": {"mods": {"kinds": ["all"], "mod": {"damage": 1.3}}, "foe_hp": 1.2}},
	# More, from the peoples and places of the Line.
	"ledger": {"name": "Quartermaster's Ledger", "rarity": "common", "kind": "economy",
		"text": "Kills pay 20% more gold.",
		"lore": "Every coin counted, every debt paid.", "effect": {"bounty": 1.2}},
	"guild_plans": {"name": "Guild Plans", "rarity": "common", "kind": "emplacement",
		"text": "Emplacements and walls cost 20% less.",
		"lore": "The Engineers' Guild's own drawings, annotated.", "effect": {"build": 0.8}},
	"marching_drum": {"name": "Marching Drum", "rarity": "common", "kind": "mobility",
		"text": "Every troop moves 15% faster.",
		"lore": "Beaten on the long road north.", "effect": {"mods": {"kinds": ["all"], "mod": {"speed": 1.15}}}},
	"shield_rim": {"name": "Rim of the Shield Wall", "rarity": "rare", "kind": "formation",
		"text": "Knights and Pikemen take 10% less damage (armor).",
		"lore": "All that was left of a shield that held a gate for a day.", "effect": {"mods": {"kinds": ["swordsman", "pikeman"], "mod": {"armor": 0.1}}}},
	"veterans_medal": {"name": "Veteran's Medal", "rarity": "rare", "kind": "veterancy",
		"text": "Troops learn 50% faster (veterancy XP).",
		"lore": "Pinned on by Maren Hale herself.", "effect": {"xp": 1.5}},
	"sanctuary_salve": {"name": "Sanctuary Salve", "rarity": "common", "kind": "support",
		"text": "Healers heal 25% more, and rest camps mend half again as much.",
		"lore": "Mercy Vale's recipe, never written down.", "effect": {"mods": {"kinds": ["healer"], "mod": {"damage": 1.25}}, "rest": 1.5}},
	"hawk_feather": {"name": "Hawk's Feather", "rarity": "common", "kind": "troop",
		"text": "Archers reach 12% further.",
		"lore": "From the Woodland Watch's oldest hawk.", "effect": {"mods": {"kinds": ["archer"], "mod": {"range": 1.12}}}},
	"keystone": {"name": "Ashwatch Keystone", "rarity": "rare", "kind": "defense",
		"text": "The castle has 30% more health.",
		"lore": "Prised from the first keep's arch.", "effect": {"castle": 1.3}},
	"conclave_lens": {"name": "Conclave Lens", "rarity": "rare", "kind": "offense",
		"text": "Mages and Frost Mages hit 20% harder.",
		"lore": "Ground by the Mage Conclave to see through the dark.", "effect": {"mods": {"kinds": ["mage", "frost"], "mod": {"damage": 1.2}}}},
	"gamblers_die": {"name": "Gambler's Die", "rarity": "legendary", "kind": "risk",
		"text": "Kills pay 25% more gold; the castle has 30% less health.",
		"lore": "Every face shows six. That's the trouble with it.", "effect": {"bounty": 1.25, "castle": 0.7}},
}


static func info(id: String) -> Dictionary:
	return RELICS.get(id, {})
