extends RefCounted
## Individual veterancy: what each soldier earns for doing their job, the five ranks, what
## each rank gives, the Legendary passives, and the names soldiers are given. Read by
## troops/soldier.gd (the record) and game/service.gd (earning, promotions, passives).
##
## This is a second track beside the campaign's training (campaign_data.gd XP_RATES, per
## kind of unit): it never feeds it, and it's kept per soldier, not per kind.
##
## Only the ten standard troops are soldiers with ranks (VETERAN_KINDS). Emplacements keep a
## service record (their battle stats) but never rank up.

const VETERAN_KINDS := ["swordsman", "pikeman", "archer", "mage", "frost", "martial", "assassin", "healer", "bard", "alchemist"]

## Rank: name, XP it starts at, short name for the pip. Paced (tools/veterancy_sim.gd, Classic
## on Normal) so a soldier hired early and kept alive is Seasoned by about wave 6-10, a
## Veteran by 17-20 and Elite by 28-35; only the busiest few are Legendary by wave 40.
const RANKS := [
	{"name": "Recruit", "xp": 0.0, "short": ""},
	{"name": "Seasoned", "xp": 350.0, "short": "I"},
	{"name": "Veteran", "xp": 1800.0, "short": "II"},
	{"name": "Elite", "xp": 5000.0, "short": "III"},
	{"name": "Legendary", "xp": 11000.0, "short": "L"},
]
const LEGENDARY := 4

## What each rank gives, as stat multipliers (on top of upgrades; see game/modifiers.gd).
## "rate": attack cooldown multiplier (below 1: quicker). "down": how long a downed troop
## lasts before it's lost (more: more time to be revived). Kept small: upgrades come first.
const RANK_MODS := [
	{},
	{"hp": 1.05, "damage": 1.05},
	{"hp": 1.10, "damage": 1.10},
	{"hp": 1.12, "damage": 1.12, "rate": 0.94, "down": 1.25},
	{"hp": 1.12, "damage": 1.12, "rate": 0.94, "down": 1.25},
]
## Elite and up: a little more of what each kind is for (on top of RANK_MODS).
const ROLE_MODS := {
	"swordsman": {"armor": 0.04},
	"pikeman": {"armor": 0.03, "range": 1.05},
	"archer": {"range": 1.06},
	"mage": {"splash": 1.08},
	"frost": {"slow_time": 1.15},
	"martial": {"speed": 1.06},
	"assassin": {"speed": 1.06},
	"healer": {"range": 1.08},
	"bard": {"song_radius": 1.08},
	"alchemist": {"splash": 1.08},
}

## What earns XP, per kind (multipliers on the base amounts in XP_BASE). A deed missing
## from a kind's row is worth nothing to it.
##   damage     per point of a foe's health really taken off (never more than it had)
##   kill       per kill, times the foe's tier
##   priority   on top, a "valuable" foe killed (a caster, a sapper, a big one: tier 4+)
##   soak       per point of an enemy's blow or shot taken (after armour), not hazards
##   block      a blow blocked (Knights' shields), or dodged (Martial Artists)
##   intercept  a foe caught charging in (Pikemen), or a supporting thrust
##   heal       per point of health really restored to a hurt ally
##   revive     an ally brought back from downed
##   status     a slow, freeze, burn, poison, hex or bewitch put on a foe that hadn't it
##   support    per ally under a Bard's song while that ally is fighting (a few times a second)
##   assassinate  an Assassin's opening strike or chain kill
##   wave       surviving a wave on the field (everyone)
const XP_BASE := {"damage": 0.05, "kill": 4.0, "priority": 12.0, "soak": 0.5, "block": 4.0, "intercept": 10.0,
		"heal": 0.4, "revive": 30.0, "status": 3.0, "support": 0.1, "assassinate": 20.0, "wave": 40.0}
