extends RefCounted
## The codex's sections on the expansion's systems, built from the game's own data so they say
## what the game does. Read in game (the title menu's Codex, hud.gd show_codex) and written to
## docs/codex_expansion.md / .json by tools/codex_gen.gd for the web codex page.
## Each section: {"title", "lines": [..]}. Add a section here as each system lands.

const TD = preload("res://scripts/data/terrain_data.gd")
const VD = preload("res://scripts/data/veterancy_data.gd")
const AD = preload("res://scripts/data/achievements_data.gd")
const Data = preload("res://scripts/data/data.gd")
const Formation = preload("res://scripts/troops/formation.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
const Intel = preload("res://scripts/game/intel.gd")
const SD = preload("res://scripts/data/synergy_data.gd")
const Detection = preload("res://scripts/game/detection.gd")
const Gateways = preload("res://scripts/game/gateways.gd")
const ED = preload("res://scripts/data/elites_data.gd")
const Waves = preload("res://scripts/game/waves.gd")
const CD = preload("res://scripts/data/campaign_data.gd")

const DEED_WORDS := {"damage": "damage dealt", "kill": "kills", "priority": "high-value kills", "soak": "blows taken",
		"block": "blocks and dodges", "intercept": "intercepts and supporting thrusts", "heal": "healing", "revive": "revives",
		"status": "slows, freezes, burns, poisons and hexes", "support": "songs lifting allies in a fight",
		"assassinate": "assassinations", "wave": "waves survived"}


const AL = preload("res://scripts/data/alliance_data.gd")
const RD = preload("res://scripts/data/relics_data.gd")
const XD = preload("res://scripts/expedition/expedition_data.gd")
const CH = preload("res://scripts/mission/challenges.gd")
const Scenarios = preload("res://scripts/mission/scenarios.gd")
const LineMusic = preload("res://scripts/audio/line_music.gd")
const Clutter = preload("res://scripts/game/clutter.gd")
const Sprites = preload("res://scripts/art/sprites.gd")


static func sections() -> Array:
	var secs := []
	secs.append(_veterancy())
	secs.append(_formations())
	secs.append(_orders())
	secs.append({"title": "Control groups", "lines": [
		"Ctrl (or Cmd) + 1-9: make the selected troops a group. Ctrl+Shift+number adds them; Alt+number takes them out.",
		"Shift + number, or the group's button on the right of the field: select the group. Twice quickly: its troops held in reserve go into battle.",
		"Right-click a group's button: send it to its rally point (Ctrl+right-click sets one). Each button shows the group's size, health and how many are down.",
		"A whole group saves and recalls its own formation (Save / Saved in the orders panel).",
		"Plain number keys still hire, as before."]})
	secs.append(_scouts())
	secs.append(_synergies())
	secs.append(_reactions())
	secs.append(_emplacement("beacon", ["Unlocked in the campaign once Sable Crossing is secured; open in Classic, Freeplay, Battle Modes and the Expedition (not the Tutorial). Hotkey 9.",
			"Two beacons' auras never stack (the strongest counts); two Farsight beacons don't add up."]))
	secs.append(_emplacement("gateway", ["Unlocked in the campaign with the Mage Conclave's alliance; open in Classic, Freeplay, Battle Modes and the Expedition (not the Tutorial). Hotkey 0.",
			"Build two and they link (each to the nearest free one); Link to... in a gateway's More orders relinks it. A faint rune-line always joins a linked pair; the overlay shows it brighter.",
			"Send troops with the Gateway stance on the More orders page (a group works too). They walk to the nearest linked gateway, queue, cross out of the fight and step out beside the other on open ground, their post moved there.",
			"Safety: nobody crosses back within %d s; a gateway broken or unlinked mid-crossing lets its troops out where they went in; the mending works once in %d s per troop; foes are only ever pushed back, and bosses never." % [int(Gateways.REENTRY), int(Gateways.HEAL_AGAIN)]]))
	secs.append({"title": "Concealment and detection", "lines": [
		"Some foes can hide: drawn faint, they can't be picked out by your troops until found.",
		"Found by a troop close by (%d ft; an Assassin, or an Archer with Eagle Eye, %d ft), by being struck, by attacking, in a Beacon Tower's light (a deeper concealment needs Piercing Light), and always in the Light of the Dawn." % [int(Detection.SPOT / 10.0), int(Detection.SPOT_KEEN / 10.0)],
		"Found, a foe stays found %.1f s (twice that by Piercing Light). Guarding what it's after counters it without a beacon." % Detection.FOUND]})
	secs.append(_new_foes())
	secs.append(_elites())
	secs.append(_minibosses())
	secs.append(_regions())
	secs.append({"title": "Quality of life", "lines": [
		"Tactical pause: P or the II button. The field stands still; selecting, orders and formations still work and are carried out when it goes on.",
		"Threat notices in the corner: troops down, veterans badly hurt, the castle or an objective under attack, a breach, bosses and elites, broken formations, wrecked emplacements, hazards. Each kind has its own cooldown; several troops down together are one line.",
		"Battle report (on every end screen): the most effective soldiers, the highest damage, support, damage and kills by kind of unit, casualties and their causes, the fallen by name, gold earned and spent, promotions and deeds.",
		"Army overview: I or the Army button. Filter by kind, rank, health, upgrade path, control group, order and what they're doing; sort; click to select one, or select all shown.",
		"Upgrade previews: an upgrade card's tip shows what the next tier does to the numbers, and how many upgrades are left after.",
		"Upgrade presets: the orders panel's More page saves a troop's build (in the order it was bought) as build A or B for its kind, and buys the next steps of it for other troops, as far as the gold goes.",
		"Overlays (the View button; ` hides or shows them all): attack ranges, guard areas and posts, support auras, enemy routes, hazards and warned blows, formations, the ground round what's guarded, and Beacon light and gateway links.",
		"Freeplay's Sandbox: custom waves (kinds, how many, level, where from, how quickly, as a warband, in a blizzard; three save slots) and test controls (promote the selected, revive and heal all, hold the enemies still)."]})
	var ach := []
	for id in AD.LIST:
		ach.append("%s: %s (%s)" % [AD.LIST[id]["name"], AD.LIST[id]["desc"], AD.LIST[id]["reward"]])
	secs.append({"title": "Achievements", "lines": ["Only for show: medals, titles, banners and codex entries, never an advantage in battle."] + ach})
	# Phase 4-7: the alliance, the new battles and modes, relics, the music and the settings.
	secs.append(_operations())
	secs.append(_reinforcements())
	secs.append(_champions())
	secs.append(_memorial())
	secs.append(_battle_types())
	secs.append(_challenges())
	secs.append(_expedition())
	secs.append(_relics())
	secs.append(_music())
	secs.append(_presentation())
	return secs


static func _veterancy() -> Dictionary:
	var lines := ["Every soldier of the ten troops has a name, a service record and a rank of their own, earned by doing their job. It's separate from the campaign's training, which is unchanged.",
		"Kept when downed and revived; lost with the soldier if they fall for good. Carried with them across an operation's fields and its checkpoints."]
	for i in VD.RANKS.size():
		var r: Dictionary = VD.RANKS[i]
		var m: Dictionary = VD.RANK_MODS[i]
		var bits := []
		if m.has("hp"):
			bits.append("+%d%% health and damage" % roundi((float(m["hp"]) - 1.0) * 100.0))
		if m.has("rate"):
			bits.append("%d%% quicker attacks" % roundi((1.0 - float(m["rate"])) * 100.0))
		if m.has("down"):
			bits.append("lasts %d%% longer downed" % roundi((float(m["down"]) - 1.0) * 100.0))
		if i >= 3:
			bits.append("a little more of its role")
		if i == VD.LEGENDARY:
			bits.append("its Legendary passive")
		lines.append("%s (from %d XP): %s" % [r["name"], int(r["xp"]), ", ".join(bits) if not bits.is_empty() else "as hired"])
	for k in VD.VETERAN_KINDS:
		var rule: Dictionary = VD.XP_RULES[k]
		var deeds := []
		for d in rule:
			if d != "wave":
				deeds.append(DEED_WORDS[d])
		var lg: Dictionary = VD.LEGENDS[k]
		lines.append("%s: earns for %s. Legendary: %s. %s." % [Data.WARRIORS[k]["name"], ", ".join(deeds), lg["name"], lg["desc"]])
	lines.append("Only real effects count: damage as far as the foe had health, healing as far as it mended, a status only on a foe that hadn't it from that soldier a moment ago, blows taken only from enemies (not hazards).")
	return {"title": "Veterancy and service records", "lines": lines}


static func _formations() -> Dictionary:
	var lines := ["A formation gives its bonus only while it's held: most of its members in their places, with the make-up it needs, for a moment. Members out of place get nothing; it breaks when scattered, thinned by casualties or thrown about, and says so.",
		"The Pikeman's Phalanx path keeps its own bonuses on top of the Phalanx formation's."]
	for k in Formation.LAYOUTS:
		var need: Dictionary = Formation.BONUS_NEEDS.get(k, {})
		lines.append("%s: %s%s" % [Formation.NAMES[k], Formation.TIPS[k], Formation.bonus_text(k) if not need.is_empty() else ". No bonus."])
	return {"title": "Formations", "lines": lines}


static func _synergies() -> Dictionary:
	var lines := ["Bring two of a unit's paths to Tier III (all six upgrades) and it wakes the synergy for that pair: no extra cost. One per unit; nothing a synergy does sets off another."]
	for kind in Data.WARRIORS:
		var mine: Array = SD.of_kind(kind)
		if mine.is_empty():
			continue
		var d: Dictionary = Data.WARRIORS[kind]
		for s in mine:
			lines.append("%s, %s + %s: %s. %s" % [d["name"], d["paths"][s["paths"][0]]["name"], d["paths"][s["paths"][1]]["name"], s["name"], s["desc"]])
	return {"title": "Crosspath synergies", "lines": lines}


static func _reactions() -> Dictionary:
	var lines := ["What different troops (and their effects) do together, whatever their upgrades:"]
	for id in SD.REACTIONS:
		var r: Dictionary = SD.REACTIONS[id]
		lines.append("%s: %s" % [r["name"], r["desc"]])
	return {"title": "Inter-unit reactions", "lines": lines}


static func _emplacement(kind: String, notes: Array) -> Dictionary:
	var d: Dictionary = Data.WARRIORS[kind]
	var lines := ["%s (%dg). %s" % [d["name"], int(d["cost"]), d["desc"]]]
	for p in d["paths"]:
		var tiers := []
		for t in p["tiers"]:
			tiers.append("%s (%dg): %s" % [t["name"], int(t["cost"]), t["desc"]])
		lines.append("%s: %s" % [p["name"], "; ".join(tiers)])
	return {"title": d["name"], "lines": lines + notes}


## Phase 3's foes, from their data and their warning cards.
## Elite modifiers, from their data.
static func _elites() -> Dictionary:
	var lines := ["An elite foe wears a ring of its trait's colour round its feet and its glyph over its head; hover it to read what it does. It has %d%% more health and %d%% more bounty. In standard play a foe has at most %d. None go on bosses, the Warlord or the Wyvern." % [roundi((ED.ELITE_HP - 1.0) * 100), roundi((ED.ELITE_BOUNTY - 1.0) * 100), ED.STANDARD_MAX]]
	for id in ED.ELITES:
		var el: Dictionary = ED.ELITES[id]
		var note := ""
		if el.get("needs", "") == "blows":
			note = " (only on foes that fight hand to hand)"
		if not (el.get("not", []) as Array).is_empty():
			note += " Not on: %s." % ", ".join((el["not"] as Array).map(func(k): return str(Data.ENEMIES[k].get("name", Waves.FOE_HINTS[k][0] if Waves.FOE_HINTS.has(k) else k.capitalize()))))
		lines.append("%s: %s%s" % [el["name"], el["desc"], note])
	var c3: Dictionary = ED.CAMPAIGN[3]
	var c4: Dictionary = ED.CAMPAIGN[4]
	lines.append("Where they come: in Classic from wave %d (one), one more every %d waves after; Easy has one fewer, Hard one more, and on Hard from wave %d one a wave may carry two traits. In the campaign, none in the first two acts; in act 3 one on every other wave from wave %d; in act 4 one a wave from wave %d, two on every %drd. Never in Freeplay's waves or the Tutorial; the Sandbox's custom waves can make any foe one." % [ED.CLASSIC_FROM, ED.CLASSIC_EVERY, ED.DOUBLE_FROM, int(c3["from"]), int(c4["from"]), int(c4["more_every"])])
	return {"title": "Elite foes", "lines": lines}


## Regional terrain, from terrain_data.gd.
static func _regions() -> Dictionary:
	var K: Dictionary = TD.K
	var lines := ["Each region's ground plays its own way. Everything dangerous is shown before it happens, and nothing that blocks a way may close the last one through. Your troops step out of danger they're warned of. (Try any region in Freeplay's Sandbox: Battlefield. The campaign brings it in later.)"]
	var g: Dictionary = K["grass"]
	lines.append("Ashwatch: dry grass catches from a burning foe, a fire spell or a fireball; it smoulders %.1f s before it spreads, burns %d s (foes set burning, troops hurt %d a second) and is ash after. Frost puts it out. Click the ridge's brazier to fire the far field, once a wave." % [float(g["warn"]), int(g["burn"]), int(g["troop_dps"])])
	var b: Dictionary = K["boulders"]
	lines.append("Stonehollow: boulders block the west way; blasts break them, or click them to set charges (%dg, %d s fuse, ringed). The slopes shed rocks (%.1f s of dust and shadow first) that block a way for %d s; never both ways at once." % [int(b["cost"]), int(b["fuse"]), float(K["rockfall"]["warn"]), int(K["rockfall"]["time"])])
	lines.append("Greenwood: thickets hide foes in them (found as any hidden foe is); your troops in one can't be picked out from more than %d ft off and strike %d%% harder." % [int(float(K["thicket"]["seen"]) / 10.0), roundi(float(K["thicket"]["ambush"]) * 100)])
	var sa: Dictionary = K["sacred"]
	lines.append("Mercy Vale: sacred ground heals your troops %d a second, lifts healing %d%% and slows a downed troop's end (or gets it up sooner). Foes on it defile it (undead three times as fast, the Mourning Hand six): then it saps %d%% of a troop's health a second and halves healing, for %d s or till a Healer standing in it cleanses it." % [int(sa["regen"]), roundi(float(sa["heal"]) * 100), roundi(float(sa["rot"]) * 100), int(sa["time"])])
	var tk: Dictionary = K["track"]
	var dp: Dictionary = K["deposit"]
	lines.append("Deepdelve: carts run the track (the rails glow %.1f s first): %d to a foe on the rails and thrown aside, %d to a troop. Pull the lever to send one (every %d s). Powder seams blow when fired, blasted or clicked (%.1f s fuse): %d to everyone near, and the roof comes down there for %d s." % [float(tk["warn"]), int(tk["foe"]), int(tk["troop"]), int(tk["lever"]), float(dp["fuse"]), int(dp["damage"]), int(dp["time"])])
	var fg: Dictionary = K["floodgate"]
	lines.append("Sable Crossing: the floodgate lever floods the ford after %d s of rising water: foes in it swept back and hurt; then only the bridges cross, for %d s; %d s to refill." % [int(fg["warn"]), int(fg["time"]), int(fg["every"])])
	var le: Dictionary = K["ledge"]
	lines.append("The Monastery: troops on a ledge hit %d%% harder and take %d%% less. A foe knocked back on the steps tumbles (stunned %.1f s); at a chasm's edge it goes over (a boss clambers back, hurt)." % [roundi(float(le["power"]) * 100), roundi(float(le["guard"]) * 100), float(le["stun"])])
	lines.append("The Free Cities: click a winch to raise or lower a drawbridge (%d s) or shut or open a street gate (%.1f s); shut, nothing crosses, and the foes go round." % [int(K["drawbridge"]["swing"]), float(K["gate"]["swing"])])
	lines.append("The Arcane Spires: rifts swirl %.1f s, then for %d s carry foes (not bosses) from an upper island to the far lower one; unstable ground crackles %.1f s then flares (%d to everyone on it, hidden foes shown); a surge every so often (warned) lifts Mages and Frost Witches %d%% for %d s; on the dead stone no foe can start a spell, and your casters there are %d%% weaker." % [float(K["rift"]["warn"]), int(K["rift"]["open"]), float(K["unstable"]["warn"]), int(K["unstable"]["damage"]), roundi(float(K["surge"]["power"]) * 100), int(K["surge"]["time"]), roundi(float(K["null"]["weak"]) * 100)])
	var st: Dictionary = K["structure"]
	lines.append("Dawnspire: broken towers worn down by blasts or a boss's stomp crack (%.1f s, their fall shown) and come down (%d to those under), leaving rubble. Corrupted ground saps %d%% of a troop's health a second, weakens its blows %d%% and hurries foes. Stones from the walls are ringed %.1f s before they land (%d)." % [float(st["warn"]), int(st["damage"]), roundi(float(K["corrupt"]["rot"]) * 100), roundi(float(K["corrupt"]["weak"]) * 100), float(K["barrage"]["warn"]), int(K["barrage"]["damage"])])
	lines.append("Frostmarch keeps its thin ice and blizzards; the Pale Colossus cracks the ice and calls the winter down.")
	var maps := {}
	for id in CD.MISSIONS:
		if TD.FIELDS.has(CD.MISSIONS[id].get("map", "")):
			maps[CD.MISSIONS[id]["name"]] = true
	lines.append("Live in the campaign's battles on their regions' fields (%s), and in Classic played on one of the campaign's battlefields. Not on Classic's open meadow, in the Tutorial, or in Freeplay unless the Sandbox's Battlefield puts it there." % ", ".join(maps.keys()))
	return {"title": "Regional terrain", "lines": lines}


## The regional minibosses, from their data and their warning cards.
static func _minibosses() -> Dictionary:
	var lines := ["The Ogre King's commanders, one for each region he holds. Each is a boss (its own health bar, hard to shift, no elite traits), says who it is as it takes the field, and shows every move on the ground before it lands."]
	for k in ["hollowfang", "iron_butcher", "mourning_hand", "pale_colossus", "forsaken_magister"]:
		var e: Dictionary = Data.ENEMIES[k]
		lines.append("%s (%s; %d health, %d dmg a blow): %s" % [e["name"], {"greenwood": "the Greenwood", "deepdelve": "Deepdelve", "mercyvale": "Mercy Vale", "frostmarch": "the Frostmarch", "spires": "the Arcane Spires"}.get(e["region"], e["region"]), int(e["hp"]), int(e["damage"]), Waves.FOE_HINTS[k][1].trim_prefix("A miniboss. ")])
	var hf: Dictionary = Data.ENEMIES["hollowfang"]["mini"]
	lines.append("The Hollowfang: marks the most cut-off, worn-down troop within %d ft; howls every %d s (%.1f s rearing back) and %d wolves come in at the edges; every %d s slips out of sight for up to %d s, %d%% quicker; pounces from %d ft (%.1f s line shown first) for %d." % [int(float(hf["hunt"]["seek"]) / 10.0), int(hf["howl"]["every"]), float(hf["howl"]["wind"]), int(hf["howl"]["count"]), int(hf["vanish"]["every"]), int(hf["vanish"]["time"]), roundi((float(hf["vanish"]["speed"]) - 1.0) * 100), int(float(hf["pounce"]["range"]) / 10.0), float(hf["pounce"]["wind"]), int(hf["pounce"]["damage"])])
	var ib: Dictionary = Data.ENEMIES["iron_butcher"]["mini"]
	lines.append("The Iron Butcher: armour (%d) takes %d%% of a blow and wears by %d%% of it (blasts x%.1f, acid x%.1f); broken, it's back at half in %d s. Hammerfall every %d s (%.1f s ring, %d ft across): %d to troops, %d to walls and emplacements, then he's open %d s. Goes for walls and emplacements within %d ft; calls a siege crew and two sappers every %d s." % [int(ib["armor"]["hp"]), roundi(float(ib["armor"]["cut"]) * 100), roundi(float(ib["armor"]["wear"]) * 100), float(ib["armor"]["blast"]), float(ib["armor"]["acid"]), int(ib["armor"]["reforge"]), int(ib["hammer"]["every"]), float(ib["hammer"]["wind"]), int(float(ib["hammer"]["radius"]) / 5.0), int(ib["hammer"]["damage"]), int(ib["hammer"]["walls"]), int(ib["hammer"]["exposed"]), int(float(ib["forts"]) / 10.0), int(ib["engines"]["every"])])
	var mh: Dictionary = Data.ENEMIES["mourning_hand"]["mini"]
	lines.append("The Mourning Hand: a Gravebinder's arts too. Blight every %d s (%.1f s ring, %d ft across, %d s): %d dps, and healing on troops in it hurts for half instead (never to death). Death Knell: downed troops within %d ft lose %.1f s more a second (where they'd get up, they stay down longer)." % [int(mh["blight"]["every"]), float(mh["blight"]["wind"]), int(float(mh["blight"]["radius"]) / 5.0), int(mh["blight"]["time"]), int(mh["blight"]["dps"]), int(float(mh["knell"]["radius"]) / 10.0), float(mh["knell"]["drain"])])
	var pc: Dictionary = Data.ENEMIES["pale_colossus"]["mini"]
	lines.append("The Pale Colossus: heavy (thin ice cracks under it, and under its stomp). Frost Field every %d s on the %d thickest knots of troops (%.1f s rings): %d dmg, stunned %.1f s, then the ground slows %d%% for %d s. Winter's Breath every %d s: a blizzard's gust, warned %d s ahead." % [int(pc["frost"]["every"]), int(pc["frost"]["count"]), float(pc["frost"]["wind"]), int(pc["frost"]["damage"]), float(pc["frost"]["stun"]), roundi(float(pc["frost"]["slow"]) * 100), int(pc["frost"]["time"]), int(pc["winter"]["every"]), int(pc["winter"]["warn"])])
	var fm: Dictionary = Data.ENEMIES["forsaken_magister"]["mini"]
	lines.append("The Forsaken Magister: fire, lightning, arcane, in that order; the beam strips wards within %d ft of its mark. Drained for %d s after every %d (takes +%d%%). Blinks (%.1f s rune circle) every %d s, or sooner with a troop on it, to the marked spot furthest from your troops." % [int(float(fm["dispel"]["radius"]) / 10.0), int(fm["spent"]["time"]), int(fm["spent"]["after"]), roundi(float(fm["spent"]["vuln"]) * 100), float(fm["blink"]["wind"]), int(fm["blink"]["every"])])
	var where := []
	for k in ["hollowfang", "iron_butcher", "mourning_hand", "pale_colossus", "forsaken_magister"]:
		for id in CD.MISSIONS:
			var m: Dictionary = CD.MISSIONS[id]
			for n in m.get("extra", {}):
				if (m["extra"][n] as Array).has(k):
					where.append("%s in %s (wave %d)" % [Data.ENEMIES[k]["name"], m["name"], int(n)])
	lines.append("In the campaign, each leads the last wave of a mission in its own region, at the mission's own level, with %d%% of its health and fewer foes round it: %s." % [roundi(Waves.MINI_MISSION_HP * 100), "; ".join(where)])
	lines.append("In Classic one leads wave %d and every tenth wave after (between the Ogre King's), in turn: %s; it takes a Warlord's place. Freeplay's Sandbox can send any of them." % [Waves.MINIBOSS_FIRST, ", ".join(Waves.MINIBOSSES.map(func(k): return Data.ENEMIES[k]["name"]))])
	return {"title": "Regional minibosses", "lines": lines}


static func _new_foes() -> Dictionary:
	var lines := []
	for k in ["shadowstalker", "oathbreaker", "burrower", "beast_handler", "runestone_golem", "siege_crew"]:
		var e: Dictionary = Data.ENEMIES[k]
		var hint: Array = Waves.FOE_HINTS[k]
		lines.append("%s (%d health, %d dmg a blow): %s" % [hint[0], int(e["hp"]), int(e["damage"]), hint[1]])
	var st: Dictionary = Data.ENEMIES["shadowstalker"]["stalk"]
	var prey: Array = (st["prey"] as Array).map(func(k): return Data.WARRIORS[k]["name"])
	lines.append("Shadowstalker: hunts the nearest of your %s within %d ft; its first blow on that prey lands %.1fx." % [", ".join(prey), int(float(st["range"]) / 10.0), float(st["ambush"])])
	var su: Dictionary = Data.ENEMIES["oathbreaker"]["sunder"]
	lines.append("Oathbreaker: rings a spot within %d ft (%d ft across) for %.1f s, then sunders the troops in it for %d s (no buffs from others, wards muted, healing x%.1f); none can be sundered again for %d s after; every %d s." % [int(float(su["range"]) / 10.0), int(float(su["radius"]) / 5.0), float(su["wind"]), int(su["time"]), Warrior.SUNDER_HEAL, int(Warrior.SUNDER_GRACE), int(su["every"])])
	var bu: Dictionary = Data.ENEMIES["burrower"]["burrow"]
	lines.append("Burrower: digs in past %d ft down the field, tunnels at %d ft/s to %d ft short of the castle, heaves %.1f s before it's up, dazed %.1f s after (taking +%d%%); a troop moving onto its mound, or at the heaving ground, digs it out (dazed %.1f s longer)." % [int(float(bu["dig_y"]) / 10.0), int(float(bu["speed"]) / 10.0), int(float(bu["short"]) / 10.0), float(bu["surface"]), float(bu["dazed"]), roundi(float(bu["vuln"]) * 100), float(bu["caught"])])
	var hd: Dictionary = Data.ENEMIES["beast_handler"]["handler"]
	lines.append("Beast Handler: wolves within %d ft are in hand (they bite for %d, run %d%% faster, and go for the troop it marks every %d s within %d ft); kill it and they scatter for %d s (no pack, 25%% slower)." % [int(float(hd["radius"]) / 10.0), int(hd["bite"]), roundi(float(hd["pace"]) * 100), int(hd["every"]), int(float(hd["seek"]) / 10.0), int(hd["scatter"])])
	var gm: Dictionary = Data.ENEMIES["runestone_golem"]["golem"]
	lines.append("Runestone Golem: takes %d%% from magic, ki and ice, +%d%% from blasts; Rune Quake (%d ft across, %.1f s warning, %d dmg) every %d s, then its runes lie open for %.1f s (it stands, and takes +%d%% from everything)." % [roundi((1.0 - float(gm["resist"])) * 100), roundi(float(gm["blunt"]) * 100), int(float(gm["quake"]["radius"]) / 5.0), float(gm["quake"]["wind"]), int(gm["quake"]["damage"]), int(gm["quake"]["every"]), float(gm["exposed"]), roundi(float(gm["open"]) * 100)])
	var sg: Dictionary = Data.ENEMIES["siege_crew"]["siege"]
	lines.append("Siege Crew: stops %d ft short of the castle, builds %d s (each hit sets it back %.1f s), then a stone every %.1f s at emplacements and walls within %d ft (%d dmg), else the castle (%d); %d stones, then it comes on." % [int(float(sg["stand"]) / 10.0), int(sg["build"]), float(sg["setback"]), float(sg["every"]), int(float(sg["range"]) / 10.0), int(sg["damage"]), int(sg["castle"]), int(sg["shots"])])
	var firsts := []
	for k in ["beast_handler", "burrower", "shadowstalker", "siege_crew", "oathbreaker", "runestone_golem"]:
		var camp := []
		for id in CD.MISSIONS:
			if str(CD.MISSIONS[id]).contains('"%s"' % k):
				camp.append(CD.MISSIONS[id]["name"])
		firsts.append("%s from wave %d (at most %d a wave; campaign: %s)" % [Waves.FOE_HINTS[k][0], int(Waves.NEW_FOES[k]), int(Waves.FOE_CAPS[k]), ", ".join(camp)])
	lines.append("Where they come: in Classic one new kind a wave, " + "; ".join(firsts) + ".")
	var sqs := []
	for sq in ["Beast Masters", "Undermining", "Siege Train", "Oathsworn Knives", "Runic Bulwark"]:
		var d: Dictionary = Data.SQUADS[sq]
		sqs.append("%s (from wave %d, every %d: %s)" % [sq, int(d["from"]), int(d["every"]), ", ".join((d["kinds"] as Array).map(func(k): return str(Data.ENEMIES[k].get("name", Waves.FOE_HINTS[k][0] if Waves.FOE_HINTS.has(k) else k.capitalize()))))])
	lines.append("New squads in Classic: " + "; ".join(sqs) + ".")
	return {"title": "New foes", "lines": lines}


static func _orders() -> Dictionary:
	return {"title": "Advanced orders", "lines": [
		"Target priorities now include Intercept (whatever's about to get past its post first) and Defend the Fallen (whatever's over a downed ally).",
		"More orders (the orders panel's ... page): Stance (Normal, Hold in Reserve, Disengage, Fall Back), Retreat at (never, 25%, 40%, 60% health: self-preservation), After a kill (next foe, or back to its post), Focus Fire (click an enemy), Protect (click a troop), a fall-back point (click a spot), and Flank (blades go round to a foe's side or back).",
		"Command priority, highest first: a move order (Disengage, Fall Back), falling back when hurt, returning to post, reserve, a call answered, protect, formation place, focus target, target priority, then the nearest."]}


static func _scouts() -> Dictionary:
	var lines := ["Before each wave, the scouts' report on the next one, read from the wave that will really come (it's built a wave early). Bosses' own surprises aren't given away."]
	for i in Intel.LEVEL_NAMES.size():
		lines.append("%s: %s" % [Intel.LEVEL_NAMES[i], ["roughly how many, the most of them, that something big is with them",
				"the kinds and rough numbers, warbands named, what to look out for", "close counts and what each warband will try",
				"every kind and count, and the boss by name"][i]])
	lines.append("On Normal and harder the scouts start vague; Easy starts one better. A Beacon Tower's Farsight raises it (the sharpest beacon counts).")
	return {"title": "Scout reports", "lines": lines}


# --- Phase 4-7 ---------------------------------------------------------------------

static func _faction_name(f: String) -> String:
	return str(CD.FACTIONS.get(f, {}).get("name", f.capitalize()))


static func _operations() -> Dictionary:
	var lines := ["Optional battles before a main one, on the campaign map beside it. Each won changes the main battle; skip them all and it's as it always was."]
	for id in AL.OPERATIONS:
		var op: Dictionary = AL.OPERATIONS[id]
		lines.append("%s (before %s): %s." % [CD.MISSIONS.get(id, {}).get("name", id), CD.MISSIONS.get(op["for"], {}).get("name", op["for"]), op["gives"]])
	return {"title": "Campaign operations", "lines": lines}


static func _reinforcements() -> Dictionary:
	var lines := ["Each people that has joined the Line can be called on in a campaign battle, from the bar under the castle's abilities, while a wave is on. Who comes is free and temporary: they leave when their time is up, when the wave ends or when downed (no graves, nothing lost)."]
	for id in AL.REINFORCEMENTS:
		var r: Dictionary = AL.REINFORCEMENTS[id]
		lines.append("%s (%s; %d a battle, %d s between): %s" % [r["name"], _faction_name(r["faction"]), int(r["uses"]), int(r["cooldown"]), r["desc"]])
	return {"title": "Faction reinforcements", "lines": lines}


static func _champions() -> Dictionary:
	var lines := ["Named leaders who take the field themselves, one a campaign battle, once their people are in the Line. Tougher than any soldier, with an aura and an ability of their own instead of upgrade paths. Downed, a champion is carried back to the castle and can go out again later: never lost for good."]
	for id in AL.CHAMPIONS:
		var c: Dictionary = AL.CHAMPIONS[id]
		var who: String = CD.SPEAKERS.get(c["speaker"], {}).get("name", id.capitalize())
		var needs: String = "from the start" if c["needs"] == "" else "with " + _faction_name(c["needs"])
		var kind_name: String = Data.WARRIORS[c["kind"]]["name"]
		lines.append("%s (%s %s, %s; %d s between abilities): %s" % [who, "an" if kind_name[0] in "AEIOU" else "a", kind_name, needs, int(c["cooldown"]), c["desc"]])
	return {"title": "Champions", "lines": lines}


static func _memorial() -> Dictionary:
	return {"title": "The Hall of Remembrance", "lines": [
		"On the campaign map, at Dawnspire's foot: every soldier lost for good, by name, with their rank, where they fell and what they did; the champions; and what the Line has done.",
		"Kept in the campaign's save. \"%s\"" % AL.MEMORIAL_TEXT]}


static func _battle_types() -> Dictionary:
	var lines := ["The kinds of battle, each with its own way to win and lose. The campaign has them all; Battle Modes has one to try of each kind marked (Battle Modes)."]
	var tried := {}
	for s in Scenarios.SCENARIOS:
		tried[Scenarios.SCENARIOS[s].get("type", "")] = true
	for t in Scenarios.TYPES:
		var ty: Dictionary = Scenarios.TYPES[t]
		lines.append("%s%s: %s." % [ty["name"], " (Battle Modes)" if tried.has(t) else "", _blurb(str(ty["blurb"]))])
	return {"title": "Battle types", "lines": lines}


## A card's blurb (short lines) as one sentence or two: a line starting with a capital is a new sentence.
static func _blurb(b: String) -> String:
	var out := ""
	for part in b.split("\n"):
		if out != "":
			out += (". " if part[0] == part[0].to_upper() and part[0] != part[0].to_lower() else " ")
		out += part
	return out


static func _challenges() -> Dictionary:
	var lines := ["Ten handmade battles (the title menu's Challenges), each testing one side of command, with a fixed number of waves. A medal for each: bronze for a win, silver and gold for doing it better. Rewards are only for show."]
	for id in CH.CHALLENGES:
		var c: Dictionary = CH.CHALLENGES[id]
		lines.append("%s (%d waves): %s" % [c["name"], int(c["waves"]), c["desc"]])
	return {"title": "Challenge mode", "lines": lines}


static func _expedition() -> Dictionary:
	var lines := ["A run along a branching road of %d columns: a battle first, the Warlord's Host at the end. The same army goes the whole way: its soldiers keep their ranks, their wounds (a troop downed at a battle's end comes on with %d%% health) and their deaths. Choose a company to set out with and %dg." % [XD.COLUMNS, roundi(XD.INJURED_HP * 100), XD.START_GOLD]]
	for k in XD.COMPANIES:
		lines.append("%s: %s." % [XD.COMPANIES[k]["name"], XD.COMPANIES[k]["text"]])
	var battles := []
	for k in XD.BATTLES:
		battles.append("%s (%s)" % [XD.NODES[k]["name"], XD.NODES[k]["reward"].to_lower()])
	lines.append("Battles on the road: " + ", ".join(battles) + ". The danger each shows is what it holds.")
	for k in XD.EVENTS:
		lines.append("%s (%s): %s" % [XD.NODES[k]["name"], XD.NODES[k]["reward"].to_lower(), XD.NODES[k]["text"]])
	lines.append("Stops between battles don't heal: troops recover soon after the next battle starts. Emplacements and walls left on a field come back as %d%% of their cost." % roundi(XD.SALVAGE * 100))
	return {"title": "Expedition", "lines": lines}


static func _relics() -> Dictionary:
	var lines := ["Old things of the peoples of the Line, found on an Expedition (in elite and desperate battles, shrines, merchants and the road). Each changes how a battle plays. At most %d carried, never two of one; a full pack means leaving one behind. Rarity: common, rare or legendary (offered %d / %d / %d times in a hundred; a merchant asks %dg / %dg / %dg)." % [RD.MAX_HELD, int(RD.RARITY["common"]), int(RD.RARITY["rare"]), int(RD.RARITY["legendary"]), int(RD.PRICE["common"]), int(RD.PRICE["rare"]), int(RD.PRICE["legendary"])],
		"Safeguards: the Banner raises one troop a wave, no more; gold relics are a share of what's earned, never gold from nothing; no relic halves a cooldown or more."]
	for id in RD.RELICS:
		var r: Dictionary = RD.RELICS[id]
		lines.append("%s (%s): %s %s" % [r["name"], r["rarity"], r["text"], r.get("lore", "")])
	return {"title": "Relics", "lines": lines}


static func _music() -> Dictionary:
	var lines := ["The battle music follows the battle. Between waves, each region's calm music. A wave begins and its drums come in; many foes at grips with the troops bring a heavier pulse; the enemy at the gates sounds an alarm; a boss arrives with its own sting and a dark drone; when the castle, an objective or the army is nearly gone, the Line's motif rises over everything. Victory and defeat end on the region's own cadence.",
		"Changes fade slowly and hold a while (no flicker). Nothing plays over a story scene. The music volume covers all of it; with the music off, the old victory and defeat sounds play.",
		"The Line's motif is the alliance's own tune, played by each people in its own way:"]
	for f in LineMusic.ARRANGEMENTS:
		var a: Dictionary = LineMusic.ARRANGEMENTS[f]
		lines.append("%s: %s, over %s." % [a["name"], {"brass": "brass", "lowbrass": "low brass", "woodwind": "woodwinds", "choir": "a choir", "strings": "strings",
				"bells": "bells", "pluck": "plucked strings", "fiddle": "fiddles", "pizz": "plucked strings", "ethereal": "glassy, ringing tones"}[a["lead"]], {"military": "military drums", "anvil": "anvils and drums", "hand": "hand drums",
				"soft": "soft timpani", "heavy": "heavy drums", "taiko": "great drums", "lively": "tambourine and drum", "war": "war drums"}[a["drums"]]])
	lines[lines.size() - 1] += " At Dawnspire the peoples take the motif in turn, then all play it together."
	return {"title": "Music of the Line", "lines": lines}


static func _presentation() -> Dictionary:
	return {"title": "Settings and the Wardrobe", "lines": [
		"Settings (the title menu) and the in-battle Menu: music and effects volumes, and how busy the field looks.",
		"Effects: %s (everything), %s (small bursts and sparkles thinned once the field is busy; fewer falling bodies), %s (only the big effects: attacks' beams and bolts, large blasts, a boss's)." % [Clutter.FX_NAMES[2], Clutter.FX_NAMES[1], Clutter.FX_NAMES[0]],
		"Combat text: %s, %s (no gold, damage or healing numbers; promotions, synergies, formations and abilities still named), %s (no floating words; the notices and messages stay)." % [Clutter.TEXT_NAMES[2], Clutter.TEXT_NAMES[1], Clutter.TEXT_NAMES[0]],
		"Wardrobe (the title menu): each of the ten troops in its own outfits or another costume, everywhere it's drawn. Only a look: %s." % ", ".join(Sprites.SKINS.keys().map(func(k): return "%s as %s" % [Data.WARRIORS[k]["name"], Sprites.SKINS[k].values()[0]])),
		"All three are kept with the volumes, not in a save."]}
