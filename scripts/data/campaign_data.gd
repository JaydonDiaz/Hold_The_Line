extends RefCounted
## The story campaign's content, as plain data (campaign.gd works out the state from it):
##   FACTIONS     the eight peoples who can join the Line, and what each one unlocks
##   TERRITORIES  places on the continent map: where they are, what opens them, their missions
##   ROUTES       the roads drawn between territories
##   MISSIONS     one battle each: waves, enemies, starting gold, help on the field, reward
##   SPEAKERS / STORY   who talks, and what they say before and after missions
##
## Unlock keys, used everywhere a thing can be locked (see Campaign.allows):
##   a Data.WARRIORS kind ("archer", "tower", "barricade", ...)
##   "ability:<Data.ABILITIES key>"   ("ability:arrows")
##   "path:<index into Data.CASTLE_PATHS>"   ("path:0" is Fortify)
##   "repair"   the Repair tab (the Engineers mending the castle)

const START_UNLOCKS := ["swordsman", "pikeman"]   # what Ashwatch's garrison has from the start
## Unlocks earned by a milestone, not a people: the key -> the territory that has to be
## secured first. (The Beacon Tower: once Sable Crossing's held, the road north is watched.)
const MILESTONE_UNLOCKS := {"beacon": "sable"}
const BUILDERS := "stonehollow"        # emplacements (not barricades) need the Engineers too...
const LEND_BUILDERS := "engineers"     # ...or a mission that lends them (see MISSIONS "lend")
const ENDING_ALLIES := 8               # every regional alliance: the fully united ending

# Troop training: in the campaign, a unit kind can only take upgrade tiers it has been
# trained for. Tier I is always open; II, III and IV are opened one path at a time with
# training points at the Training Grounds on the map. Every kind trains on its own
# (towers apart from their crews). Tier IV also needs the beacon of the kind's home
# region lit (see TERRITORIES; the Swordsman's home is Ashwatch).
# Unit experience: in a campaign battle every kind of unit (emplacements too) earns XP by
# being used. Each level it reaches gives that kind a training point; a point opens the
# next tier (II, III, IV) of one of its four upgrade paths, so 12 points train it fully.
#   damage    XP per point of damage dealt (summons and copies count for their maker)
#   heal      per HP healed;  revive  per ally brought back
#   gold      per gold a Gold Mine digs;  soak  per point of damage a Barricade takes
#   aura      per second a War Statue spends boosting an ally during a wave
const XP_RATES := {"damage": 1.0, "heal": 1.5, "revive": 150.0, "gold": 12.0, "soak": 0.6, "aura": 4.0}
const XP_FIRST := 2000.0        # XP to a kind's first level (a Swordsmen-only Ashwatch earns about 6000: 2 points)
const XP_GROWTH := 1.2          # each level after that needs this much more than the one before (79k XP in all)
const XP_LOSS_SHARE := 0.5      # a battle lost (or left) counts for this share of its XP
const XP_REPLAY_SHARE := 0.5    # ...and a mission already won, played again, this share (on top)
const FLAWLESS_BONUS := 0.5     # a flawless win (rules.flawless: nothing lost, nobody through) trains this much more
const MAX_TRAINING := 12        # points that train a kind fully: tiers II-IV on all four paths

const FACTIONS := {
	"stonehollow": {"name": "The Engineers' Guild", "home": "Stonehollow", "color": Color(0.85, 0.62, 0.32),
		"unlocks": ["barricade", "repair", "path:0", "tower", "ballista"],
		"gives": "Engineers: emplacements, Towers, Ballistae, barricades, repairs and Fortify",
		"leader": "vell", "folk": ["engineer", "engineer", "engineer"],
		"people": "Stonehollow's masons and engineers, dwarves for the most part, carve their town out of the mountain. Stubborn, proud and practical, they built the beacon towers of the old Line, and they still keep the plans."},
	"greenwood": {"name": "The Woodland Watch", "home": "Greenwood", "color": Color(0.45, 0.85, 0.4),
		"unlocks": ["archer", "assassin", "path:1", "ability:arrows"],
		"gives": "Archers, Elven Assassins, Wall Archers and Arrow Storm",
		"leader": "thorne", "folk": ["archer", "assassin", "archer"],
		"people": "The green-haired elves of the Woodland Watch guard a forest older than any kingdom, beside the Fae who keep its oldest groves. Their archers shoot from the high branches; their assassins walk unseen beneath them. Wary, they trust no road they did not cut themselves, and no promise they have not seen kept."},
	"deepdelve": {"name": "The Mining Guild", "home": "Deepdelve", "color": Color(1.0, 0.8, 0.3),
		"unlocks": ["mine", "cannon"],
		"gives": "Gold Mines and Cannoneers",
		"leader": "dagna", "folk": ["miner", "miner"],   # and a gun crew test-firing a cannon (cutscene.gd)
		"people": "Under the eastern peaks, the dwarven miners of Deepdelve dig gold and iron and cast cannon in roaring forges. Loud, generous and quick to bargain, their gold once paid for half the Line, and they have argued with Stonehollow's guild over it ever since."},
	"mercyvale": {"name": "The Sanctuary", "home": "Mercy Vale", "color": Color(0.95, 0.95, 0.7),
		"unlocks": ["healer", "medbay", "ability:heal"],
		"gives": "Healers, Medic Bays and Healing Light",
		"leader": "ilse", "folk": ["healer", "healer", "healer"],
		"people": "In the valley of shrines, the healers of the Sanctuary tend anyone wounded who reaches their gates, friend or foe, of any people. Gentle but unbending, they have sworn never to turn anyone away."},
	"frostmarch": {"name": "The Northern Covenant", "home": "Frostmarch", "color": Color(0.6, 0.88, 1.0),
		"unlocks": ["frost", "ability:frost"],
		"gives": "Frost Witches and Frost Orb",
		"leader": "ysra", "folk": ["frost", "frost", "frost"],
		"people": "In the frozen passes of the north, the frost witches of the Covenant keep old pacts with winter itself. Solemn and self-reliant, they remember every promise the south ever broke, and every winter the south left them to face alone."},
	"freecities": {"name": "The Free Cities", "home": "The Free Cities", "color": Color(1.0, 0.6, 0.85),
		"unlocks": ["bard", "alchemist", "statue", "ability:horn"],
		"gives": "Bards, Alchemists, War Statues and Rally Horn",
		"leader": "coralie", "folk": ["bard", "alchemist", "bard"],
		"people": "The Free Cities glitter with music, markets and alchemy, and with folk of every people. Clever, worldly and always practical, their councils have stayed out of every war, and some say they profited from all of them."},
	"monastery": {"name": "The Martial Order", "home": "The High Monastery", "color": Color(1.0, 0.5, 0.35),
		"unlocks": ["martial"],
		"gives": "Martial Artists",
		"leader": "kaito", "folk": ["martial", "martial", "martial"],
		"people": "High on the mountain, the fighters of the Martial Order train body and spirit in silence, and take disciples of any people. Disciplined and humble, they swore long ago to serve no king's ambition."},
	"spires": {"name": "The Mage Conclave", "home": "The Arcane Spires", "color": Color(0.75, 0.55, 1.0),
		"unlocks": ["mage", "obelisk", "gateway", "path:2", "path:3", "ability:fireball", "ability:lightning"],
		"gives": "Mages, Arcane Obelisks, Runic Gateways, Wall Mages, Ability Power, Fireball and Thunderstrike",
		"leader": "ysolde", "folk": ["mage", "mage", "mage"],
		"people": "In towers of crystal and starglass, the mages of the Conclave study the deepest arts of every people: elven, dwarven, Marshborn and older still. Brilliant and secretive, they alone remember how the beacons were truly lit."},
}

# A territory is a short regional campaign:
#   missions   its required missions, played in order. The one whose "reward" is the
#              territory's people brings them into the Line (usually the first); winning
#              the last lights the territory's beacon: it's secured.
#   optional   missions that open once its people have joined (or, with no people, once
#              its first mission is won); they never count toward the beacon. Their reward
#              is training points for a unit of the region on the first win (a mission's
#              "bonus_points": {kind: n}, 1 or 2): help for a player who's struggling,
#              never needed, and given once, so there's nothing to farm.
#   requires   what opens it: {"joined": [territories]} (their people joined, or their
#              first mission won), {"all": [territories]} (secured: their beacons lit) and/or
#              {"any": [territories], "count": n} (n of those beacons lit).
#   known      shown on the map from the start (as the goal), even before it's reachable.
#   beacon     false: no beacon (Sable Crossing, only the bridge between south and north):
#              winning its missions secures it (opening what needs it), lighting nothing.
# A mission may have "requires" of its own (same keys) before it can be played.
# Territories with no missions yet are reachable but have nothing to play (later phases).
const TERRITORIES := {
	"ashwatch": {"name": "Ashwatch Keep", "pos": Vector2(250, 640), "faction": "", "act": 1,
		"requires": {}, "missions": ["ashwatch", "ashwatch_road"],
		"blurb": "Your frontier keep, at the southern edge of the continent. Half its garrison rode south a week ago and never came back."},
	"stonehollow": {"name": "Stonehollow", "pos": Vector2(430, 566), "faction": "stonehollow", "act": 1,
		"requires": {"joined": ["ashwatch"]}, "missions": ["stonehollow", "stonehollow_workshops"], "optional": ["sh_rings"],
		"blurb": "A guild town cut into the mountain. Its masons raised the old beacon towers, and they still keep the plans."},
	"greenwood": {"name": "Greenwood", "pos": Vector2(118, 452), "faction": "greenwood", "act": 2,
		"requires": {"joined": ["stonehollow"]}, "missions": ["gw_exodus", "gw_watchfires"], "optional": ["gw_trail"],
		"blurb": "Deep forest held by the Woodland Watch, elven archers who trust no road they didn't cut themselves."},
	"mercyvale": {"name": "Mercy Vale", "pos": Vector2(300, 468), "faction": "mercyvale", "act": 2,
		"requires": {"joined": ["stonehollow"]}, "missions": ["mv_wounded", "mv_sanctuary"], "optional": ["mv_relief"],
		"blurb": "A valley of hospices and shrines. The Sanctuary takes in anyone wounded, from any side."},
	"deepdelve": {"name": "Deepdelve", "pos": Vector2(506, 452), "faction": "deepdelve", "act": 2,
		"requires": {"joined": ["stonehollow"]}, "missions": ["dd_entrance", "dd_orerun"], "optional": ["dd_last"],
		"blurb": "Mine shafts and smelters under the eastern peaks. The Mining Guild's gold paid for half the old Line."},
	"sable": {"name": "Sable Crossing", "pos": Vector2(300, 352), "faction": "", "act": 2, "beacon": false,
		"requires": {"all": ["ashwatch", "stonehollow"], "any": ["greenwood", "mercyvale", "deepdelve"], "count": 2}, "missions": ["sable_crossing"],
		"operations": ["op_siege_camp", "op_depot", "op_scouts"],
		"blurb": "The only bridge over the Sable river. Whoever holds it decides whether the south and north ever meet."},
	"frostmarch": {"name": "Frostmarch", "pos": Vector2(112, 214), "faction": "frostmarch", "act": 3,
		"requires": {"all": ["sable"]}, "missions": ["fm_pass", "fm_vigil"], "optional": ["fm_whiteout", "fm_thaw"],
		"blurb": "Snowbound passes where the Northern Covenant's frost witches have kept to themselves for generations."},
	"monastery": {"name": "The High Monastery", "pos": Vector2(300, 236), "faction": "monastery", "act": 3,
		"requires": {"all": ["sable"]}, "missions": ["mo_steps", "mo_gate"], "optional": ["mo_dawn", "mo_ringed"],
		"blurb": "A mountain monastery whose fighters have sworn to serve no king's ambitions."},
	"freecities": {"name": "The Free Cities", "pos": Vector2(510, 268), "faction": "freecities", "act": 3,
		"requires": {"all": ["sable"]}, "missions": ["fc_market", "fc_council"], "optional": ["fc_carnival"],
		"blurb": "Rich merchant cities that have stayed out of the war, and some say profited from it."},
	"spires": {"name": "The Arcane Spires", "pos": Vector2(472, 136), "faction": "spires", "act": 4,
		"requires": {"any": ["frostmarch", "monastery", "freecities"], "count": 2}, "missions": ["sp_circle", "sp_relight"], "optional": ["sp_archive"],
		"blurb": "The towers of the Mage Conclave, keepers of the beacon network's oldest secrets."},
	"dawnspire": {"name": "Dawnspire Citadel", "pos": Vector2(250, 76), "faction": "", "act": 4, "known": true,
		"requires": {"all": ["spires"]}, "missions": ["ds_assault"],
		"blurb": "The ancient heart of the Line. Its central beacon has been dark for two hundred years."},
}

const ROUTES := [["ashwatch", "stonehollow"], ["stonehollow", "greenwood"], ["stonehollow", "mercyvale"],
	["stonehollow", "deepdelve"], ["greenwood", "sable"], ["mercyvale", "sable"], ["deepdelve", "sable"],
	["sable", "frostmarch"], ["sable", "monastery"], ["sable", "freecities"], ["frostmarch", "spires"],
	["monastery", "spires"], ["freecities", "spires"], ["spires", "dawnspire"]]

