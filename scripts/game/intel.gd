extends RefCounted
## Scout reports: word of the next wave before it comes, read from the wave itself (it's
## built a wave early and kept, so what the report says is what comes). How much the
## scouts can tell depends on the intel level (0-3: see level()):
##   0  vague: roughly how many, the most of them, that something big is with them
##   1  informed: the kinds and rough numbers, warbands named, elites, siege and fliers
##   2  detailed: counts to within a few, what each warband will try
##   3  exact: every kind and count
## A boss's own surprises are never spelled out (only that a great foe is coming; its name
## from level 3). Nothing is said that isn't so: no wave, no report.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const Data = preload("res://scripts/data/data.gd")
const Waves = preload("res://scripts/game/waves.gd")

var main
var preview := {}          # the next wave, built ahead: {"wave", "list", "squads"}
var rng := RandomNumberGenerator.new()   # the scouted wave's own rolls (see waves.wave_rng)
var salt := 0                            # varies the waves from battle to battle (0 in tests: the same every run)
var bonus_sources := {}    # what raises the intel level (id -> levels): a Beacon's Farsight, a campaign deed...

const LEVEL_NAMES := ["Vague", "Informed", "Detailed", "Exact"]
const THREATS := ["Light", "Moderate", "Heavy", "Severe", "Overwhelming"]
## What scouts say to look out for, by kind of foe (said once per report, for those present).
const WARN := {
	"sapper": "Sappers will go for your walls and emplacements",
	"wolf": "fast Wolves may try to slip past the front line",
	"bat": "Bats will fly over your line",
	"wyvern": "a Wyvern will strike from the air",
	"boltflinger": "Boltflingers' bolts go straight through a line",
	"warmage": "Horde Mages will be casting from the back",
	"shieldbearer": "Shieldbearers will turn shots aside from the front",
	"troll": "Trolls heal unless they're kept hurt (fire stops it)",
	"slime": "Slimes shrug off blades and arrows",
	"skeleton_archer": "Skeleton Archers will hang back and shoot",
	"ogre": "an Ogre will throw troops out of the line",
	"gravebinder": "a Gravebinder can raise your fallen",
	"drummer": "a War Drummer drives the light troops on",
	"burrower": "Burrowers will tunnel under your lines and come up behind them",
	"beast_handler": "a Beast Handler will set the wolves on your loneliest troops",
	"runestone_golem": "a Runestone Golem shrugs off magic: bring blades",
	"siege_crew": "a Siege Crew will set up a mangonel out of reach",
	"oathbreaker": "Oathbreakers will cut your troops off from their songs, wards and healing for a while",
	"shadowstalker": "Shadowstalkers will slip past the line for your support troops",
}
const BOSS_KINDS := ["ogre_king", "ogre_unbound", "ash_marshal"]


func _init(m) -> void:
	main = m
	salt = 0 if Campaign.base_path != "user://campaign.cfg" else int(Time.get_ticks_usec() % 1000003)


## The intel level now: a little on Easy, more from what the player has (sources), all of
## it in Freeplay. 0-3.
func level() -> int:
	if main.freeplay:
		return 3
	var l: int = 1 if main.difficulty == "easy" else 0
	for k in bonus_sources:
		l += int(bonus_sources[k])
	if main.rules != null and main.rules.has_method("intel_bonus"):
		l += int(main.rules.intel_bonus())
	return clampi(l, 0, 3)


## The next wave, built now if it isn't yet (null if there isn't one to come).
func peek():
	if not main.started or main.game_over or main.freeplay or main.tutorial:
		return null
	var n: int = main.wave + 1
	if main.wave_active:
		return null
	if main.missions.scripted() and n > main.missions.last_wave():
		return null
	if preview.get("wave", -1) != n:
		var keep: Array = main.wave_squads
		rng.seed = hash([salt, n, main.map_id, main.mission.get("name", "")])
		main.waves.wave_rng = rng
		var list: Array = main.waves._build_wave(n)
		main.waves.wave_rng = null
		preview = {"wave": n, "list": list, "squads": main.wave_squads.duplicate()}
		main.wave_squads = keep
	return preview


## For start_wave: the wave built ahead, if it's this one ([] if not: it's built then).
func take(n: int) -> Array:
	if preview.get("wave", -1) != n:
		return []
	var list: Array = preview["list"]
	main.wave_squads = preview["squads"]
	preview = {}
	return list