## (Damage is worth little a point: foes' health grows 12% a wave, so damage would otherwise
## swamp everything late on and leave the Healers, Bards and Frost Witches far behind.
## Kills, by the foe's tier, and waves held carry most of it.) The multipliers even out the
## roles: each kind earns at about the same pace for doing its own job.
const XP_RULES := {
	"swordsman": {"damage": 1.0, "kill": 1.0, "soak": 0.8, "block": 1.0, "wave": 1.0},
	"pikeman": {"damage": 1.5, "kill": 1.5, "soak": 1.2, "intercept": 2.5, "wave": 1.0},
	"archer": {"damage": 0.8, "kill": 1.0, "priority": 1.0, "wave": 1.0},
	"mage": {"damage": 0.8, "kill": 0.8, "status": 1.0, "wave": 1.0},
	"frost": {"damage": 1.0, "kill": 1.0, "status": 1.3, "wave": 1.0},
	"martial": {"damage": 0.8, "kill": 1.0, "soak": 0.8, "block": 1.0, "wave": 1.0},
	"assassin": {"damage": 1.5, "kill": 1.5, "priority": 1.5, "assassinate": 2.0, "wave": 1.0},
	"healer": {"heal": 1.0, "revive": 1.0, "wave": 1.0},
	"bard": {"damage": 1.0, "status": 1.0, "support": 1.0, "wave": 1.0},
	"alchemist": {"damage": 1.0, "kill": 1.0, "status": 1.0, "wave": 1.0},
}
## Steady deeds (blows taken, healing, statuses, songs, blocks) earn at most this much XP per
## soldier per wave: a wave stalled on one weak foe can't be farmed for ever.
const STEADY_DEEDS := ["soak", "heal", "status", "support", "block"]
const STEADY_CAP := 150.0
const STATUS_AGAIN := 3.0    # the same soldier's status on the same foe earns again only after this long

## Legendary passives. "every": seconds between charges of a periodic one. Each is run by
## game/service.gd and a few hooks in warrior.gd; none replaces an upgrade path's own trick.
const LEGENDS := {
	"swordsman": {"name": "Last Stand", "desc": "Brought below 30% health: takes half damage for 5s (once every 30s)",
			"below": 0.3, "cut": 0.5, "time": 5.0, "every": 30.0},
	"pikeman": {"name": "Unbreakable Line", "desc": "Every 10s, his next thrust hits 2.2x and staggers the foe 0.6s",
			"every": 10.0, "mult": 2.2, "stun": 0.6},
	"archer": {"name": "Perfect Shot", "desc": "Every 8s, a perfect shot: 3x damage, always a critical hit",
			"every": 8.0, "mult": 3.0},
	"mage": {"name": "Arcane Mastery", "desc": "Every 10s, an enhanced spell: 1.5x damage and 60% wider",
			"every": 10.0, "mult": 1.5, "splash": 1.6},
	"frost": {"name": "Heart of Winter", "desc": "Every 9s, her next bolt freezes its target solid for 1.5s (bosses less)",
			"every": 9.0, "freeze": 1.5},
	"martial": {"name": "Perfect Form", "desc": "Dodging or blocking a blow: 25% more damage for 3s",
			"time": 3.0, "mult": 1.25},
	"assassin": {"name": "Killing Instinct", "desc": "Each kill takes 40% off his Chain, Smoke and Kunai cooldowns",
			"cut": 0.4},
	"healer": {"name": "Refuse to Fall", "desc": "An ally she revives gets a ward worth 30% of its health for 6s",
			"share": 0.3, "time": 6.0},
	"bard": {"name": "Rousing Encore", "desc": "Every 20s in battle, allies in her song fight 15% harder for 5s",
			"every": 20.0, "mult": 1.15, "time": 5.0},
	"alchemist": {"name": "Grand Reaction", "desc": "Every 10s, a grand flask: 1.5x damage and 50% wider",
			"every": 10.0, "mult": 1.5, "splash": 1.5},
}

## Accomplishments: a line in the service record the first time each happens.
const DEEDS := {
	"boss_kill": "Felled %s",
	"elite_kill": "Brought down a %s",
	"first_blood": "First kill: a %s",
	"hundred": "A hundred foes defeated",
	"revived_by": "Revived from the brink",
	"saved_ten": "Revived ten fallen comrades",
	"wall": "Held the line for ten waves",
	"legend": "Rose to Legendary",
}