# A mission:
#   waves        how many waves to survive; clearing the last one wins
#   level        enemy strength on wave 1 (as in Classic's wave numbers); +1 each wave
#   gold         starting gold
#   count        enemies per wave: [base, extra per wave]
#   pool         wave -> enemy kinds that join the mix from that wave on
#   extra        wave -> enemies added to that wave on top of the mix
#   thin         wave -> share of the mix that wave sends (a miniboss's wave: fewer round it)
#   elites       wave -> how many elites (otherwise by the act: elites_data.gd CAMPAIGN)
#   notes        wave -> a message shown when it starts
#   allies       units on the field from the start, free: {"kind", "at", "built"}
#   lend         unlock keys usable in this mission only (the locals' help)
#   reward       the faction that joins the Line on victory ("" = none)
#   track        story flag -> kind: set if one of the starting allies of that kind is still standing at the end
#   mood         the field's light (an ambience.gd mood)
#   map          the battlefield it's fought on (maps.gd)
#   intro / outro   STORY keys: before the first wave, and on the map after a win
#   type         the battle's rules (scripts/mission/rules.gd): "castle" (the default),
#                "pass" (Hold the Pass: no castle, at most "limit" enemies may get through),
#                "positions" (Multiple Positions: "objectives" to keep standing),
#                "evac", "escort" and the rest of scripts/mission/ (each documents its keys)
#   help         what each allied people sends ({faction: {"note", "allies", "gold", "free",
#                "down_time", "walls"}}, see main._send_help): only peoples who've joined
#   bonus_points an optional mission's reward: {kind: n} training points, on the first win
#   pace         {"auto": "forced"}: auto-play is locked on; "deploy": seconds to set up
#                first; "window": seconds from the last of a wave arriving to the next wave
#                (default 25: time to finish it off, rest and reset)
#   requires     what has to happen in the campaign before it can be played (see TERRITORIES)
const MISSIONS := {
	"ashwatch": {"name": "The Ridge Fires", "territory": "ashwatch", "waves": 4, "level": 3, "gold": 280,
		"count": [10, 4], "mood": "normal", "map": "ashwatch_ridge",
		"pool": {1: ["goblin", "goblin"], 2: ["wolf"], 3: ["orc"]},
		"extra": {3: ["orc", "orc", "skeleton_archer"], 4: ["orc", "orc", "orc", "wolf", "wolf", "troll", "troll", "skeleton_archer", "skeleton_archer"]},
		"notes": {2: "Wolves! They run straight for the walls.", 4: "Their vanguard is coming in force!"},
		"allies": [{"kind": "swordsman", "at": Vector2(250, 470)}, {"kind": "swordsman", "at": Vector2(390, 470)}],
		"lend": [], "reward": "",
		"intro": "ashwatch_intro", "outro": "ashwatch_outro"},
	"stonehollow": {"name": "The Quarry Road", "territory": "stonehollow", "waves": 5, "level": 4, "gold": 340,
		"count": [6, 2], "mood": "normal", "map": "stonehollow_quarry",
		"pool": {1: ["goblin", "orc"], 2: ["wolf"], 3: ["sapper"], 4: ["orc"]},
		"extra": {2: ["skeleton_archer"], 3: ["troll", "skeleton_archer"], 4: ["skeleton_archer", "skeleton_archer", "troll"],
			5: ["troll", "skeleton_archer", "skeleton_archer", "orc"]},
		"notes": {3: "Sappers! They'll blow holes in any wall in their way.", 5: "Trolls at the quarry gate!"},
		"allies": [{"kind": "swordsman", "at": Vector2(220, 520)}, {"kind": "swordsman", "at": Vector2(420, 520)}],
		"lend": ["barricade", "repair", "engineers"], "reward": "stonehollow", "track": {},
		"intro": "stonehollow_intro", "outro": "stonehollow_outro"},
	"stonehollow_workshops": {"name": "Protect the Workshops", "territory": "stonehollow", "type": "positions",
		"objectives": [{"id": "west", "kind": "workshop", "name": "West Workshop", "at": Vector2(186, 664), "hp": 700},
			{"id": "forge", "kind": "workshop", "name": "Forge", "at": Vector2(320, 612), "hp": 700},
			{"id": "east", "kind": "workshop", "name": "East Workshop", "at": Vector2(454, 664), "hp": 700}],
		"can_lose": 1,
		"waves": 5, "level": 4, "gold": 360, "count": [5, 2], "mood": "normal", "map": "stonehollow_quarry",
		"pool": {1: ["goblin", "orc"], 2: ["wolf"], 3: ["sapper"], 4: ["orc"]},
		"extra": {2: ["skeleton_archer"], 3: ["troll"], 4: ["skeleton_archer", "skeleton_archer"],
			5: ["troll", "orc", "orc"]},
		"squads": {4: ["Breaching Party"]},
		"notes": {1: "Keep the workshops standing: lose two and the guild's work is lost.", 3: "Sappers! Wall off the workshops.",
			5: "A Troll is coming for the workshops!"},
		"allies": [{"kind": "swordsman", "at": Vector2(240, 470)}, {"kind": "swordsman", "at": Vector2(400, 470)}],
		"lend": [], "reward": "", "track": {},
		"intro": "stonehollow_workshops_intro", "outro": "stonehollow_workshops_outro"},
	"ashwatch_road": {"name": "The Armoury Wagon", "territory": "ashwatch", "type": "escort", "waves": 99,
		"level": 6, "gold": 360, "count": [8, 3], "mood": "normal", "map": "convoy_pass",
		"requires": {"joined": ["stonehollow"]},
		"convoy": {"name": "Armoury Wagon", "cargo": "arms", "speed": 20.0, "hp": 900, "patch": 0.15,
			"zones": [
				{"map": "convoy_pass", "name": "The Guild Pass", "ambushes": [
					{"at": 0.3, "note": "Raiders on the slopes! They want those swords.", "group": [["orc", Vector2(230, 460)], ["goblin", Vector2(250, 400)], ["goblin", Vector2(400, 400)], ["skeleton_archer", Vector2(420, 330)], ["wolf", Vector2(206, 300)]]},
					{"at": 0.7, "note": "They've blocked the top of the pass!", "group": [["orc", Vector2(260, 160)], ["orc", Vector2(380, 160)], ["goblin", Vector2(320, 130)], ["skeleton_archer", Vector2(330, 60)]]}]},
				{"map": "convoy_meadow", "name": "The Lowland Road", "ambushes": [
					{"at": 0.3, "note": "Raiders out of the copses!", "group": [["orc", Vector2(600, 590)], ["goblin", Vector2(580, 615)], ["goblin", Vector2(60, 520)], ["wolf", Vector2(40, 570)], ["wolf", Vector2(60, 600)]]},
					{"at": 0.7, "note": "Sappers! They mean to blow the wagon apart.", "group": [["sapper", Vector2(500, 290)], ["sapper", Vector2(130, 330)], ["orc", Vector2(545, 280)], ["skeleton_archer", Vector2(520, 160)]]}]},
				{"map": "convoy_ridge", "name": "The Climb to Ashwatch", "ambushes": [
					{"at": 0.3, "note": "Down from the boulders!", "group": [["orc", Vector2(170, 520)], ["orc", Vector2(470, 500)], ["skeleton_archer", Vector2(260, 330)], ["goblin", Vector2(470, 350)], ["wolf", Vector2(510, 470)]]},
					{"at": 0.7, "note": "A Troll on the ridge road, in sight of the keep!", "group": [["troll", Vector2(320, 140)], ["orc", Vector2(260, 160)], ["orc", Vector2(400, 180)], ["skeleton_archer", Vector2(480, 260)]]}]}]},
		"pace": {"auto": "forced", "deploy": 20},
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["wolf", "skeleton_archer"], 3: ["sapper"], 5: ["orc", "skeleton_archer"]},
		"notes": {1: "Bring the Armoury Wagon home to Ashwatch. Raiders will go for the wagon: J or right-click it to have troops follow it."},
		"allies": [{"kind": "swordsman", "at": Vector2(270, 640)}, {"kind": "swordsman", "at": Vector2(370, 640)}],
		"lend": [], "reward": "", "track": {},
		"intro": "ashwatch_road_intro", "outro": "ashwatch_road_outro"},
	# --- Greenwood: the Woodland Watch ------------------------------------------------------
	"gw_exodus": {"name": "The Forest Exodus", "territory": "greenwood", "type": "evac", "waves": 99, "level": 5, "gold": 320,
		"evac": {"routes": [[Vector2(155, 150), Vector2(170, 260), Vector2(160, 420), Vector2(250, 560), Vector2(320, 740)],
				[Vector2(320, 150), Vector2(320, 400), Vector2(320, 740)],
				[Vector2(490, 150), Vector2(475, 260), Vector2(480, 420), Vector2(390, 560), Vector2(320, 740)]],
			"groups": 8, "size": 5, "every": 12.0, "first": 3.0, "hp": 45, "speed": 28.0, "need": 28},
		"pace": {"auto": "forced", "deploy": 22},
		"count": [9, 3], "mood": "normal", "map": "greenwood_roads",
		"pool": {1: ["goblin", "wolf", "wolf"], 2: ["skeleton_archer", "wolf"], 3: ["bat"], 4: ["wolf"], 5: ["orc"]},
		"notes": {1: "The Watch's families are coming down the forest roads. Save at least 28. An elven Assassin of the Watch fights with you: he goes for the archers behind their line.",
			3: "Bats! The Watch's archers can bring them down."},
		"allies": [{"kind": "archer", "at": Vector2(240, 560)}, {"kind": "archer", "at": Vector2(400, 560)}, {"kind": "assassin", "at": Vector2(320, 520)}],
		"lend": [], "reward": "greenwood", "track": {},
		"intro": "gw_exodus_intro", "outro": "gw_exodus_outro"},
	"gw_watchfires": {"name": "The Watchfires", "territory": "greenwood", "type": "positions", "waves": 6, "level": 5, "gold": 360,
		"objectives": [{"id": "west", "kind": "watchtower", "name": "West Watchfire", "at": Vector2(180, 600), "hp": 850},
			{"id": "mid", "kind": "watchtower", "name": "Middle Watchfire", "at": Vector2(320, 560), "hp": 850},
			{"id": "east", "kind": "watchtower", "name": "East Watchfire", "at": Vector2(460, 600), "hp": 850}],
		"can_lose": 1,
		"count": [7, 3], "mood": "normal", "map": "greenwood_roads",
		"pool": {1: ["goblin", "wolf"], 2: ["skeleton_archer"], 3: ["bat", "orc"], 5: ["troll"]},
		"extra": {4: ["beast_handler", "wolf", "wolf"], 6: ["troll", "orc", "orc"]},
		"notes": {1: "Keep the watchfires burning: lose two and the forest goes dark.", 4: "A Beast Handler, and its wolves! Kill the handler and the pack scatters.",
			6: "Trolls on the forest roads!"},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "gw_watchfires_intro", "outro": "gw_watchfires_outro"},
	"gw_trail": {"name": "The Hunter's Trail", "territory": "greenwood", "waves": 5, "level": 5, "gold": 360,
		"count": [8, 3], "mood": "normal", "map": "greenwood_roads", "bonus_points": {"archer": 1},
		"pool": {1: ["wolf", "wolf", "goblin"], 2: ["bat"], 3: ["skeleton_archer", "orc"]},
		"extra": {4: ["beast_handler", "wolf", "wolf"], 5: ["hollowfang", "wolf", "wolf", "orc"]}, "thin": {5: 0.5},
		"notes": {1: "The pack that's been hunting the Watch's trails. Run them down.", 4: "A Beast Handler: the wolves round it fight together. Kill it first.",
			5: "The Hollowfang, the beast that leads the pack! A scout or a spotter shows it. Keep your troops together."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "gw_trail_intro", "outro": "gw_trail_outro"},
	# --- Mercy Vale: the Sanctuary -----------------------------------------------------------
	"mv_wounded": {"name": "The Wounded Road", "territory": "mercyvale", "type": "evac", "waves": 99, "level": 5, "gold": 320,
		"evac": {"routes": [[Vector2(130, 130), Vector2(200, 200), Vector2(215, 300), Vector2(120, 380), Vector2(40, 440), Vector2(50, 480),
					Vector2(140, 600), Vector2(320, 740)],
				[Vector2(510, 130), Vector2(440, 200), Vector2(425, 300), Vector2(520, 380), Vector2(600, 440), Vector2(590, 480),
					Vector2(500, 600), Vector2(320, 740)]],
			"groups": 9, "size": 4, "every": 11.0, "first": 3.0, "hp": 35, "speed": 26.0, "need": 26},
		"pace": {"auto": "forced", "deploy": 22},
		"count": [9, 3], "mood": "normal", "map": "mercy_fields",
		"pool": {1: ["goblin", "wolf", "wolf"], 2: ["orc", "wolf"], 3: ["skeleton_archer"], 4: ["wolf"]},
		"notes": {1: "The wounded are coming in down both flanks. Get at least 26 to the hospice."},
		"allies": [{"kind": "healer", "at": Vector2(320, 600)}],
		"lend": [], "reward": "mercyvale", "track": {},
		"intro": "mv_wounded_intro", "outro": "mv_wounded_outro"},
	"mv_sanctuary": {"name": "The Last Sanctuary", "territory": "mercyvale", "waves": 6, "level": 4, "gold": 440,
		"count": [6, 2], "mood": "normal", "map": "mercy_fields",
		"pool": {1: ["orc", "wolf"], 2: ["goblin"], 3: ["skeleton_archer"]},
		"extra": {3: ["skeleton_archer"], 4: ["oathbreaker"], 5: ["orc", "orc", "oathbreaker"], 6: ["mourning_hand", "skeleton_archer"]}, "thin": {6: 0.5},
		"notes": {1: "Long waves, Commander: keep your troops alive and the hospice will hold.", 3: "Skeleton Archers, wearing the line down from range.",
			4: "An Oathbreaker! Get out of its violet ring, or it cuts your troops off from songs, wards and healing.",
			6: "The Mourning Hand, come for the Sanctuary's wounded! Raise your downed troops fast, and keep out of its rotting rings."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "mv_sanctuary_intro", "outro": "mv_sanctuary_outro"},
	# --- Deepdelve: the Mining Guild ---------------------------------------------------------
	"dd_entrance": {"name": "The Mine Entrance", "territory": "deepdelve", "waves": 5, "level": 6, "gold": 340,
		"count": [8, 3], "mood": "normal", "map": "deepdelve_switchbacks",
		"pool": {1: ["goblin", "orc"], 2: ["sapper"], 3: ["troll"], 4: ["orc", "ogre"]},
		"extra": {3: ["sapper", "sapper", "burrower"], 4: ["troll", "burrower"], 5: ["iron_butcher", "sapper"]}, "thin": {5: 0.5},
		"squads": {5: ["Iron Assault"]},
		"notes": {1: "They're at the mine. Hold the canyon road.", 2: "Sappers! Keep them off your walls and the cannon.",
			3: "A Burrower, tunnelling under the road! Send a troop onto its mound to dig it out.",
			5: "The Iron Butcher, at the head of their siege! Get out of its hammer's ring, then strike while it pulls the hammer free."},
		"allies": [{"kind": "cannon", "at": Vector2(320, 600), "built": true}, {"kind": "mine", "at": Vector2(560, 680), "built": true}],
		"lend": [], "reward": "deepdelve", "track": {},
		"intro": "dd_entrance_intro", "outro": "dd_entrance_outro"},
	"dd_orerun": {"name": "The Ore Run", "territory": "deepdelve", "type": "escort", "waves": 99, "level": 5, "gold": 380,
		"convoy": {"name": "Ore cart", "speed": 20.0, "hp": 1300, "patch": 0.15,
			"zones": [
				{"map": "convoy_ridge", "ambushes": [
					{"at": 0.3, "note": "Down from the boulders!", "group": [["orc", Vector2(170, 520)], ["orc", Vector2(470, 500)], ["goblin", Vector2(470, 350)], ["goblin", Vector2(160, 380)]]},
					{"at": 0.7, "note": "They've blocked the ridge road!", "group": [["troll", Vector2(320, 140)], ["orc", Vector2(260, 160)], ["sapper", Vector2(400, 180)]]}]},
				{"map": "convoy_pass", "ambushes": [
					{"at": 0.3, "note": "They're coming down the slopes!", "group": [["orc", Vector2(230, 460)], ["orc", Vector2(410, 460)], ["goblin", Vector2(250, 400)], ["goblin", Vector2(400, 400)]]},
					{"at": 0.7, "note": "Trolls hold the top of the pass!", "group": [["troll", Vector2(320, 110)], ["orc", Vector2(260, 160)], ["orc", Vector2(380, 160)]]}]}]},
		"pace": {"auto": "forced", "deploy": 20},
		"count": [7, 3], "mood": "normal", "map": "convoy_ridge",
		"pool": {1: ["goblin", "goblin"], 2: ["wolf", "skeleton_archer"], 3: ["orc", "sapper"], 4: ["skeleton_archer"], 5: ["ogre"]},
		"notes": {1: "Get the ore cart over the ridge and through the pass to the foundries. Right-click it (or J) to follow it."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "dd_orerun_intro", "outro": "dd_orerun_outro"},
	# --- Sable Crossing: the Ash Marshal -----------------------------------------------------
	# --- Frostmarch: the Northern Covenant (Phase 4) ------------------------------------------
	# The first northern mission is meant to be fair whatever the south gave you: the Covenant
	# lends two Frost Witches, and Frost Witches can be hired for this battle, so Slimes can
	# always be hurt even if the two lent fall.
	"fm_pass": {"name": "The Frozen Pass", "territory": "frostmarch", "type": "pass", "limit": 18, "waves": 8, "level": 4, "gold": 500,
		"count": [6, 2], "mood": "normal", "map": "frostmarch_pass",
		"weather": {"blizzard": {"first": 30.0, "every": 45.0, "length": 10.0, "warn": 10.0}},
		"pool": {1: ["goblin", "wolf"], 2: ["orc", "skeleton_archer"], 3: ["slime", "slime"], 4: ["troll"], 5: ["orc"]},
		"extra": {3: ["slime", "slime"], 5: ["troll", "slime"], 6: ["orc", "slime"], 8: ["troll", "slime", "orc"]},
		"notes": {1: "Hold the pass: no more than 18 of them may get through. Blizzards blow in off the peaks.",
			3: "Slimes! Blades and arrows sink into them: only frost, magic, ki, alchemy or explosives hurt them (or ice them first).",
			4: "A Troll! Thin ice won't hold it: lure it out onto the edges of the lake.",
			8: "Their last push through the pass, Trolls and all!"},
		"allies": [{"kind": "frost", "at": Vector2(280, 560)}, {"kind": "frost", "at": Vector2(360, 560)}],
		"lend": ["frost"], "reward": "frostmarch", "track": {"witches_stood": "frost"},
		"intro": "fm_pass_intro", "outro": "fm_pass_outro"},
	"fm_vigil": {"name": "The Covenant's Vigil", "territory": "frostmarch", "type": "positions", "waves": 8, "level": 4, "gold": 520,
		"objectives": [{"id": "west", "kind": "stone", "name": "West Stone", "at": Vector2(140, 520), "hp": 1100},
			{"id": "lake", "kind": "stone", "name": "Lake Stone", "at": Vector2(320, 486), "hp": 1100},
			{"id": "east", "kind": "stone", "name": "East Stone", "at": Vector2(500, 520), "hp": 1100}],
		"can_lose": 1,
		"count": [6, 2], "mood": "normal", "map": "frostmarch_lake",
		"weather": {"blizzard": {"first": 35.0, "every": 50.0, "length": 10.0, "warn": 10.0}},
		"pool": {1: ["goblin", "orc", "goblin"], 2: ["wolf", "skeleton_archer"], 3: ["slime"], 5: ["orc"]},
		"extra": {4: ["troll"], 5: ["slime", "runestone_golem"], 6: ["troll", "orc"], 7: ["orc", "runestone_golem"], 8: ["pale_colossus", "orc", "slime"]}, "thin": {8: 0.5},
		"notes": {1: "Keep the standing stones up through the rite: lose two and it fails.",
			4: "Trolls on the lake! The thin ice round the Lake Stone won't take their weight.",
			5: "A Runestone Golem! Frost and magic slide off its runes; blades and blasts bite. Get clear when it rears up.",
			6: "Trolls on the lake again!", 8: "The Pale Colossus, and its blizzard! Spread out: its frost falls where troops crowd."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "fm_vigil_intro", "outro": "fm_vigil_outro"},
	"fm_whiteout": {"name": "Whiteout", "territory": "frostmarch", "type": "escort", "waves": 99, "level": 6, "gold": 440,
		"convoy": {"name": "Lamp-oil sled", "cargo": "sled", "speed": 18.0, "hp": 1200, "patch": 0.15,
			"zones": [
				{"map": "frostmarch_crossing", "name": "The Long Lake", "ambushes": [
					{"at": 0.3, "note": "Out of the snow! Wolves and Slimes on the ice!", "group": [["wolf", Vector2(160, 470)], ["wolf", Vector2(480, 420)], ["slime", Vector2(200, 380)], ["slime", Vector2(460, 520)], ["orc", Vector2(330, 260)]]},
					{"at": 0.65, "note": "A Troll on the lake: mind the thin ice!", "group": [["troll", Vector2(450, 300)], ["orc", Vector2(200, 260)], ["slime", Vector2(260, 200)], ["skeleton_archer", Vector2(420, 150)]]}]}]},
		"pace": {"auto": "forced", "deploy": 20},
		"count": [5, 2], "mood": "normal", "map": "frostmarch_crossing", "bonus_points": {"frost": 1},
		"weather": {"blizzard": {"first": 15.0, "every": 30.0, "length": 14.0, "warn": 10.0, "whiteout": true}},
		"pool": {1: ["wolf", "goblin"], 2: ["slime", "orc"], 3: ["skeleton_archer"], 4: ["troll"]},
		"notes": {1: "Get the lamp oil across the lake to the witches' hall. In the whiteout you'll see them late: keep troops round the sled."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "fm_whiteout_intro", "outro": "fm_whiteout_outro"},
	# --- The High Monastery: the Martial Order (Phase 4) ---------------------------------------
	# Wyverns first fly here, so the first Monastery mission has to give every southern
	# alliance something that hits them: the Order lends three masters already trained in
	# Spirit Bolts (ki that reaches the air), and Martial Artists can be hired for this battle
	# (Spirit Bolts is a tier I upgrade, no training needed).
	"mo_steps": {"name": "The Thousand Steps", "territory": "monastery", "type": "retreat", "waves": 99, "level": 5, "gold": 480,
		"limit": 14, "stream": 2.2, "stream_from": 3,
		"retreat": {"lines": [{"y": 176, "name": "Upper Terrace", "time": 50}, {"y": 312, "name": "Prayer Terrace", "time": 45},
				{"y": 450, "name": "Garden Terrace", "time": 45}, {"y": 584, "name": "Gate Terrace", "time": 40}],
			"extract": {"y": 676, "time": 25, "need": 6}},
		"pace": {"auto": "forced", "deploy": 25},
		"count": [5, 2], "mood": "normal", "map": "monastery_steps",
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["wolf", "skeleton_archer"], 4: ["orc"], 6: ["troll"]},
		"extra": {3: ["wyvern"], 5: ["wyvern", "orc"], 7: ["wyvern", "wyvern", "troll"]},
		"notes": {1: "Hold each terrace, then fall back down the stairs when the bell sounds [Y]. Get at least 6 troops out at the gate.",
			3: "A Wyvern! Blades can't reach it: Spirit Bolts, arrows and magic can.",
			7: "Wyverns over the terraces, and the whole army behind them!"},
		"allies": [{"kind": "martial", "at": Vector2(240, 206), "tiers": [1, 0, 0, 0]}, {"kind": "martial", "at": Vector2(320, 206), "tiers": [1, 0, 0, 0]},
			{"kind": "martial", "at": Vector2(400, 206), "tiers": [1, 0, 0, 0]}],
		"lend": ["martial"], "reward": "monastery", "track": {"masters_stood": "martial"},
		"intro": "mo_steps_intro", "outro": "mo_steps_outro"},
	# The bells: the towers are the mission's objectives, and each can be rung once a wave
	# while it stands (click it, or K) to stun every enemy round it.
	"mo_gate": {"name": "The Trial of the Gate", "territory": "monastery", "type": "positions", "waves": 8, "level": 5, "gold": 520,
		"objectives": [{"id": "west", "kind": "bell", "name": "West Bell", "at": Vector2(150, 480), "hp": 1300},
			{"id": "dawn", "kind": "bell", "name": "Dawn Bell", "at": Vector2(320, 430), "hp": 1300},
			{"id": "east", "kind": "bell", "name": "East Bell", "at": Vector2(490, 480), "hp": 1300}],
		"can_lose": 1, "bells": {"at": []},
		"count": [5, 2], "mood": "normal", "map": "monastery_gate",
		"pool": {1: ["goblin", "orc", "goblin"], 2: ["wolf", "skeleton_archer"], 3: ["orc"], 5: ["slime"], 6: ["ogre"]},
		"extra": {4: ["wyvern"], 5: ["troll"], 6: ["skeleton_archer", "siege_crew"], 7: ["troll", "orc"], 8: ["troll", "wyvern", "orc", "siege_crew"]},
		"squads": {7: ["Piercing Volley"]},
		"notes": {1: "Keep the bell towers standing: lose two and the trial fails. Ring a bell [K, or click it] to stun everything round it, once a wave.",
			4: "A Wyvern over the courtyard! Spirit Bolts (a Martial Artist's first upgrade) reach it.", 5: "Slimes! Ki, frost, magic, alchemy and explosives hurt them.",
			6: "A Siege Crew! It'll build a mangonel out of the bells' reach and shell the towers: sally out and stop it.", 8: "The last of them, at the gate!"},
		"allies": [{"kind": "martial", "at": Vector2(230, 470), "tiers": [1, 0, 0, 0]}, {"kind": "martial", "at": Vector2(410, 470), "tiers": [1, 0, 0, 0]},
			{"kind": "martial", "at": Vector2(320, 520), "tiers": [1, 0, 0, 0]}],
		"lend": [], "reward": "", "track": {},
		"intro": "mo_gate_intro", "outro": "mo_gate_outro"},
	"mo_dawn": {"name": "The Bells of Dawn", "territory": "monastery", "type": "capture", "waves": 99, "level": 6, "gold": 460,
		"capture": {"at": Vector2(320, 440), "radius": 84.0, "name": "the bell court", "time": 20.0, "hold": 60.0, "limit": 200.0},
		"bells": {"at": [Vector2(150, 480), Vector2(490, 480)]},
		"pace": {"auto": "forced", "deploy": 18},
		"count": [7, 2], "mood": "normal", "map": "monastery_gate", "battle": "dawn", "bonus_points": {"martial": 1},
		"pool": {1: ["goblin", "orc"], 2: ["wolf", "skeleton_archer"], 3: ["orc"], 5: ["troll"]},
		"extra": {3: ["wyvern"], 5: ["wyvern"]},
		"squads": {4: ["Iron Assault"], 6: ["Piercing Volley"]},
		"notes": {1: "Take the bell court and hold it till dawn. Stand a troop by a bell tower to ring it [K]."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "mo_dawn_intro", "outro": "mo_dawn_outro"},
	# --- The Free Cities: the Council (Phase 4) ------------------------------------------------
	# Business as the cities do it, all optional: a contract offered at the start (a bond
	# paid to sign, gold for every wave held to its terms, void once broken; contracts.gd),
	# and sellswords to hire any time, already trained (no need of the kinds they bring,
	# so an army without Deepdelve's mines or Greenwood's archers can buy what it lacks).
	"fc_market": {"name": "The Market Road", "territory": "freecities", "type": "evac", "waves": 99, "level": 5, "gold": 340,
		"evac": {"routes": [[Vector2(110, 120), Vector2(110, 400), Vector2(110, 600), Vector2(220, 650), Vector2(320, 740)],
				[Vector2(320, 120), Vector2(320, 400), Vector2(320, 556), Vector2(382, 590), Vector2(384, 650), Vector2(330, 702), Vector2(320, 740)],
				[Vector2(530, 120), Vector2(530, 400), Vector2(530, 600), Vector2(420, 650), Vector2(320, 740)]],
			"groups": 9, "size": 4, "every": 11.0, "first": 3.0, "hp": 40, "speed": 27.0, "need": 26},
		"pace": {"auto": "forced", "deploy": 22},
		"count": [8, 3], "mood": "normal", "map": "city_market",
		"pool": {1: ["goblin", "wolf", "wolf"], 2: ["orc", "skeleton_archer"], 3: ["bat"], 4: ["wolf", "orc"]},
		"squads": {3: ["Hunting Pack"], 6: ["Hunting Pack"]},
		"contract": {"name": "Merchants' Purse", "from": "The Merchants' Guild", "bond": 100, "pay": 45, "terms": "none_lost",
			"desc": "Pays for every wave in which none of the townsfolk is caught."},
		"mercs": {"name": "Sellswords", "cost": 200, "max": 2,
			"squad": [{"kind": "swordsman", "tiers": [1, 1, 0, 0]}, {"kind": "archer", "tiers": [1, 0, 0, 0]}]},
		"notes": {1: "The townsfolk are coming down the three streets. Get at least 26 out. The Guild offers a contract, and sellswords are for hire.",
			3: "Bats! The Alchemist's flasks and the Bard's notes reach them."},
		"allies": [{"kind": "alchemist", "at": Vector2(250, 600)}, {"kind": "bard", "at": Vector2(390, 600)}],
		"lend": ["bard", "alchemist"], "reward": "freecities", "track": {},
		"intro": "fc_market_intro", "outro": "fc_market_outro"},
	"fc_council": {"name": "The Council's Price", "territory": "freecities", "type": "protect", "waves": 99, "level": 4, "gold": 600,
		"objectives": [{"id": "exchange", "kind": "exchange", "name": "The Exchange", "at": Vector2(320, 486), "hp": 1800, "charge": 160}],
		"pace": {"auto": "forced", "deploy": 25, "window": 24},
		"count": [6, 2], "mood": "normal", "map": "city_exchange",
		"pool": {1: ["goblin", "orc"], 2: ["wolf"], 3: ["sapper"], 4: ["skeleton_archer"], 6: ["orc"]},
		"extra": {5: ["warlord", "orc"], 6: ["shadowstalker", "shadowstalker"], 7: ["troll", "skeleton_archer"]},
		"contract": {"name": "Council Bond", "from": "The Council of the Free Cities", "bond": 150, "pay": 60, "terms": "objective", "obj": "exchange",
			"desc": "Pays for every wave in which the Exchange takes no damage at all."},
		"mercs": {"name": "Sellswords", "cost": 220, "max": 2,
			"squad": [{"kind": "swordsman", "tiers": [2, 1, 0, 0]}, {"kind": "archer", "tiers": [1, 1, 0, 0]}]},
		"notes": {1: "Keep the Exchange standing until the Council has voted (the bar over it). While an enemy is at its doors, the vote stops.",
			3: "Sappers! Keep them off the Exchange.", 5: "The Warlord! He hits like a Troll and drives the rest on.",
			6: "Shadowstalkers, slipping through the crowds for your support troops! Keep a fighter close to them."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "fc_council_intro", "outro": "fc_council_outro"},
	"fc_carnival": {"name": "Carnival Night", "territory": "freecities", "type": "capture", "waves": 99, "level": 6, "gold": 460,
		"capture": {"at": Vector2(320, 420), "radius": 88.0, "name": "the carnival plaza", "time": 20.0, "hold": 70.0, "limit": 220.0},
		"night": {"lanterns": [Vector2(320, 330), Vector2(230, 420), Vector2(410, 420), Vector2(320, 510), Vector2(160, 400), Vector2(480, 400),
				Vector2(320, 200), Vector2(140, 660), Vector2(500, 660)], "light": 110.0},
		"pace": {"auto": "forced", "deploy": 18},
		"count": [7, 2], "mood": "hard", "map": "city_carnival", "bonus_points": {"bard": 1, "alchemist": 1},
		"pool": {1: ["goblin", "wolf"], 2: ["orc", "skeleton_archer"], 3: ["bat", "wolf", "drummer"], 5: ["troll", "warmage"]},
		"squads": {4: ["Hunting Pack"], 6: ["Piercing Volley"]},
		"mercs": {"name": "Sellswords", "cost": 200, "max": 1,
			"squad": [{"kind": "swordsman", "tiers": [1, 1, 0, 0]}, {"kind": "swordsman", "tiers": [1, 1, 0, 0]}]},
		"notes": {1: "Take the carnival plaza and hold it. Away from the lanterns it's dark: red eyes and the chevrons up top show where they're coming."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "fc_carnival_intro", "outro": "fc_carnival_outro"},
	# --- The Arcane Spires: the Mage Conclave (Phase 5, F1) ----------------------------------
	# The conduits (conduits.gd): a Mage on the conduit of its own art fights far harder.
	# The first battle lends the Conclave's Mages (and lets them be hired) before the Line
	# has any of its own.
	"sp_circle": {"name": "The Broken Circle", "territory": "spires", "type": "capture", "waves": 99, "level": 7, "gold": 520,
		"capture": {"at": Vector2(320, 440), "radius": 88.0, "name": "the Circle", "time": 22.0, "hold": 90.0, "limit": 240.0},
		"pace": {"auto": "forced", "deploy": 22},
		"count": [8, 2], "mood": "normal", "map": "spires_circle",
		"pool": {1: ["goblin", "orc"], 2: ["wolf", "skeleton_archer"], 3: ["slime"], 4: ["warmage"], 5: ["troll"]},
		"extra": {3: ["orc"], 4: ["wyvern"], 5: ["wyvern", "slime"]},
		"squads": {6: ["Grave Procession"]},
		"notes": {1: "Take the Circle and hold it. Post a Mage on the sigil of its own art (the colour of the path it's furthest along) and it fights far harder, even when it steps off to fight. One Mage to a sigil: its upgrade cards show what it draws.",
			3: "Slimes! Magic hurts them as normal.", 4: "A Wyvern! Mages and arrows reach it."},
		"allies": [{"kind": "mage", "at": Vector2(524, 522), "tiers": [0, 0, 0, 2]}, {"kind": "mage", "at": Vector2(484, 224), "tiers": [0, 2, 0, 0]}],
		"lend": ["mage"], "reward": "spires", "track": {"magi_stood": "mage"},
		"intro": "sp_circle_intro", "outro": "sp_circle_outro"},
	"sp_relight": {"name": "Relight the Spires", "territory": "spires", "type": "positions", "waves": 9, "level": 5, "gold": 560,
		"objectives": [{"id": "west", "kind": "spire", "name": "West Spire", "at": Vector2(92, 400), "hp": 1300},
			{"id": "high", "kind": "spire", "name": "High Spire", "at": Vector2(368, 240), "hp": 1300},
			{"id": "east", "kind": "spire", "name": "East Spire", "at": Vector2(548, 400), "hp": 1300}],
		"can_lose": 1,
		"count": [6, 2], "mood": "normal", "map": "spires_relight",
		"pool": {1: ["goblin", "orc", "skeleton_archer"], 2: ["wolf"], 3: ["slime"], 5: ["troll", "warmage"], 6: ["sapper"]},
		"squads": {7: ["Grave Procession"]},
		"extra": {4: ["wyvern"], 6: ["troll", "orc", "wyvern"], 7: ["runestone_golem"], 8: ["warlord", "slime"], 9: ["forsaken_magister", "troll", "orc", "skeleton_archer"]}, "thin": {9: 0.5},
		"notes": {1: "Keep the spires standing while the rite relights them: lose two and the beacon stays dark. A sigil stands by each.",
			6: "Sappers! Keep them off the spires.", 7: "A Runestone Golem: your Mages' spells slide off it. Blades and blasts!", 8: "A Warlord leads them in!",
			9: "The Forsaken Magister, a mage of the Conclave gone over! Fire, lightning, then the beam: after three it's drained. Strike then."},
		"allies": [{"kind": "mage", "at": Vector2(334, 308), "tiers": [2, 0, 0, 0]}],
		"lend": [], "reward": "", "track": {},
		"intro": "sp_relight_intro", "outro": "sp_relight_outro"},
	"sp_archive": {"name": "The Lost Archive", "territory": "spires", "type": "protect", "waves": 99, "level": 4, "gold": 600,
		"objectives": [{"id": "archive", "kind": "spire", "name": "The Archive", "at": Vector2(320, 456), "hp": 1900, "charge": 100}],
		"pace": {"auto": "forced", "deploy": 24, "window": 24},
		"count": [5, 2], "mood": "normal", "map": "spires_archive", "bonus_points": {"mage": 1},
		"pool": {1: ["goblin", "skeleton_archer"], 2: ["orc", "wolf"], 3: ["slime"], 4: ["warmage"], 6: ["troll"]},
		"extra": {3: ["sapper"], 4: ["wyvern"], 5: ["sapper", "orc"], 7: ["warlord", "troll", "wyvern"]},
		"squads": {6: ["Grave Procession"]},
		"notes": {1: "Keep the Archive standing while the mages open its wards (the bar over it). While an enemy is at it, the reading stops."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "sp_archive_intro", "outro": "sp_archive_outro"},
	# --- Dawnspire: the Liberation (Phase 5) ---------------------------------------------------
	# One long operation. Outside the walls (this stage): the ram up through three fields,
	# each ending at a different gate (rules_assault.gd); a checkpoint at each field after
	# the first. Enemies grow stronger slowly over its many waves ("level_step"). Every
	# people that has joined sends help.
	"ds_assault": {"name": "The Liberation of Dawnspire", "territory": "dawnspire", "type": "assault", "waves": 99, "level": 8,
		"level_step": 0.4, "gold": 650,
		"assault": {"ram": {"name": "Battering ram", "speed": 12.0, "hp": 1500, "patch": 0.3, "power": 20.0},
			"zones": [
				{"map": "ds_approach", "name": "The Approach",
					"note": "Get the ram to the Outer Gate. Take the archer towers on the way, and the supplies.",
					"gate": {"name": "The Outer Gate", "style": "timber", "hp": 1500, "at": Vector2(320, 150)},
					"towers": [Vector2(186, 214), Vector2(454, 214)],
					"caches": [{"at": Vector2(128, 300), "gold": 80}, {"at": Vector2(590, 520), "gold": 60}],
					"garrison": [["orc", Vector2(210, 250)], ["orc", Vector2(430, 250)], ["drummer", Vector2(320, 270)]]},
				{"map": "ds_bailey", "name": "The Outer Bailey",
					"note": "A portcullis: the ram can't break iron. Take the winch house to raise it, and free the prisoners in the pen.",
					"gate": {"name": "The Portcullis", "style": "portcullis", "at": Vector2(320, 150)},
					"winch": {"at": Vector2(118, 236), "time": 16.0},
					"towers": [Vector2(470, 214)],
					"prisons": [{"at": Vector2(500, 330), "townsfolk": 5, "soldiers": [{"kind": "swordsman", "path": 0, "tier": 3},
						{"kind": "swordsman", "path": 1, "tier": 2}, {"kind": "archer", "path": 0, "tier": 3}]}],
					"caches": [{"at": Vector2(60, 600), "gold": 80}, {"at": Vector2(600, 560), "gold": 60}],
					"garrison": [["ogre", Vector2(140, 300)], ["boltflinger", Vector2(90, 200)], ["orc", Vector2(470, 280)], ["troll", Vector2(540, 250)]],
					"volleys": {"first": 55.0, "every": [65.0, 85.0], "kinds": ["arrows"]}},
				{"map": "ds_dawngate", "name": "The Dawn Gate",
					"note": "The Dawn Gate! Batter it down. The walls will rain arrows and fire: watch for the rings, and get clear.",
					"gate": {"name": "The Dawn Gate", "style": "dawn", "hp": 2200, "at": Vector2(320, 150)},
					"towers": [Vector2(170, 214), Vector2(470, 214)],
					"prisons": [{"at": Vector2(100, 440), "townsfolk": 4, "soldiers": [{"kind": "healer", "path": 0, "tier": 3},
						{"kind": "martial", "path": 1, "tier": 2}]}],
					"caches": [{"at": Vector2(560, 420), "gold": 100}],
					"garrison": [["warlord", Vector2(320, 250)], ["shieldbearer", Vector2(250, 260)], ["orc", Vector2(390, 260)],
						["warmage", Vector2(200, 230)], ["skeleton_archer", Vector2(440, 230)]],
					"volleys": {"first": 35.0, "every": [45.0, 60.0], "kinds": ["arrows", "fire"]}}],
			# Inside the citadel (F3, rules_castle.gd): four halls on the main way, a side
			# room off each (two of cells, the stores, the treasury).
			# All nine beacons lit: he's seen them, and made ready ("prepared" here and in the
			# rooms' "prepared_garrison"): a tower more in each field, sally parties twice as
			# often, his King's Guard in the last halls. Beaten in his throne room, he draws on
			# the corrupted beacon instead of falling: the army escapes the castle, and meets
			# him on the open field (rules_finale.gd, "finale").
			"prepared": {"towers": [[Vector2(510, 300)], [Vector2(200, 300)], [Vector2(100, 330)]], "sally_every": 2,
				"garrison": [[["orc", Vector2(320, 230)], ["skeleton_archer", Vector2(120, 260)]], [["troll", Vector2(320, 230)]],
					[["warlord", Vector2(180, 260), "guard"], ["skeleton_archer", Vector2(460, 240)]]]},
			"castle": {"reserve": 500, "standard": 900, "level_bonus": 1, "rooms": [
				{"id": "gatehall", "map": "dsc_gatehall", "name": "The Gatehouse Hall", "waves": 3,
					"note": "Inside! Plant the standard and hold it. Their archers can't shoot through the walls, and neither can yours.",
					"garrison": [["orc", Vector2(200, 250)], ["orc", Vector2(440, 250)], ["skeleton_archer", Vector2(120, 230)],
						["skeleton_archer", Vector2(520, 230)], ["troll", Vector2(320, 200)], ["orc", Vector2(320, 120)],
						["skeleton_archer", Vector2(320, 260)], ["wolf", Vector2(240, 160)], ["wolf", Vector2(400, 160)]],
					"doors": {"n": "banners", "e": "cells"}},
				{"id": "cells", "map": "dsc_cells", "name": "The Guardroom Cells", "waves": 0,
					"note": "The guardroom's cells, and their Warden: he has the keys. Bring him down, then hold troops round a cell to open it.",
					"garrison": [["troll", Vector2(320, 380), "warden"], ["orc", Vector2(200, 330)], ["orc", Vector2(440, 330)], ["orc", Vector2(320, 460)],
						["skeleton_archer", Vector2(240, 620)], ["skeleton_archer", Vector2(400, 620)], ["wolf", Vector2(520, 420)], ["troll", Vector2(120, 330)]],
					"pens": [{"at": Vector2(130, 205), "townsfolk": 3, "soldiers": [{"kind": "swordsman", "path": 0, "tier": 3}]},
						{"at": Vector2(320, 205), "townsfolk": 2, "soldiers": [{"kind": "archer", "path": 1, "tier": 2}]},
						{"at": Vector2(510, 205), "townsfolk": 4, "soldiers": [{"kind": "healer", "path": 0, "tier": 2}]}],
					"doors": {"w": "gatehall"}},
				{"id": "banners", "map": "dsc_banners", "name": "The Hall of Banners", "waves": 3,
					"note": "The Hall of Banners. Out of the corridor and into the hall: mind the archers behind the pillars.",
					"garrison": [["skeleton_archer", Vector2(200, 300)], ["skeleton_archer", Vector2(440, 300)], ["orc", Vector2(240, 430)],
						["orc", Vector2(400, 430)], ["warlord", Vector2(320, 180)], ["slime", Vector2(120, 140)], ["troll", Vector2(320, 320)],
						["skeleton_archer", Vector2(110, 380)], ["skeleton_archer", Vector2(530, 380)], ["sapper", Vector2(470, 140)]],
					"doors": {"n": "chapel", "w": "stores"}},
				{"id": "stores", "map": "dsc_stores", "name": "The Quartermaster's Store", "waves": 0,
					"note": "The quartermaster's store, picked over by goblins. Whatever's left is yours.",
					"garrison": [["goblin", Vector2(160, 170)], ["goblin", Vector2(470, 170)], ["goblin", Vector2(320, 620)], ["orc", Vector2(300, 400)],
						["wolf", Vector2(170, 500)], ["wolf", Vector2(460, 500)], ["orc", Vector2(470, 620)], ["skeleton_archer", Vector2(165, 400)], ["troll", Vector2(320, 160)]],
					"caches": [{"at": Vector2(165, 280), "gold": 90}, {"at": Vector2(475, 280), "gold": 70}, {"at": Vector2(165, 630), "gold": 110}],
					"doors": {"e": "banners"}},
				{"id": "chapel", "map": "dsc_chapel", "name": "The Chapel of the Dawn", "waves": 3,
					"note": "The Line's chapel, defiled. The pews break up the floor: watch who's hiding between them.",
					"garrison": [["warlord", Vector2(320, 190)], ["skeleton_archer", Vector2(200, 170)], ["skeleton_archer", Vector2(440, 170)],
						["slime", Vector2(180, 360)], ["slime", Vector2(460, 360)], ["orc", Vector2(320, 300)], ["troll", Vector2(180, 500)],
						["troll", Vector2(460, 500)], ["skeleton_archer", Vector2(80, 300)], ["skeleton_archer", Vector2(560, 300)]],
					"doors": {"n": "gallery", "e": "dungeon"}},
				{"id": "dungeon", "map": "dsc_dungeon", "name": "The Deep Cells", "waves": 0,
					"note": "The deep cells, under the chapel. More of the Line's soldiers, and the Warden who keeps them.",
					"garrison": [["warlord", Vector2(420, 400), "warden"], ["troll", Vector2(240, 400)], ["orc", Vector2(180, 150)], ["orc", Vector2(460, 150)],
						["orc", Vector2(460, 650)], ["sapper", Vector2(520, 400)], ["skeleton_archer", Vector2(250, 650)], ["skeleton_archer", Vector2(400, 330)],
						["slime", Vector2(160, 650)]],
					"pens": [{"at": Vector2(110, 140), "townsfolk": 2, "soldiers": [{"kind": "martial", "path": 0, "tier": 3}]},
						{"at": Vector2(520, 140), "townsfolk": 3, "soldiers": [{"kind": "frost", "path": 1, "tier": 2}]},
						{"at": Vector2(520, 660), "townsfolk": 2, "soldiers": [{"kind": "swordsman", "path": 1, "tier": 3}, {"kind": "archer", "path": 0, "tier": 2}]}],
					"doors": {"w": "chapel"}},
				{"id": "gallery", "map": "dsc_gallery", "name": "The Long Gallery", "waves": 4,
					"note": "The Long Gallery, the last hall before the throne. They'll throw everything at you here.",
					"garrison": [["troll", Vector2(320, 200)], ["warlord", Vector2(320, 120)], ["skeleton_archer", Vector2(150, 320)],
						["skeleton_archer", Vector2(490, 320)], ["orc", Vector2(220, 440)], ["orc", Vector2(420, 440)], ["wyvern", Vector2(320, 260)],
						["troll", Vector2(200, 200)], ["troll", Vector2(440, 200)], ["slime", Vector2(320, 380)], ["skeleton_archer", Vector2(320, 300)]],
					"prepared_garrison": [["warlord", Vector2(200, 120), "guard"], ["warlord", Vector2(440, 120), "guard"]],
					"doors": {"n": "throne", "w": "treasury"}},
				{"id": "throne", "map": "dsc_throne", "name": "The Throne Room", "waves": 0,
					"boss": {"kind": "ogre_king", "at": Vector2(320, 150), "level": 12, "hp_mult": 0.55},
					"garrison": [["troll", Vector2(200, 260)], ["troll", Vector2(440, 260)], ["skeleton_archer", Vector2(100, 380)],
						["skeleton_archer", Vector2(540, 380)]],
					"prepared_garrison": [["warlord", Vector2(240, 200), "guard"], ["warlord", Vector2(400, 200), "guard"],
						["skeleton_archer", Vector2(100, 200)], ["skeleton_archer", Vector2(540, 200)]],
					"doors": {}},
				{"id": "treasury", "map": "dsc_treasury", "name": "The Treasury", "waves": 0,
					"note": "The Ogre King's plunder, under guard. Worth it, if you can take it.",
					"garrison": [["warlord", Vector2(300, 400)], ["troll", Vector2(240, 250)], ["troll", Vector2(240, 560)], ["skeleton_archer", Vector2(420, 400)],
						["orc", Vector2(500, 250)], ["orc", Vector2(500, 560)], ["skeleton_archer", Vector2(360, 160)]],
					"caches": [{"at": Vector2(85, 220), "gold": 150, "style": "chest"}, {"at": Vector2(85, 400), "gold": 200, "style": "chest"},
						{"at": Vector2(85, 590), "gold": 120, "style": "chest"}],
					"doors": {"e": "gallery"}}]}},
		"pace": {"auto": "forced", "deploy": 25},
		"count": [8, 1], "mood": "siege", "map": "ds_approach",
		"pool": {1: ["goblin", "orc", "skeleton_archer"], 2: ["wolf"], 5: ["orc"]},
		"extra": {3: ["troll"], 5: ["sapper"], 7: ["slime", "slime"], 9: ["troll", "sapper"], 11: ["slime", "troll"], 13: ["wyvern", "orc"],
			16: ["warlord", "troll"]},
		"help": {
			"spires": {"note": "one of Ysolde's mages", "allies": [{"kind": "mage", "at": Vector2(320, 640), "tiers": [2, 0, 0, 0]}]},
			"stonehollow": {"note": "60 gold for the siege works", "gold": 60},
			"greenwood": {"note": "a Woodland archer", "allies": [{"kind": "archer", "at": Vector2(200, 610)}]},
			"deepdelve": {"note": "100 gold", "gold": 100},
			"mercyvale": {"note": "fallen troops hold on longer", "down_time": 1.4},
			"frostmarch": {"note": "a Frost Witch", "allies": [{"kind": "frost", "at": Vector2(250, 600)}]},
			"monastery": {"note": "a Martial Artist", "allies": [{"kind": "martial", "at": Vector2(390, 600)}]},
			"freecities": {"note": "80 gold", "gold": 80}},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "ds_assault_intro", "outro": "ds_assault_outro"},
	"sable_crossing": {"name": "Sable Crossing", "territory": "sable", "type": "pass", "limit": 14, "waves": 7, "level": 6, "gold": 400,
		"count": [8, 3], "mood": "normal", "map": "sable_crossing",
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["wolf"], 3: ["skeleton_archer"], 4: ["sapper"], 5: ["troll"]},
		"extra": {3: ["orc", "orc"], 5: ["troll", "wolf", "wolf"], 7: ["ash_marshal", "troll", "orc", "orc", "skeleton_archer"]},
		"squads": {4: ["Breaching Party"], 6: ["Hunting Pack"]},
		"notes": {1: "Hold the crossing: no more than 14 may get past.", 4: "Sappers! They'll go for any wall at the bridges.", 7: "The Ash Marshal himself leads them in!"},
		"allies": [{"kind": "swordsman", "at": Vector2(150, 470)}, {"kind": "swordsman", "at": Vector2(480, 470)}],
		"help": {
			"greenwood": {"note": "two Woodland archers and Arrow Storm", "allies": [{"kind": "archer", "at": Vector2(200, 520)}, {"kind": "archer", "at": Vector2(440, 520)}], "free": ["arrows"]},
			"deepdelve": {"note": "150 gold, a Gold Mine and a cannon at the ford", "gold": 150, "allies": [{"kind": "mine", "at": Vector2(570, 660), "built": true},
				{"kind": "cannon", "at": Vector2(325, 540), "built": true}]},
			"mercyvale": {"note": "a Healer, and fallen troops hold on longer", "allies": [{"kind": "healer", "at": Vector2(325, 600)}], "down_time": 1.5},
			"stonehollow": {"note": "a barricade across the ford", "walls": [[Vector2(283, 440), Vector2(367, 440)]]}},
		"lend": [], "reward": "", "track": {},
		"intro": "sable_intro", "outro": "sable_outro"},
	# --- Phase 5's battle types in the campaign (spec section 19): one optional battle of each
	# kind, in the region it suits. Optional: training points on the first win, as ever.
	"sh_rings": {"name": "The Guild's Rings", "territory": "stonehollow", "type": "siege", "waves": 6, "level": 4, "gold": 420,
		"count": [6, 2], "mood": "normal", "map": "stonehollow_quarry", "bonus_points": {"swordsman": 1},
		"siege": {"layers": [
			{"name": "Quarry wall", "y": 330, "gates": [{"name": "West gate", "at": Vector2(200, 330), "hp": 600}, {"name": "East gate", "at": Vector2(440, 330), "hp": 600}]},
			{"name": "Guild wall", "y": 500, "gates": [{"name": "West guild gate", "at": Vector2(190, 500), "hp": 750}, {"name": "East guild gate", "at": Vector2(450, 500), "hp": 750}]}]},
		"pool": {1: ["goblin", "orc"], 2: ["wolf"], 3: ["sapper"], 4: ["orc", "skeleton_archer"]},
		"extra": {3: ["sapper", "sapper"], 5: ["troll", "orc"], 6: ["troll", "sapper", "orc", "orc"]},
		"notes": {1: "They're at the quarry wall's gates. If a ring falls, fall back behind the next [Y]; the keep must not fall.", 3: "Sappers for the gates!"},
		"allies": [{"kind": "swordsman", "at": Vector2(280, 560)}, {"kind": "swordsman", "at": Vector2(360, 560)}],
		"lend": [], "reward": "", "track": {},
		"intro": "sh_rings_intro", "outro": "sh_rings_outro"},
	"mv_relief": {"name": "The Relief of Thornby", "territory": "mercyvale", "type": "relief", "waves": 6, "level": 4, "gold": 420,
		"count": [6, 2], "mood": "normal", "map": "mercy_fields", "bonus_points": {"healer": 1},
		"relief": {"town": {"at": Vector2(320, 210), "hp": 1500, "name": "Thornby"}, "radius": 130.0,
			"defenders": [{"kind": "swordsman", "at": Vector2(270, 210)}, {"kind": "healer", "at": Vector2(370, 210)}, {"kind": "archer", "at": Vector2(320, 290)}],
			"besiegers": [["goblin", Vector2(230, 150)], ["orc", Vector2(410, 150)], ["goblin", Vector2(320, 120)]], "raid": 2, "gold": 140},
		"pool": {1: ["goblin", "orc"], 2: ["wolf"], 3: ["skeleton_archer"], 4: ["orc"]},
		"extra": {3: ["orc", "orc"], 5: ["troll"], 6: ["troll", "orc", "skeleton_archer"]},
		"notes": {1: "Thornby's shrine is under siege up the valley. Reach it with the besiegers beaten off to relieve it; then hold it together.",
			2: "Raiders on the road: some are coming for you."},
		"allies": [], "lend": [], "reward": "", "track": {},
		"intro": "mv_relief_intro", "outro": "mv_relief_outro"},
	"dd_last": {"name": "Last Light in the Deep", "territory": "deepdelve", "type": "laststand", "waves": 6, "level": 5, "gold": 200,
		"count": [6, 2], "mood": "normal", "map": "deepdelve_switchbacks", "bonus_points": {"cannon": 1},
		"laststand": {"gold": 0.5, "down_time": 1.6, "hire": [],
			"reinforce": {"every": 3, "troops": [["swordsman", 1], ["healer", 1]], "note": "Two more miners have fought their way up to the gate!"}},
		"pool": {1: ["goblin", "orc"], 2: ["wolf"], 3: ["sapper"], 4: ["troll"]},
		"extra": {3: ["orc", "orc"], 5: ["troll", "orc"], 6: ["troll", "sapper", "orc"]},
		"notes": {1: "The road's cut: no one else is coming to hire. Save everyone you can and hold the gate.", 4: "Trolls up the switchbacks!"},
		"allies": [{"kind": "swordsman", "at": Vector2(260, 600), "tiers": [1, 1, 0, 0]}, {"kind": "swordsman", "at": Vector2(360, 580), "tiers": [1, 1, 0, 0]},
			{"kind": "pikeman", "at": Vector2(430, 560)}, {"kind": "archer", "at": Vector2(260, 640), "tiers": [1, 0, 0, 0]},
			{"kind": "archer", "at": Vector2(380, 640), "tiers": [1, 0, 0, 0]}, {"kind": "healer", "at": Vector2(320, 670), "tiers": [1, 1, 0, 0]},
			{"kind": "cannon", "at": Vector2(320, 620)}],
		"lend": [], "reward": "", "track": {},
		"intro": "dd_last_intro", "outro": "dd_last_outro"},
	"fm_thaw": {"name": "The Thaw Offensive", "territory": "frostmarch", "type": "counter", "limit": 14, "waves": 9, "level": 5, "gold": 460,
		"count": [6, 2], "mood": "normal", "map": "frostmarch_pass", "bonus_points": {"frost": 1},
		"counter": {"positions": [
			{"name": "the cairn", "at": Vector2(320, 560), "radius": 70.0, "garrison": ["goblin", "goblin", "orc"]},
			{"name": "the ice bridge", "at": Vector2(320, 400), "radius": 70.0, "garrison": ["orc", "orc", "skeleton_archer"]},
			{"name": "the high camp", "at": Vector2(320, 310), "radius": 75.0, "garrison": ["orc", "troll", "skeleton_archer"]}],
			"opening": 40.0, "take": 10.0},
		"pace": {"auto": "forced", "deploy": 20},
		"pool": {1: ["goblin", "wolf"], 2: ["orc", "skeleton_archer"], 4: ["troll"], 5: ["orc"]},
		"extra": {3: ["orc", "orc"], 6: ["troll", "orc"], 8: ["troll", "orc", "skeleton_archer"]},
		"notes": {1: "Hold, then strike in each opening: the cairn, the ice bridge, the high camp. No more than 14 may get past you."},
		"allies": [{"kind": "frost", "at": Vector2(300, 660)}, {"kind": "frost", "at": Vector2(340, 660)}],
		"lend": [], "reward": "", "track": {},
		"intro": "fm_thaw_intro", "outro": "fm_thaw_outro"},
	"mo_ringed": {"name": "The Ringed Monastery", "territory": "monastery", "type": "encircle", "waves": 7, "level": 5, "gold": 480,
		"count": [6, 2], "mood": "normal", "map": "monastery_gate", "bonus_points": {"martial": 1},
		"encircle": {"at": Vector2(320, 430), "hp": 1600, "name": "The bell house", "heavy": 0.55,
			"reserve": {"every": 3, "troops": [["martial", 2], ["archer", 1]]}},
		"pace": {"auto": "forced", "deploy": 22},
		"pool": {1: ["goblin", "orc"], 2: ["wolf"], 3: ["skeleton_archer"], 5: ["troll"]},
		"extra": {3: ["wolf", "wolf"], 5: ["troll", "orc"], 7: ["troll", "orc", "orc", "skeleton_archer"]},
		"notes": {1: "They've ringed the monastery. They'll come from every side, heaviest from one each time; the Order holds a reserve at the bell house."},
		"allies": [{"kind": "martial", "at": Vector2(290, 500)}, {"kind": "martial", "at": Vector2(350, 500)}],
		"lend": [], "reward": "", "track": {},
		"intro": "mo_ringed_intro", "outro": "mo_ringed_outro"},
	# --- Operations before Sable Crossing (alliance_data.gd OPERATIONS: what each one won
	# changes there). Optional: Sable Crossing plays as it always did without them.
	"op_siege_camp": {"name": "Burn the Siege Camp", "territory": "sable", "operation": true, "waves": 4, "level": 5, "gold": 320,
		"count": [7, 2], "mood": "normal", "map": "ashwatch_ridge",
		"pool": {1: ["goblin", "orc"], 2: ["sapper"], 3: ["wolf"]},
		"extra": {3: ["sapper", "sapper"], 4: ["troll", "sapper", "orc"]},
		"squads": {4: ["Breaching Party"]},
		"notes": {1: "Their siege camp's guards are coming out. Break them, and the camp burns.", 2: "Sappers from the camp! Keep them off your walls.",
			4: "The last of the camp's guard, and its powder!"},
		"allies": [{"kind": "swordsman", "at": Vector2(250, 480)}, {"kind": "swordsman", "at": Vector2(390, 480)}],
		"lend": [], "reward": "", "track": {},
		"intro": "op_siege_camp_intro", "outro": "op_siege_camp_outro"},
	"op_depot": {"name": "Take the Supply Depot", "territory": "sable", "operation": true, "waves": 4, "level": 5, "gold": 300,
		"count": [8, 2], "mood": "normal", "map": "mercy_fields",
		"pool": {1: ["goblin", "goblin", "orc"], 2: ["skeleton_archer"], 3: ["wolf", "orc"]},
		"extra": {2: ["orc"], 4: ["troll", "orc", "orc"]},
		"notes": {1: "The Marshal's depot, and its quartermasters won't give it up. Hold them off while the wagons are taken.",
			4: "They want their stores back!"},
		"allies": [{"kind": "swordsman", "at": Vector2(320, 600)}],
		"lend": [], "reward": "", "track": {},
		"intro": "op_depot_intro", "outro": "op_depot_outro"},
	"op_scouts": {"name": "Rescue the Scouts", "territory": "sable", "operation": true, "waves": 4, "level": 5, "gold": 300,
		"count": [6, 2], "mood": "normal", "map": "greenwood_roads",
		"pool": {1: ["wolf", "goblin"], 2: ["orc"], 3: ["skeleton_archer"]},
		"extra": {3: ["wolf", "wolf"], 4: ["orc", "orc", "wolf", "wolf"]},
		"squads": {4: ["Hunting Pack"]},
		"notes": {1: "The scouts are running for your lines with the hounds behind them. Hold until they're through.",
			4: "The whole pack, and its drummer!"},
		"allies": [{"kind": "swordsman", "at": Vector2(240, 560)}, {"kind": "swordsman", "at": Vector2(400, 560)}],
		"lend": [], "reward": "", "track": {},
		"intro": "op_scouts_intro", "outro": "op_scouts_outro"},
}

# Named characters. "look" draws their portrait (portraits.gd): each wears the dress of
# their homeland, in its colours, against its sky.
const SPEAKERS := {
	"hale": {"name": "Captain Maren Hale", "role": "Ashwatch Keep", "color": Color(0.95, 0.85, 0.45),
		"look": {"skin": Color(0.96, 0.78, 0.62), "hair": "braid", "hair_color": Color(0.62, 0.26, 0.12),
			"outfit": "tabard", "colors": [Color(0.24, 0.36, 0.72), Color(0.72, 0.74, 0.8), Color(0.95, 0.8, 0.3)],
			"extras": ["scar", "rivets", "lashes", "cloak"], "scene": "keep", "bg": [Color(0.45, 0.55, 0.75), Color(0.2, 0.24, 0.36)]}},
	"tamsin": {"name": "Old Tamsin", "role": "Beacon-keeper, Ashwatch Keep", "color": Color(1.0, 0.62, 0.3),
		"look": {"skin": Color(0.88, 0.7, 0.58), "hair": "bun", "hair_color": Color(0.82, 0.8, 0.78), "eyes": Color(0.35, 0.25, 0.18),
			"outfit": "robe", "colors": [Color(0.48, 0.36, 0.26), Color(0.62, 0.24, 0.16), Color(1.0, 0.62, 0.3)],
			"extras": ["wrinkles", "soot", "pendant"], "scene": "keep", "bg": [Color(0.95, 0.55, 0.3), Color(0.3, 0.16, 0.2)]}},
	"vell": {"name": "Guildmaster Brannoc Vell", "role": "The Engineers' Guild, Stonehollow", "color": Color(0.85, 0.62, 0.32),
		"look": {"skin": Color(0.86, 0.62, 0.45), "hair": "bald", "hair_color": Color(0.62, 0.6, 0.6), "beard": "full", "beard_color": Color(0.72, 0.72, 0.74),
			"head": "goggles", "outfit": "apron", "colors": [Color(0.52, 0.34, 0.2), Color(0.7, 0.47, 0.26), Color(0.88, 0.68, 0.28)],
			"extras": ["pencil", "tools"], "scene": "forge", "bg": [Color(0.6, 0.56, 0.52), Color(0.3, 0.27, 0.25)]}},
	"thorne": {"name": "Warden Sylla Thorne", "role": "The Woodland Watch, Greenwood", "color": Color(0.45, 0.85, 0.4),
		"look": {"skin": Color(0.92, 0.76, 0.6), "hair": "braid", "hair_color": Color(0.35, 0.65, 0.3), "eyes": Color(0.2, 0.42, 0.18),
			"head": "circlet", "outfit": "leaf_cloak", "colors": [Color(0.5, 0.36, 0.2), Color(0.38, 0.26, 0.14), Color(0.85, 0.2, 0.2)],
			"extras": ["elf", "quiver", "lashes", "leaves"], "scene": "forest", "bg": [Color(0.4, 0.62, 0.36), Color(0.12, 0.25, 0.14)]}},
	"dagna": {"name": "Forewoman Dagna Coalbright", "role": "The Mining Guild, Deepdelve", "color": Color(1.0, 0.8, 0.3),
		"look": {"skin": Color(0.95, 0.74, 0.58), "hair": "long", "hair_color": Color(0.8, 0.32, 0.12),
			"head": "miner", "outfit": "overalls", "colors": [Color(0.42, 0.46, 0.55), Color(0.42, 0.28, 0.16), Color(0.95, 0.72, 0.2)],
			"extras": ["soot", "pick", "lashes"], "scene": "mine", "bg": [Color(0.45, 0.33, 0.25), Color(0.14, 0.1, 0.08)]}},
	"ilse": {"name": "Mother Ilse Varrow", "role": "The Sanctuary, Mercy Vale", "color": Color(0.95, 0.95, 0.7),
		"look": {"skin": Color(0.9, 0.72, 0.6), "hair": "short", "hair_color": Color(0.7, 0.68, 0.66),
			"head": "veil", "outfit": "robe", "colors": [Color(0.94, 0.93, 0.88), Color(0.85, 0.83, 0.78), Color(0.92, 0.75, 0.3)],
			"extras": ["wrinkles", "pendant", "veil_trim"], "scene": "shrine", "bg": [Color(0.98, 0.9, 0.7), Color(0.62, 0.55, 0.42)]}},
	"ysra": {"name": "Matriarch Ysra Frostvein", "role": "The Northern Covenant, Frostmarch", "color": Color(0.6, 0.88, 1.0),
		"look": {"skin": Color(0.94, 0.88, 0.88), "hair": "long", "hair_color": Color(0.88, 0.92, 0.98), "eyes": Color(0.3, 0.7, 1.0),
			"head": "ice_crown", "outfit": "frost_mantle", "colors": [Color(0.2, 0.32, 0.62), Color(0.96, 0.97, 0.99), Color(0.6, 0.88, 1.0)],
			"extras": ["frost_marks", "frost_lips", "brooch", "lashes"], "scene": "north", "bg": [Color(0.16, 0.26, 0.48), Color(0.05, 0.08, 0.18)]}},
	"coralie": {"name": "Magistra Coralie Fenn", "role": "The Free Cities", "color": Color(1.0, 0.6, 0.85),
		"look": {"skin": Color(0.72, 0.48, 0.34), "hair": "bun", "hair_color": Color(0.14, 0.1, 0.12),
			"head": "comb", "outfit": "magistrate", "colors": [Color(0.42, 0.16, 0.38), Color(0.62, 0.26, 0.52), Color(0.98, 0.8, 0.32)],
			"extras": ["monocle", "hoops", "ruff", "chain", "lashes"], "scene": "city", "bg": [Color(0.98, 0.62, 0.42), Color(0.42, 0.18, 0.35)]}},
	"pell": {"name": "Master Orsino Pell", "role": "Alchemist, the Free Cities", "color": Color(0.55, 0.95, 0.6),
		"look": {"skin": Color(0.88, 0.7, 0.55), "hair": "short", "hair_color": Color(0.3, 0.2, 0.14), "beard": "mustache", "beard_color": Color(0.3, 0.2, 0.14),
			"head": "goggles", "outfit": "apron", "colors": [Color(0.24, 0.36, 0.3), Color(0.4, 0.3, 0.2), Color(0.55, 0.95, 0.6)],
			"extras": ["earring"], "scene": "city", "bg": [Color(0.98, 0.62, 0.42), Color(0.42, 0.18, 0.35)]}},
	"kaito": {"name": "Abbot Kaito Ren", "role": "The Martial Order, the High Monastery", "color": Color(1.0, 0.5, 0.35),
		"look": {"skin": Color(0.9, 0.7, 0.5), "hair": "bald", "hair_color": Color(0.2, 0.15, 0.12),
			"outfit": "monk", "colors": [Color(0.92, 0.5, 0.15), Color(0.7, 0.33, 0.1), Color(0.45, 0.28, 0.15)],
			"extras": ["beads", "calm", "mark"], "scene": "monastery", "bg": [Color(0.98, 0.78, 0.55), Color(0.5, 0.3, 0.3)]}},
	"ysolde": {"name": "Archmagus Ysolde Vane", "role": "The Mage Conclave, the Arcane Spires", "color": Color(0.75, 0.55, 1.0),
		"look": {"skin": Color(0.95, 0.82, 0.76), "hair": "long", "hair_color": Color(0.82, 0.78, 0.92), "eyes": Color(0.75, 0.5, 1.0),
			"head": "wizard", "outfit": "star_robe", "colors": [Color(0.4, 0.25, 0.65), Color(0.28, 0.16, 0.48), Color(1.0, 0.9, 0.4)],
			"extras": ["glow", "motes", "lashes", "hat_band"], "scene": "spires", "bg": [Color(0.35, 0.28, 0.6), Color(0.08, 0.06, 0.18)]}},
	"ogre": {"name": "The Ogre King", "role": "", "color": Color(1.0, 0.4, 0.3),
		"look": {"skin": Color(0.5, 0.62, 0.36), "hair": "bald", "hair_color": Color(0.22, 0.2, 0.12), "eyes": Color(1.0, 0.8, 0.2), "wide": true,
			"head": "crown", "outfit": "ogre", "colors": [Color(0.45, 0.3, 0.18), Color(0.35, 0.22, 0.12), Color(0.92, 0.75, 0.25)],
			"extras": ["tusks", "glow", "angry", "pelt", "teeth"], "scene": "ogre", "bg": [Color(0.7, 0.2, 0.12), Color(0.18, 0.05, 0.05)]}},
	"unbound": {"name": "The Ogre King", "role": "Unbound", "color": Color(1.0, 0.3, 0.2),
		"look": {"skin": Color(0.5, 0.62, 0.36), "hair": "bald", "hair_color": Color(0.22, 0.2, 0.12), "eyes": Color(1.0, 0.35, 0.15), "wide": true,
			"head": "crown", "outfit": "ogre", "colors": [Color(0.45, 0.3, 0.18), Color(0.35, 0.22, 0.12), Color(0.92, 0.75, 0.25)],
			"extras": ["tusks", "glow", "angry", "pelt", "teeth"], "scene": "ogre", "bg": [Color(0.95, 0.25, 0.08), Color(0.25, 0.03, 0.02)]}},
	"marshal": {"name": "The Ash Marshal", "role": "Herald of the Ogre King", "color": Color(1.0, 0.55, 0.3),
		"look": {"skin": Color(0.4, 0.34, 0.33), "hair": "bald", "hair_color": Color(0.1, 0.1, 0.1),
			"head": "horned", "outfit": "armor", "colors": [Color(0.24, 0.22, 0.24), Color(0.5, 0.18, 0.1), Color(1.0, 0.5, 0.15)],
			"extras": ["ember_slit", "helm_shine"], "scene": "embers", "bg": [Color(0.45, 0.3, 0.25), Color(0.1, 0.07, 0.07)]}},
}

# The prologue that opens a new campaign (cutscene.gd draws each scene). Nation scenes
# take their text and leader from FACTIONS ("people", "leader", "folk").
const PROLOGUE := [
	{"scene": "beacons", "text": "Long ago, the peoples of this land, humans and elves, dwarves and Marshborn, the Beastfolk of the plains and the clans of the wastes, warred over every mine, forest and road. At last they swore an oath: when one was threatened, all would come. Beacon towers carried the call from hill to hill. They called it the Line."},
	{"scene": "dark", "text": "But oaths grow old. In the Wars of the Fading Line, rivals quarrelled over mines and roads, kingdoms looked away while their neighbours burned, and one by one the beacons went dark."},
	{"scene": "nation", "faction": "stonehollow"},
	{"scene": "nation", "faction": "greenwood"},
	{"scene": "nation", "faction": "deepdelve"},
	{"scene": "nation", "faction": "mercyvale"},
	{"scene": "nation", "faction": "frostmarch"},
	{"scene": "nation", "faction": "freecities"},
	{"scene": "nation", "faction": "monastery"},
	{"scene": "nation", "faction": "spires"},
	{"scene": "horde", "who": "ogre", "text": "Now the Ogre King, who bound the warring clans of the wastes under one banner, marches on the land, and his herald, the Ash Marshal, burns the road ahead. He knows the old truth: alone, every people falls."},
	{"scene": "ashwatch", "who": "hale", "text": "On the southern frontier stands Ashwatch Keep. Its garrison is small, and its commander is you. Tonight, there are torches on the ridge."},
	{"scene": "title", "text": "No one holds the line alone."},
]

# Each line: {"who": SPEAKERS key, "text": ...}, optionally "if": a condition that must
# hold for the line to be shown: {"flag": name}, {"no_flag": name}, {"ally": faction},
# {"no_ally": faction} or {"difficulty": key}. The enemy's lines (the Ogre King's and the
# Marshal's) play as cutscenes of their own, unless "box": true puts one in the dialogue
# box like anyone else's (when he's there on that battlefield).
const STORY := {
	"ashwatch_intro": [
		{"who": "hale", "text": "Commander. Torches on the ridge: goblins, and a lot more behind them. I'd say we're outnumbered, but that's been true since breakfast."},
		{"who": "hale", "text": "Half the garrison rode south a week ago. What's left is you, me, two knights and old Tamsin, who keeps the beacon. I've told her to stay inside. She'll pretend she didn't hear."},
		{"who": "tamsin", "text": "I heard her. Fifty years I've kept that beacon, Commander, and never once seen it lit. If tonight's the night, I'm not watching from a cellar."},
		{"who": "hale", "text": "We can hire more swords with what's in the strongbox. Post them on the trail and keep everything out of the keep. That's the whole plan. It's a good plan."},
	],
	"ashwatch_outro": [
		{"who": "hale", "text": "They're pulling back. Keep your guard up all the same: those weren't raiders, Commander. That was a vanguard."},
		{"who": "hale", "text": "Found this in the cellar, behind the barrels I wanted Tamsin to hide behind: a map of beacons, from when the peoples of this land still answered each other."},
		{"who": "hale", "text": "They called it the Line. Every keep and every hold, of every people, sworn to come when a beacon was lit. Ours hasn't burned in two hundred years."},
		{"who": "tamsin", "text": "My grandmother sang about it. 'One fire calls the next, and none burns alone.' I thought it was a lullaby."},
		{"who": "ogre", "text": "One little fire on the frontier? Let it flicker. They will fall one by one, as they always have."},
		{"who": "hale", "text": "We can't stop an army alone, however stubborn we are. Stonehollow's guild built these beacons. If anyone remembers the oath, it's them."},
	],
	"ashwatch_road_intro": [
		{"who": "vell", "text": "Your order, Commander. Guild axes, mail shirts and a hundred new-forged swords, all on one wagon. I checked every rivet. Twice. Some of them three times."},
		{"who": "hale", "text": "Enough steel for every blade in Ashwatch, and the King's raiders know it's on the road: the pass, the lowlands and the climb to the keep. I'd rather they didn't have it."},
		{"who": "vell", "text": "There's no wall out there but the wagon's sides, and I didn't build those. Keep them off it, and have your troops walk with it [J]."},
	],
	"ashwatch_road_outro": [
		{"who": "hale", "text": "The wagon's in, every axe and every hauberk. And look up, Commander: Tamsin has lit the old beacon on the ridge. So much for staying inside."},
		{"who": "tamsin", "text": "Fifty years I swept that tower and oiled that bowl, and every captain asked me why. Well. Now they know."},
		{"who": "hale", "text": "Two hundred years dark, and Ashwatch burns again. The first light of the Line."},
		{"who": "vell", "text": "Guild steel and guild mail, not a scratch on it. Your knights can learn the old masters' arts now. Drill them hard. The steel deserves it."},
	],
	"stonehollow_workshops_intro": [
		{"who": "vell", "text": "They're back, and this time they want the workshops. Every beacon plan, every lens and every pulley in the south was made in there. By me, mostly."},
		{"who": "vell", "text": "The forge by the gate, and the two shops under the cliffs. Wall them in, post guards, whatever it takes. We can lose one. Not two."},
		{"who": "hale", "text": "Barricades round the workshops, swords in front of them, masons behind both. Sappers first, Commander: they'll go for the walls."},
	],
	"stonehollow_workshops_outro": [
		{"who": "vell", "text": "The workshops stand. Not a pulley out of true. And look there, on the cliff: the masons have lit Stonehollow's beacon."},
		{"who": "vell", "text": "Your walls held. I tapped one. Sound, which I didn't expect. Our engineers will teach your crews the guild's best work: the strongest walls there are."},
		{"who": "marshal", "text": "Two fires in the south now. The King will not like it. Burn the roads before a third is lit."},
	],
	"stonehollow_intro": [
		{"who": "vell", "text": "You're the ones from Ashwatch? Hm. Your gate's hung crooked, I'd wager. Never mind. Bad timing: they've come for the quarry road."},
		{"who": "vell", "text": "My crews will raise walls wherever you point and patch the gate between waves. Point somewhere sensible. And keep the brutes off my masons."},
		{"who": "vell", "text": "Mind the ones with the powder kegs. Sappers. They love a good wall almost as much as I do."},
	],
	"stonehollow_outro": [
		{"who": "vell", "text": "The guild has voted. Took four hours: they argued over the minutes. Stonehollow stands with the Line, the first to do it in two hundred years."},
		{"who": "vell", "text": "You'll have engineers wherever you fight: walls, repairs, a stronger keep. When the other peoples join, we'll build their towers too. Properly."},
		{"who": "marshal", "text": "Masons with ideas. The King wants the southern roads cut before they spread them."},
		{"who": "vell", "text": "Three roads run south from here, to Greenwood, Mercy Vale and Deepdelve. All three are burning. Choose where to go first."},
	],
	# --- The south -------------------------------------------------------------------------
	"gw_exodus_intro": [
		{"who": "thorne", "text": "You're the commander who woke the old beacons? I had you taller. Never mind: you came at a bad hour. The King's beasts are in the wood."},
		{"who": "thorne", "text": "My people are leaving the high camps, down all three roads at once. Keep the roads open until the last family is through. I'll count families; you count wolves."},
		{"who": "thorne", "text": "Two of our archers will stand with you, and one of our assassins. You won't see him. That's rather the point. And listen: bats nest in the old oaks. Only arrows reach them."},
	],
	"gw_exodus_outro": [
		{"who": "thorne", "text": "They're through, every family. I counted twice. You held three roads with what you had, and hardly looked nervous. The Watch has seen a promise kept."},
		{"who": "thorne", "text": "The Woodland Watch stands with the Line. Our archers will shoot from your walls, and our towers will rise where you need them. Try to keep up."},
		{"who": "marshal", "text": "Elves, now. Then the trees can burn with them.", "if": {"not_won": "sable_crossing"}},
		{"who": "ogre", "text": "Elves, now. I have felled older forests than theirs, and I did not need an axe.", "if": {"won": "sable_crossing"}},
	],
	"gw_watchfires_intro": [
		{"who": "thorne", "text": "Before the beacons, the Watch spoke with fire: three watchfires at the edge of the clearing, each answering the next. Prettier than your towers, honestly."},
		{"who": "thorne", "text": "The Fae kept these groves before the first elf walked under them, and the fires burn by their leave. No jokes tonight, Commander. They are watching."},
		{"who": "thorne", "text": "Keep them burning tonight, and Greenwood's beacon will be lit from their flame. Lose two and the forest goes dark."},
	],
	"gw_watchfires_outro": [
		{"who": "thorne", "text": "The watchfires held, and the beacon on the great oak burns. Greenwood answers the Line."},
		{"who": "thorne", "text": "Your archers have earned the Watch's oldest arts. Train them, and they'll shoot like the elders. Nearly as well as me, even. Nearly."},
	],
	"fm_pass_intro": [
		{"who": "ysra", "text": "So the south remembers the north. Late. Stand still, Commander, and listen. I will say this once."},
		{"who": "ysra", "text": "When the old wars came north, your kingdoms closed the passes behind them and left us to the winter. The Covenant remembers."},
		{"who": "ysra", "text": "The King's army is coming up the Frozen Pass. If it gets through, the Covenant's halls burn. Hold it, and we will talk."},
		{"who": "ysra", "text": "Two of my sisters will stand with you, and more will answer if you call. The ice at the lake's edges is thin. Do not stand on it."},
	],
	"fm_pass_outro": [
		{"who": "ysra", "text": "The pass held."},
		{"who": "ysra", "text": "Well placed, Commander."},
		{"who": "ysra", "text": "Two still stand who stood beside you. You covered them. I was watching. The Covenant will not forget it.", "if": {"flag": "witches_stood"}},
		{"who": "ysra", "text": "The Northern Covenant stands with the Line. Our witches will freeze your enemies, and our towers will hold your walls."},
		{"who": "ogre", "text": "Witches. The north froze my road once before. The thaw came, and so did I."},
	],
	"fm_vigil_intro": [
		{"who": "ysra", "text": "Frostmarch's beacon has never been lit by fire. It is lit by the rite of the stones: three, round the frozen lake."},
		{"who": "ysra", "text": "Keep them standing until the rite is done. Lose two and it fails. The stone on the lake is the hardest to hold. Watch it, not the others."},
	],
	"fm_vigil_outro": [
		{"who": "ysra", "text": "The rite is done. The beacon burns blue over the lake. Frostmarch answers the Line."},
		{"who": "ysra", "text": "Our oldest arts are yours now. Train your witches precisely, and winter itself will fight for you."},
	],
	"fm_whiteout_intro": [
		{"who": "ysra", "text": "The witches' hall on the far shore is down to its last lamps. A sled of oil crosses the lake tonight, in the whiteout."},
		{"who": "ysra", "text": "You will not see them until they are on you. Keep your troops close to the sled. Closer than that."},
	],
	"fm_whiteout_outro": [
		{"who": "ysra", "text": "The lamps are lit across the lake. Adequate. My sisters will teach your witches something for it."},
	],
	"mo_steps_intro": [
		{"who": "kaito", "text": "You climbed the Thousand Steps to ask us to fight? Not bad, Commander, I timed you! The King's army climbed after you. They're slower."},
		{"who": "kaito", "text": "The Order does not serve kings, his or yours. But we will not let the steps run with blood for nothing. And I've sparred with novices all month. I'm ready."},
		{"who": "kaito", "text": "Hold each terrace as long as you can, then come down when the bell sounds. Three of my masters will stand with you. Their ki reaches even the wyverns."},
	],
	"mo_steps_outro": [
		{"who": "kaito", "text": "You brought your people down the mountain and left none you didn't have to. That turn on the last terrace? Beautiful. Show me how you timed it."},
		{"who": "kaito", "text": "One of my masters is of the plains clans. Half her clan rides for the King, for land he promised them. The other half refused him, and lie on his road."},
		{"who": "kaito", "text": "My masters came back with you, all three. The novices will speak of it for years. So will I!", "if": {"flag": "masters_stood"}},
		{"who": "kaito", "text": "The Martial Order will walk with the Line. Not for your crown: for the ones on the steps."},
		{"who": "ogre", "text": "Monks. Bare hands against a king. Let them come down from their mountain."},
	],
	"mo_gate_intro": [
		{"who": "kaito", "text": "Our beacon is not lit with fire either: three bells, rung at dawn after a night's vigil. A long night. I'm terrible at vigils. Too much sitting."},
		{"who": "kaito", "text": "Keep the towers standing. A bell rung in anger stuns whatever stands round it, but only once before it must rest. Ring it at the right moment, not the first one."},
		{"who": "kaito", "text": "Three of my masters will keep the vigil with you. Their bolts reach the wyverns, and the slimes."},
	],
	"mo_gate_outro": [
		{"who": "kaito", "text": "The bells rang at dawn, and the beacon on the peak answered! The Monastery stands with the Line."},
		{"who": "kaito", "text": "Send your fighters to us. We'll drill them until they're sick of us, then once more. That's the one that counts."},
	],
	"mo_dawn_intro": [
		{"who": "kaito", "text": "The King's raiders have taken the bell court, and the dawn bells are silent for the first time in four hundred years. Not for long. Come on!"},
		{"who": "kaito", "text": "Take it back, and hold it until the sun is up. Stand by a tower and you can ring its bell."},
	],
	"mo_dawn_outro": [
		{"who": "kaito", "text": "The dawn bells ring again! My masters will share an old form with your fighters for that. I still get the third step wrong myself."},
	],
	"fc_market_intro": [
		{"who": "coralie", "text": "Commander! You'll forgive me if I don't curtsey: the King's raiders are in the market and my people are running. Out of step, mostly."},
		{"who": "coralie", "text": "Get them down the Market Road to the gate, and the Council will hear you out. Master Pell and a bard will help, for nothing. This once."},
		{"who": "pell", "text": "Pell. Put me behind your front rank, the bard three paces behind me, and nobody downwind of either of us."},
		{"who": "pell", "text": "What's in the flasks? Something useful. Now, three paces. I counted."},
		{"who": "coralie", "text": "The Merchants' Guild will pay for every wave nobody's caught, if you post their bond. And there are always sellswords. Everything here has a price."},
	],
	"fc_market_outro": [
		{"who": "coralie", "text": "You got them out. The Guild counted, of course. Then it voted, rather quickly for once. I hummed something cheerful. I like to think it helped."},
		{"who": "coralie", "text": "Dwarves, elves, Marshborn, plains clans: the Free Cities trade with every people. It seems we are learning to stand with them as well."},
		{"who": "coralie", "text": "The Free Cities will stand with the Line. Our bards, our alchemists and our statues are yours. Do try to return the statues."},
		{"who": "pell", "text": "Your troops stood exactly where I put them. Rare. Your alchemists may learn the rest from me. Not the recipes."},
		{"who": "ogre", "text": "Merchants. They will sell you to me the moment the price is right."},
	],
	"fc_council_intro": [
		{"who": "coralie", "text": "The Council must vote to light the beacon, and it votes in the Exchange. The King knows it, and he's sent the Warlord. Don't worry: I've heard the Council argue."},
		{"who": "coralie", "text": "Keep the Exchange standing until the vote is done. While they're at its doors, nobody inside will say a word."},
	],
	"fc_council_outro": [
		{"who": "coralie", "text": "Unanimous! I'll have to put it in a song, if anyone will believe the ending. The beacon's lit over the harbour, and the Free Cities answer the Line."},
		{"who": "coralie", "text": "Our oldest guild secrets are yours to learn now. Send your people to us: the training is free. Almost."},
	],
	"fc_carnival_intro": [
		{"who": "coralie", "text": "Carnival Night, and the King's goblins have crept into the plaza under the lanterns. Nobody cancels Carnival. Least of all goblins."},
		{"who": "pell", "text": "Take the plaza back and hold it till the fireworks. Stay by the lanterns. Away from them, watch for eyes in the dark."},
	],
	"fc_carnival_outro": [
		{"who": "coralie", "text": "Fireworks, and not a stall burned. You even kept time with the drums, Commander. Our bards and alchemists will show yours a trick or two for that."},
		{"who": "pell", "text": "And yes, those crates were the fireworks. You stood on them all night. You're welcome."},
	],
	"gw_trail_intro": [
		{"who": "thorne", "text": "A wolf pack has been running our hunting trails, and the King's goblins follow it like crows. First to the pack leader wins. I'm counting."},
		{"who": "thorne", "text": "Run it down and the trails are ours again. The Watch's hunters will teach your archers what they know."},
	],
	"gw_trail_outro": [
		{"who": "thorne", "text": "The trails are quiet, and I got the pack leader. Don't argue. The hunters kept their word: your archers learned a trick or two, and only fumbled one."},
	],
	"mv_wounded_intro": [
		{"who": "ilse", "text": "Commander. Every road into the vale is full of the wounded, theirs and ours alike, and the King's raiders are hunting them."},
		{"who": "ilse", "text": "Elves, Marshborn, plains clans, even goblins who would not march for him. The Sanctuary turns no one away."},
		{"who": "ilse", "text": "Bring them to the hospice, down both flanks, through the gaps in the hedges. Sister Anwen will go with you. She can mend anyone you keep alive long enough."},
		{"who": "ilse", "text": "And Commander: you've favoured your left side since you came in. When this is done, I'll look at it."},
	],
	"mv_wounded_outro": [
		{"who": "ilse", "text": "You brought them home. The Sanctuary has sworn to turn no one away, and now it will not turn you away either."},
		{"who": "ilse", "text": "Our Marshborn herbalists lost their rivers to his army. They will walk with your troops too, and their fever-root with them."},
		{"who": "ilse", "text": "Our healers will walk with your troops. Keep them alive, and they will keep your line alive."},
		{"who": "ilse", "text": "Now, your captain. She says she's fine, and she's been hiding that limp since the gate. I'll see to her next."},
		{"who": "marshal", "text": "Healers. The King's army does not need patching. Neither will theirs, when I am done.", "if": {"not_won": "sable_crossing"}},
		{"who": "ogre", "text": "Healers. Mend them as fast as you like. I break things faster.", "if": {"won": "sable_crossing"}},
	],
	"mv_sanctuary_intro": [
		{"who": "ilse", "text": "They are coming for the hospice itself. Long waves, Commander, and archers among them to wear us down."},
		{"who": "ilse", "text": "Hold the wall until dawn and the vale's beacon will burn from the shrine's lamp. Rest whoever you can between waves. They'll say they don't need it."},
	],
	"mv_sanctuary_outro": [
		{"who": "ilse", "text": "Dawn, and the hospice stands. The beacon on the shrine is lit: Mercy Vale answers the Line."},
		{"who": "ilse", "text": "Our healers will share their deepest arts with yours now. No one you bring us will be lost if it can be helped."},
		{"who": "hale", "text": "Give me an hour and I'll walk the wall again."},
		{"who": "ilse", "text": "Sit down."},
	],
	"dd_entrance_intro": [
		{"who": "dagna", "text": "Ha! Reinforcements! Perfect timing, friend: they're at the mine entrance, the canyon road's the only way in, and I've just put the kettle on."},
		{"who": "dagna", "text": "The guild's lending you a cannon and a gold mine, already dug. Free! Well, nearly. Mind the sappers: they'll bring the canyon down on us."},
	],
	"dd_entrance_outro": [
		{"who": "dagna", "text": "HA! That's how you hold a canyon! Did you hear that last shot? Deepdelve's gold and Deepdelve's guns are yours, Commander."},
		{"who": "dagna", "text": "You'll get mines that dig while you fight, and cannon crews that hit like falling rock. Good price, too. I'll do you a better one if you win."},
		{"who": "dagna", "text": "And tell Vell the Mining Guild still remembers who paid for his towers. Then tell him thanks, from me."},
		{"who": "marshal", "text": "Gold buys swords. Swords can be broken. Cut their roads to the foundries.", "if": {"not_won": "sable_crossing"}},
		{"who": "ogre", "text": "Gold buys swords, and I have broken every sword it ever bought. Let them dig.", "if": {"won": "sable_crossing"}},
	],
	"dd_orerun_intro": [
		{"who": "dagna", "text": "The foundries need ore and the roads are crawling with them. One cart, over the ridge and through the pass. Worth more than your keep, that cart."},
		{"who": "dagna", "text": "Walk your troops with it. If the cart makes it, the forges light, and so does our beacon. If it doesn't, we're having words."},
	],
	"dd_orerun_outro": [
		{"who": "dagna", "text": "The ore's in, the forges are roaring and the beacon over the mine is burning. Deepdelve answers the Line!"},
		{"who": "dagna", "text": "Your miners and gun crews can learn the guild's best work now. On the house! Don't tell the guild."},
	],
	# --- The Arcane Spires: the truth of the Line ----------------------------------------------
	"sp_circle_intro": [
		{"who": "ysolde", "text": "So the Line remembers the Spires at last. The Circle below my tower was the Conclave's heart until the King's horde broke it. Cracked it, strictly. No: broke it."},
		{"who": "ysolde", "text": "Take it back and hold it. My mages will fight beside you. Mind the sigils: a mage posted on the one of its own art fights as mages did when the Line was young."},
		{"who": "ysolde", "text": "Why they do that is a lovely question. Resonance, I think, or... no, not resonance. Later. Hold the Circle."},
	],
	"sp_circle_outro": [
		{"who": "ysolde", "text": "The Circle is ours again, and the Mage Conclave stands with the Line. Our mages and our towers are yours, and the old fire and thunder of the walls."},
		{"who": "ysolde", "text": "The Magi who held the Circle beside you came back, every one. The Conclave won't forget it.", "if": {"flag": "magi_stood"}},
		{"who": "ysolde", "text": "You should know what you are rebuilding, Commander. The Line was sworn at Dawnspire, centuries ago, by every people of the continent. Its beacons were first lit from this Circle.", "scene": "oath"},
		{"who": "ogre", "text": "Mages. They lit the beacons against me once. Let them remember how that ended."},
	],
	"sp_relight_intro": [
		{"who": "ysolde", "text": "Three spires fed the beacons. Relight them and the Spires' beacon burns for the first time since the Line broke. Since it was broken, I should say."},
		{"who": "ysolde", "text": "Broken, Commander. The Ogre King didn't break it. We did. The Free Cities wanted the trade roads, the Guild wanted the mines, every people wanted the beacons for itself.", "scene": "wars"},
		{"who": "ysolde", "text": "He was a chieftain of the wastes once, who bound the warring clans under one banner. Not all came willingly, and some refuse him still.", "scene": "clans"},
		{"who": "ysolde", "text": "For fifty years he has sat in Dawnspire, reaching a little further every year, while each of us told ourselves it was someone else's border.", "scene": "conquest"},
		{"who": "ysolde", "text": "When he came, we were already at each other's throats, and the beacons went dark one by one. Hold the spires. Lose two and ours stays dark as well."},
	],
	"sp_relight_outro": [
		{"who": "ysolde", "text": "The beacon burns. Look at it, Commander: the first light from the Spires in two hundred years. And bluer than the texts say. How marvellous. They were wrong!"},
		{"who": "ysolde", "text": "Our deepest arts are yours now. Your mages may reach the fourth tier of every art."},
		{"who": "ysolde", "text": "One beacon is left: Dawnspire's, at the heart of the Line. The King sits in its citadel, and it has been dark since the day we broke our oath. That is where this ends."},
		{"who": "ogre", "text": "So the mages remember. Then they remember how it ended last time. Come to Dawnspire, little commander. See how it ends again."},
	],
	"ds_assault_intro": [
		{"who": "hale", "text": "Dawnspire. I never thought I'd see its walls with an army of my own under them."},
		{"who": "ysolde", "text": "Three walls stand between us and the citadel: the outer gate, the iron portcullis of the bailey, and the Dawn Gate itself."},
		{"who": "ysolde", "text": "The Guild has built you a ram. Keep it alive, and it will break what it can. What it can't, we'll find another way through."},
		{"who": "hale", "text": "And they took prisoners on their way north. Ashwatch's own garrison is in there somewhere. If they live, we bring them out. Every one. I know their names."},
		{"who": "hale", "text": "And not only ours. Marshborn, plains clans, even ogres who would not bend the knee to him."},
		{"who": "ogre", "text": "Knock, then, little commander. Dawnspire has been mine for fifty years. It will be mine for one more day.", "if": {"beacons_below": 9}},
		{"who": "hale", "text": "Commander, look at the walls. More towers than our scouts counted, and the gates braced. He knew we were coming.", "if": {"beacons": 9}},
		{"who": "ysolde", "text": "Every beacon of the Line burns tonight, all nine. He has seen them from his tower, and he has made ready for us.", "if": {"beacons": 9}},
		{"who": "ogre", "text": "Nine fires. The whole Line, come back from the dead to knock at my door. Then I will open every gate I have, and bury it here.", "if": {"beacons": 9}},
	],
	# In the Throne Room, as the army comes in: he speaks from the Dawn Throne.
	"ds_throne": [
		{"who": "ogre", "text": "So you came all the way to my throne. The Line's throne, once. They sat here and swore their oaths, and broke every one."},
		{"who": "ogre", "text": "I didn't take Dawnspire, little commander. They left it lying in the road. I only picked it up."},
		{"who": "ogre", "text": "Every beacon burning. Every people at your back. You think that makes you something they never were. Come and show me.", "if": {"beacons": 9}},
		{"who": "hale", "text": "Hold the standard, and watch the ground: he shows his slams before they land. Get clear when the red ring fills."},
	],
	# The standard route: the Ogre King falls in his throne room.
	"ds_king_falls": [
		{"who": "ogre", "text": "No... not to a frontier captain with borrowed soldiers..."},
		{"who": "hale", "text": "He's down. The Ogre King is down! Someone check. Twice."},
	],
	# The nine-beacon route: beaten, he draws on what's under Dawnspire.
	"ds_unbound": [
		{"who": "unbound", "text": "Down? You think I am down? Look at your beacons, little commander. Every one of them a promise. Every one of them a lie, once."},
		{"who": "unbound", "text": "This beacon was the first to go dark. I drank it dry, and the curse of every oath they broke with it. Their betrayal is my strength."},
		{"who": "unbound", "text": "Now I will have all of it. Run, if you like. The castle is mine. The field outside is mine. I will meet your Line there, and end it."},
		{"who": "ysolde", "text": "He's pulling on the beacon itself. The whole citadel's coming apart around it. Commander, out! Get everyone out!"},
		{"who": "hale", "text": "Back the way we came, hall by hall! And anything of his that gets out before us will be waiting for us outside. Cut them off if you can."},
	],
	# Out of the castle, onto the Fields of Dawn: the whole Line comes.
	"ds_field": [
		{"who": "hale", "text": "Dawnspire... the whole citadel's coming down behind us."},
		{"who": "ysolde", "text": "He has torn the beacon out of its heart, and every broken oath with it. Centuries of stone could not hold what he is drawing on."},
		{"who": "unbound", "text": "Your Line raised these walls to stand forever. They stood exactly as long as your promises did.", "scene": "unbound_ruins"},
		{"who": "hale", "text": "Then let them fall. Dawnspire was never the walls. It was the people inside them, and they're out here with us now."},
		{"who": "hale", "text": "We're out. And look: the Line's come for us. Every banner we've fought beside."},
		{"who": "vell", "text": "The Guild's here, Commander, with every engine we could haul up the road. All of them calibrated. On the way.", "if": {"ally": "stonehollow"}},
		{"who": "thorne", "text": "The Watch has the high ground. Point us at him. Best shot buys the drinks.", "if": {"ally": "greenwood"}},
		{"who": "ilse", "text": "The Sanctuary stands behind you. No one falls today that we can reach.", "if": {"ally": "mercyvale"}},
		{"who": "dagna", "text": "Deepdelve came up out of the mountain for this, and we brought every cannon we own. Let's make some noise!", "if": {"ally": "deepdelve"}},
		{"who": "ysra", "text": "The North keeps its word this time. Try not to waste it.", "if": {"ally": "frostmarch"}},
		{"who": "kaito", "text": "Breathe, Commander. Then strike. I've been warming up since the river.", "if": {"ally": "monastery"}},
		{"who": "coralie", "text": "The Free Cities have paid for this battle in full. We intend to see it won. I've already started the song.", "if": {"ally": "freecities"}},
		{"who": "ysolde", "text": "When he charges, he leaves himself open after. That is when every one of us strikes."},
		{"who": "hale", "text": "We can't hold him here. We fight him back the way we came, field by field, down to the camp, and every people of the Line waiting along the road. He doesn't reach that camp."},
		{"who": "unbound", "text": "All of you, on one field. Good. Then I only have to win once.", "scene": "unbound_ruins"},
	],
	"ds_assault_outro": [
		{"who": "hale", "text": "The Ogre King is dead. Dawnspire is ours.", "if": {"no_flag": "ds_united"}},
		{"who": "ysolde", "text": "Fifty years under him, two hundred years dark, and the citadel at the heart of the Line is free. The beacon here is cold, but it can be lit again.", "if": {"no_flag": "ds_united"}},
		{"who": "hale", "text": "Not every people came to this fight, Commander. The Line holds today. Whether it holds tomorrow is up to all of them.", "if": {"no_flag": "ds_united"}},
		{"who": "hale", "text": "He's gone. Truly gone. Dawnspire's in ruins, but it's free.", "if": {"flag": "ds_united"}},
		{"who": "ysolde", "text": "Nine beacons, and now a tenth: Dawnspire's own, lit by every people together. The first time it has burned since the oath was broken.", "if": {"flag": "ds_united"}},
		{"who": "vell", "text": "The Guild will raise the walls again. Properly, this time.", "if": {"flag": "ds_united"}},
		{"who": "ilse", "text": "We'll tend the wounded of every side. That was always the oath, wasn't it?", "if": {"flag": "ds_united"}},
		{"who": "hale", "text": "Look who's lighting it. Elves and dwarves, Marshborn and plains clans, ogres who refused him. More peoples than ever swore the first oath.", "if": {"flag": "ds_united"}},
		{"who": "tamsin", "text": "I walked all the way from Ashwatch for this, and my knees want it known. Somebody hand me a torch.", "if": {"flag": "ds_united"}},
		{"who": "tamsin", "text": "And after, I'll carve their names in the Hall at Ashwatch. Every one who fell to bring us here, and every one who came.", "if": {"flag": "ds_united"}},
		{"who": "hale", "text": "No one holds the line alone. We swore it once and broke it. Let's not break it again.", "if": {"flag": "ds_united"}},
	],
	"sp_archive_intro": [
		{"who": "ysolde", "text": "Under the tower lies the Archive: the oaths of the Line, sealed when it fell, so no one could read what we had broken.", "scene": "dark"},
		{"who": "ysolde", "text": "My mages will open its wards. They're layered, each keyed to the one before, which is elegant, really... the short version. It takes time. Keep the King off the Archive."},
	],
	"sp_archive_outro": [
		{"who": "ysolde", "text": "The oaths: every people swore to hold the line for the others, whatever it cost them. And every people broke it, for gold or land or pride."},
		{"who": "ysolde", "text": "The Dragonkin wrote it long before us, in records older than the Spires: an oath sworn with magic does not end when it is broken. Its power goes somewhere."},
		{"who": "ysolde", "text": "You hold the line for others without being asked, Commander. Our mages have seen it. They'll learn from you, as you've learned from them."},
	],
	"sh_rings_intro": [
		{"who": "vell", "text": "The Guild built the quarry two walls deep, Commander, for a day like this. They'll go for the outer gates first."},
		{"who": "vell", "text": "If a wall goes, don't die on it. Fall back behind the next one. Walls can be rebuilt. Engineers can't."},
	],
	"sh_rings_outro": [
		{"who": "vell", "text": "Both rings scratched and the keep untouched. The Guild will want to see the plans again. Properly, this time."},
	],
	"mv_relief_intro": [
		{"who": "ilse", "text": "Thornby's shrine is surrounded up the valley. Its keepers are holding, but not for long."},
		{"who": "hale", "text": "Then we march. Every minute on the road is someone at that shrine who doesn't come home."},
	],
	"mv_relief_outro": [
		{"who": "ilse", "text": "Thornby stands. Its keepers are tending our wounded now, as we tended theirs. That is how it should be."},
	],
	"dd_last_intro": [
		{"who": "dagna", "text": "The road down's cut and the lifts are wrecked. What we've got at the gate is all we've got."},
		{"who": "dagna", "text": "So nobody's a hero today. Pull back when you're hurt, drag your mates back when they're down, and hold that gate."},
	],
	"dd_last_outro": [
		{"who": "dagna", "text": "Still here. Every one of us who could be. Somebody fetch the ale, and somebody else fix the lifts."},
	],
	"fm_thaw_intro": [
		{"who": "ysra", "text": "The thaw has opened the pass for a few days. Long enough to take back what they took from us, if we are quick."},
		{"who": "ysra", "text": "Hold, then strike when they falter. The cairn, the ice bridge, the high camp. Each one taken, we hold."},
	],
	"fm_thaw_outro": [
		{"who": "ysra", "text": "The high camp is ours again. Winter will close the pass behind us, and this time it closes on them."},
	],
	"mo_ringed_intro": [
		{"who": "kaito", "text": "They have surrounded us on every side. Good. Now there is no direction we cannot strike."},
		{"who": "kaito", "text": "Watch for where they press hardest, and move there. The reserve waits at the bell house until you call it."},
	],
	"mo_ringed_outro": [
		{"who": "kaito", "text": "The ring is broken. Breathe. Then ring the bells, so the valley knows."},
	],
	"op_siege_camp_intro": [
		{"who": "vell", "text": "Their siege camp's on this bank, Commander: powder, ladders, sappers by the dozen. Burn it now and the Marshal comes to the river without them."},
		{"who": "hale", "text": "It isn't the main fight. But every sapper that dies here is one that never reaches our wall at the crossing."},
	],
	"op_siege_camp_outro": [
		{"who": "vell", "text": "That's the last of their powder gone up. No sappers at the crossing, and no breaching party either. Good work."},
	],
	"op_depot_intro": [
		{"who": "hale", "text": "The Marshal's quartermasters keep a depot behind the hills. Wagons of it. If we take it, the crossing's paid for before the fight starts."},
	],
	"op_depot_outro": [
		{"who": "hale", "text": "Wagons, coin, arrows, salt pork. We'll go into Sable Crossing with full purses for once."},
	],
	"op_scouts_intro": [
		{"who": "hale", "text": "Our scouts went over the river a week ago. Three came back as far as the hills, with the Marshal's hounds behind them. Get them home."},
		{"who": "thorne", "text": "They'll have counted his host, and his roads. Bring them in alive and we'll know what's coming at the crossing.", "if": {"ally": "greenwood"}},
	],
	"op_scouts_outro": [
		{"who": "hale", "text": "They're through, and they've seen it all. At the crossing we'll know what each wave is before it comes."},
	],
	"sable_intro": [
		{"who": "hale", "text": "Sable Crossing, Commander. Two bridges and a ford, and the Marshal's whole host on the far bank. So: about even."},
		{"who": "thorne", "text": "The Watch is here. Two of our best, and the sky will rain arrows when you call for it.", "if": {"ally": "greenwood"}},
		{"who": "dagna", "text": "The guild sent gold and a mine, already digging. A loan, mind! Don't spend it all on the first bridge!", "if": {"ally": "deepdelve"}},
		{"who": "ilse", "text": "A healer walks with your line, and the Sanctuary's prayers will keep your fallen with us a little longer.", "if": {"ally": "mercyvale"}},
		{"who": "vell", "text": "My crews walled the ford overnight. Good wall. They'll have to come over the bridges, or break it, and they won't break it."},
		{"who": "marshal", "text": "You have lit a handful of fires. I have burned a hundred villages. Come, then. Hold the river.", "box": true},   # (he's on the far bank: in the box)
		{"who": "hale", "text": "No more than a dozen past us. If the crossing falls, the north never hears the beacons."},
	],
	"sable_outro": [
		{"who": "hale", "text": "The Marshal is down and his host is breaking for the north. Sable Crossing is ours!"},
		{"who": "hale", "text": "From the bridge you can see them: beacon towers on the northern hills, all dark. The road to them is open."},
		{"who": "ogre", "text": "My herald fell to a frontier commander and a handful of quarrelling peoples. Then I will come myself."},
	],
}