## The report on the next wave, as lines (title first). [] when there's nothing to tell.
func report(lvl := -1) -> Array:
	var p = peek()
	if p == null:
		return []
	if lvl < 0:
		lvl = level()
	var list: Array = p["list"]
	var counts := {}
	for k in list:
		counts[k] = int(counts.get(k, 0)) + 1
	var kinds: Array = counts.keys()
	kinds.sort_custom(func(a, b): return counts[a] > counts[b])
	var out := ["Scouts' report: wave %d  (%s)" % [p["wave"], LEVEL_NAMES[lvl]]]
	var total := list.size()
	var boss := kinds.filter(func(k): return BOSS_KINDS.has(k) or Data.ENEMIES.get(k, {}).get("boss", false))
	var elites := kinds.filter(func(k): return k == "warlord" or k == "wyvern")
	match lvl:
		0:
			var main_kinds: Array = kinds.filter(func(k): return not boss.has(k)).slice(0, 2).map(func(k): return _plural(k, 2).to_lower())
			out.append("About %d foes%s." % [_round(total, 5), (": mostly " + " and ".join(main_kinds)) if not main_kinds.is_empty() else ""])
			if not elites.is_empty() or not boss.is_empty():
				out.append("Something big marches with them.")
		_:
			var bits := []
			for k in kinds:
				if boss.has(k):
					continue
				var c: int = counts[k]
				var shown := str(c) if lvl >= 3 else ("~%d" % _round(c, 2 if lvl == 2 else 3) if c > 2 else str(c))
				bits.append("%s %s" % [shown, _plural(k, c)])
			var cap := 6 if lvl == 1 else 99
			out.append(", ".join(bits.slice(0, cap)) + (" and more" if bits.size() > cap else "") + ".")
			for sq in p["squads"]:
				out.append("A %s has been spotted%s." % [sq, (": " + _squad_aim(sq)) if lvl >= 2 else ""])
			if not boss.is_empty():
				out.append(("%s comes with them." % Data.ENEMIES[boss[0]].get("name", "A great foe")) if lvl >= 3 else "A great foe comes with them.")
	# What to look out for (informed and up), from what's really in it.
	if lvl >= 1:
		var warn := []
		for k in kinds:
			if WARN.has(k):
				warn.append(WARN[k])
		if not warn.is_empty():
			var s: String = "; ".join(warn.slice(0, 2 if lvl == 1 else 4))
			out.append(s[0].to_upper() + s.substr(1) + ".")
	var where := _where()
	if where != "":
		out.append(where)
	var hz := _hazards()
	if hz != "":
		out.append(hz)
	out.append("Threat: %s." % THREATS[threat_level(list, int(p["wave"]))])
	return out


## How hard the wave looks against the army there now (0-4: THREATS).
func threat_level(list: Array, n: int) -> int:
	var lvl: int = main.missions.wave_level(n)
	var foe := 0.0
	for k in list:
		var d: Dictionary = Data.ENEMIES.get(k, {})
		foe += float(d.get("hp", 30.0)) * pow(Data.HP_GROWTH, mini(lvl, Data.FINAL_WAVE) - 1) * (1.0 + float(d.get("damage", 4.0)) / 20.0)
	var army := 0.0
	for w in main.battlefield.get_warriors():
		if w.is_active() and not w.wall_guard:
			army += w.max_hp * 0.5 + w.damage / maxf(w.cooldown, 0.2) * 25.0
	var r := foe / maxf(army, 50.0)
	return 0 if r < 0.5 else (1 if r < 1.0 else (2 if r < 1.8 else (3 if r < 3.0 else 4)))


func _squad_aim(sq: String) -> String:
	var kinds: Array = Data.SQUADS.get(sq, {}).get("kinds", [])
	var aims := []
	for k in kinds:
		if WARN.has(k) and not aims.has(WARN[k]):
			aims.append(WARN[k])
	return ", ".join(aims.slice(0, 2)) if not aims.is_empty() else "they'll come on together"


func _where() -> String:
	if main.rules != null and main.rules.guards() and not main.rules.objectives().is_empty():
		return "They'll make for what you're guarding."
	return ""


func _hazards() -> String:
	var bits := []
	if main.hazards != null and not main.hazards.blizzard.is_empty():
		bits.append("a blizzard may blow in")
	if main.mission.has("night"):
		bits.append("it's dark out there")
	if main.hazards != null and not main.hazards.ice.is_empty():
		bits.append("thin ice will give under heavy feet")
	if bits.is_empty():
		return ""
	var s: String = ", ".join(bits)
	return "The field: " + s + "."


static func _round(v: int, step: int) -> int:
	return maxi(step, roundi(float(v) / step) * step)


static func _plural(k: String, c: int) -> String:
	var n: String = Data.ENEMIES.get(k, {}).get("name", "")
	if n == "":
		n = Waves.FOE_HINTS[k][0] if Waves.FOE_HINTS.has(k) else k.capitalize()
	if c == 1:
		return n
	if n.ends_with("f"):
		return n.substr(0, n.length() - 1) + "ves"
	if n.ends_with("s"):
		return n
	return n + "s"