## Names, by the region each kind comes from (a soldier is named as its people name them).
const NAME_REGION := {"swordsman": "ashwatch", "pikeman": "ashwatch", "archer": "greenwood", "assassin": "greenwood",
		"healer": "mercyvale", "frost": "frostmarch", "martial": "monastery", "bard": "freecities",
		"alchemist": "freecities", "mage": "spires"}
const NAMES := {
	"ashwatch": [["Aldric", "Bryn", "Cedric", "Dunstan", "Edda", "Garrick", "Hollis", "Isolde", "Jory", "Kestrel",
			"Lyle", "Maud", "Osric", "Perrin", "Rowan", "Sabine", "Tobin", "Wren", "Alys", "Brannoc", "Elric", "Gwen"],
			["Ashby", "Holt", "Marsh", "Cole", "Fenwick", "Greaves", "Harrow", "Kettle", "Lowe", "Mercer", "Oakes",
			"Penrose", "Rook", "Stone", "Tanner", "Wyatt", "Brand", "Cobb"]],
	"greenwood": [["Aelwen", "Faelar", "Ithrin", "Lirael", "Maelis", "Nimeth", "Saelith", "Thalen", "Vaelor",
			"Elowen", "Caelith", "Ilyra", "Sylvar", "Neris", "Rhovan", "Aerin", "Fenn"],
			["Leafsong", "Thornbriar", "Mossvale", "Ashbough", "Fernhollow", "Willowmere", "Oakshade", "Dawnleaf",
			"Rillwater", "Briarfoot"]],
	"mercyvale": [["Mira", "Anselm", "Celestine", "Ione", "Lucan", "Marisol", "Oriel", "Perpetua", "Seren",
			"Tobiah", "Verity", "Benedikt", "Clement", "Agathe", "Linnea"], ["Sister", "Brother"]],
	"frostmarch": [["Astrid", "Brynja", "Eira", "Hild", "Ingrid", "Kari", "Liv", "Ragna", "Sigrun", "Thyra",
			"Runa", "Solveig", "Halla", "Yrsa"], ["Frostborn", "Icemantle", "Wintervale", "Snowmere", "Rimeholt",
			"Coldwater", "Stormhollow"]],
	"monastery": [["Akio", "Haru", "Jin", "Kenji", "Mei", "Sora", "Taro", "Yumi", "Daichi", "Hoshi", "Rin",
			"Kaede", "Shun", "Nao", "Emi"], ["Ishida", "Mori", "Takeda", "Sato", "Kimura", "Ono", "Hayashi", "Ueda"]],
	"freecities": [["Benedetto", "Carlotta", "Dario", "Fiora", "Lucio", "Mirella", "Nico", "Ottavia", "Paolo",
			"Rosalind", "Tullio", "Vittoria", "Sandro", "Giada"], ["Corso", "Fenzi", "Marro", "Ravello", "Stellani",
			"Vanti", "Bruni", "Lazzaro", "Moretti"]],
	"spires": [["Aurelian", "Cassia", "Doran", "Elspeth", "Isidore", "Lysandra", "Merrin", "Octavian", "Selwyn",
			"Theodora", "Corvin", "Imogen"], ["Vane", "Quill", "Starling", "Ashgrove", "Thorncastle", "Wyndham",
			"Halloway", "Brightwater"]],
}


static func rank_of(xp: float) -> int:
	var r := 0
	for i in RANKS.size():
		if xp >= float(RANKS[i]["xp"]):
			r = i
	return r


static func is_veteran_kind(kind: String) -> bool:
	return VETERAN_KINDS.has(kind)


## A name for a soldier of `kind` (rng: a RandomNumberGenerator, so naming never moves
## the game's own random rolls).
static func make_name(kind: String, rng: RandomNumberGenerator) -> String:
	var pools: Array = NAMES.get(NAME_REGION.get(kind, "ashwatch"), NAMES["ashwatch"])
	var given: String = pools[0][rng.randi() % pools[0].size()]
	var second: String = pools[1][rng.randi() % pools[1].size()]
	if NAME_REGION.get(kind, "") == "mercyvale":
		return "%s %s" % [second, given]   # Sister Mira, Brother Anselm
	return "%s %s" % [given, second]
