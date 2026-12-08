extends RefCounted
## Regional terrain (Phase 3, expansion spec section 14): what each region's ground does,
## on top of its map (maps.gd). Run by scripts/field/terrain.gd. Each map's features are in
## FIELDS (laid out on the 640-wide field, like the maps); the numbers for each kind in K.
##
## On where main.terrain_open (setup.gd): the campaign's battles on these maps, and Classic
## played on one of them; Freeplay's Sandbox turns it on with its Battlefield choice. Classic's
## open meadow, the Tutorial and Freeplay's own waves have none.
## Frostmarch keeps its thin ice and blizzards (hazards.gd): nothing here.
##
## Every dangerous change is shown first (smouldering grass, dust and a falling shadow, a
## rumbling track, rising water, a swirling rift, a crackling patch, a cracking tower, a
## ringed landing). Anything that blocks a way is checked first: if it would leave the
## enemies (or your troops) no way through, it doesn't block.

const K := {
	# Ashwatch: dry grass burns. A burning foe, a fire spell, a Fireball or a Firebrand's
	# flask landing on it sets it alight; it spreads to the grass beside it (smouldering
	# `warn` s first), burns `burn` s and is ash after. Anyone in the flames is hurt; foes are
	# set burning. Frost puts it out (a freeze, a Frost Witch's ice). Your troops step out of it.
	"grass": {"cell": 20.0, "warn": 1.2, "burn": 6.0, "foe_dps": 10.0, "foe_burn": 2.0, "troop_dps": 7.0, "douse": 50.0},
	# A signal brazier on the ridge: click it to hurl fire into the grass it looks over (once a wave).
	"brazier": {"pick": 30.0},
	# Stonehollow: a heap of boulders blocking a way. Blasts break it (cannons, flasks, a
	# Butcher's hammer...); or click it to set charges (`cost` gold): `fuse` s, ringed, then it
	# goes up (hurting anyone near).
	"boulders": {"hp": 500.0, "cost": 60, "fuse": 3.0, "blast": 60.0, "blast_r": 70.0},
	# A loose slope: rocks come down (`warn` s of dust and a shadow first) and block the way
	# under it for `time` s (blasts clear it sooner). Only while the features in "unless" are
	# all clear, so there's always a way through.
	"rockfall": {"warn": 2.5, "time": 20.0, "damage": 40.0, "hp": 300.0},
	# Greenwood: thick undergrowth. A foe in it is hidden (found as any hidden foe is); your
	# troops in it can't be picked out by foes further than `seen` off, and strike `ambush`
	# harder from cover.
	"thicket": {"seen": 70.0, "ambush": 0.2},
	# Mercy Vale: sacred ground. Your troops in it heal `regen`/s, are healed `heal` more and
	# their downed time runs `down` as fast (getting up quicker without permadeath). Foes on
	# it defile it (`foul`/s each; undead x3, the Mourning Hand x6): at 100 it's corrupted for
	# `time` s (no blessing; troops in it lose `rot` of their health a second, and healing on
	# them is halved, a rest's mending too, so they lose ground standing there). A Healer
	# standing in it cleanses it (`cleanse`/s).
	"sacred": {"regen": 3.0, "heal": 0.3, "down": 0.5, "foul": 4.0, "time": 25.0, "rot": 0.05, "cleanse": 25.0},
	# Deepdelve: a minecart track. A cart comes down it every `every` s (the rails glow and
	# rumble `warn` s first), or when you pull its lever (`lever` s between); anyone on the rails
	# is hit and thrown aside (a boss isn't thrown).
	"track": {"warn": 1.8, "speed": 360.0, "width": 18.0, "foe": 70.0, "troop": 30.0, "push": 60.0, "stun": 0.8, "lever": 10.0, "pick": 30.0},
	# A seam of blasting powder: fire or a blast sets it off, or click it. Then `fuse` s (it
	# fizzes), a blast, and the roof comes down round it: rubble for `time` s.
	"deposit": {"fuse": 1.2, "damage": 120.0, "radius": 75.0, "rubble": 26.0, "time": 15.0, "pick": 26.0},
	# Sable Crossing: the floodgates. Pull the lever: `warn` s of rising water, then the ford is
	# flooded for `time` s (no way across but the bridges); foes caught in it are swept back
	# and hurt. `every` s before it can be opened again.
	"floodgate": {"warn": 2.0, "time": 20.0, "every": 45.0, "damage": 60.0, "push": 90.0, "pick": 30.0},
	# The Monastery: a ledge over the steps. Your troops on it hit `power` harder and take
	# `guard` less. A foe knocked back on the steps tumbles (stunned `stun` s, hurt
	# `tumble`); knocked into a chasm, it falls (a boss clambers out, hurt).
	"ledge": {"power": 0.15, "guard": 0.15, "stun": 0.8, "tumble": 15.0, "edge": 14.0},
	# The Free Cities: a drawbridge (click its winch: raised, nothing crosses; `swing` s to move,
	# shown), and a street gate (the same: shut, it's a wall).
	"drawbridge": {"swing": 2.0, "pick": 30.0},
	"gate": {"swing": 1.5, "pick": 30.0},
	# The Arcane Spires: a rift pair. It opens every `every` s (swirling `warn` s first) for
	# `open` s: a foe stepping into the first comes out of the second (bosses are too big).
	"rift": {"warn": 2.5, "open": 12.0, "radius": 22.0},
	# Unstable ground: one patch at a time crackles (`warn` s) then flares, hurting everyone on
	# it and showing anything hidden.
	"unstable": {"warn": 1.6, "every": 8.0, "damage": 25.0},
	# A surge of power across the field every `every` s (warned `warn` s ahead): for `time` s
	# your Mages and Frost Witches hit `power` harder.
	"surge": {"warn": 3.0, "time": 8.0, "power": 0.3},
	# A dead stone: no foe in it can start a spell; your Mages and Frost Witches in it hit
	# `weak` less.
	"null": {"weak": 0.3},
	# Dawnspire: a broken tower still standing. Blasts and a boss's stomp wear it; at none it
	# cracks (`warn` s, its fall marked) and comes down along its fall: everyone there hurt,
	# and rubble where it fell from then on (if that leaves a way through).
	"structure": {"hp": 400.0, "warn": 2.5, "damage": 70.0, "stomp": 220.0},
	# Corrupted ground: your troops in it hit `weak` less, lose `rot` of their health a second
	# and are healed half as much; foes in it go `haste` quicker.
	"corrupt": {"weak": 0.2, "rot": 0.04, "haste": 0.1},
	# Siege fire from beyond the walls: every `every` s a stone is ringed near your troops,
	# `warn` s before it lands.
	"barrage": {"warn": 1.6, "damage": 35.0, "radius": 40.0},
}

## Each map's features. "id" names one (for "unless" and the tests); rects are
## [x, y, w, h], points [x, y], on the 640-wide field.
const FIELDS := {
	"ashwatch_ridge": [
		{"kind": "grass", "id": "north", "rect": [40, 140, 560, 150]},
		{"kind": "grass", "id": "south_w", "rect": [90, 430, 140, 90]},
		{"kind": "grass", "id": "south_e", "rect": [410, 430, 140, 90]},
		{"kind": "brazier", "id": "brazier", "at": [325, 350], "aim": [325, 215]},
	],
	"stonehollow_quarry": [
		{"kind": "boulders", "id": "left", "rect": [150, 360, 102, 44]},
		{"kind": "rockfall", "id": "right_fall", "rect": [388, 340, 102, 40], "every": 30.0, "first": 20.0, "unless": ["left", "left_fall"]},
		{"kind": "rockfall", "id": "left_fall", "rect": [150, 300, 102, 40], "every": 34.0, "first": 36.0, "unless": ["left", "right_fall"]},
	],
	"greenwood_roads": [
		{"kind": "thicket", "id": "mid", "rect": [268, 190, 104, 120]},
		{"kind": "thicket", "id": "low_w", "rect": [110, 390, 120, 80]},
		{"kind": "thicket", "id": "low_e", "rect": [410, 390, 120, 80]},
	],
	"mercy_fields": [
		{"kind": "sacred", "id": "shrine", "at": [320, 440], "r": 100.0},
		{"kind": "sacred", "id": "west", "at": [120, 560], "r": 60.0},
		{"kind": "sacred", "id": "east", "at": [520, 560], "r": 60.0},
	],
	"deepdelve_switchbacks": [
		{"kind": "track", "id": "track", "from": [480, 322], "to": [160, 322], "every": 16.0, "first": 12.0, "lever": [462, 296]},
		{"kind": "deposit", "id": "low", "at": [262, 640]},
		{"kind": "deposit", "id": "high", "at": [420, 170]},
	],
	"sable_crossing": [
		{"kind": "floodgate", "id": "ford", "rect": [285, 344, 80, 78], "lever": [325, 486]},
	],
	"monastery_steps": [
		{"kind": "ledge", "id": "low_w", "rect": [0, 556, 216, 50]},
		{"kind": "ledge", "id": "low_e", "rect": [424, 556, 216, 50]},
		{"kind": "ledge", "id": "mid_w", "rect": [0, 424, 104, 50]},
		{"kind": "ledge", "id": "mid_e", "rect": [556, 424, 84, 50]},
	],
	"monastery_gate": [
		{"kind": "ledge", "id": "gate", "rect": [120, 344, 400, 40]},
	],
	"city_market": [
		{"kind": "drawbridge", "id": "mid", "rect": [276, 386, 88, 48], "winch": [320, 452]},
		{"kind": "gate", "id": "lane", "rect": [62, 238, 88, 22], "winch": [106, 300]},
	],
	"city_exchange": [
		{"kind": "drawbridge", "id": "mid", "rect": [286, 294, 68, 44], "winch": [320, 362]},
	],
	"spires_circle": [
		# (Floating islands: the rifts join the two upper islands to the opposite lower ones,
		# the unstable patches are on the great island, the dead stone on the middle bridge.)
		{"kind": "rift", "id": "west", "a": [128, 262], "b": [498, 556], "every": 26.0, "first": 14.0},
		{"kind": "rift", "id": "east", "a": [512, 262], "b": [142, 556], "every": 26.0, "first": 27.0},
		{"kind": "unstable", "id": "ground", "spots": [[320, 400, 45], [270, 525, 40], [370, 525, 40]], "first": 6.0},
		{"kind": "surge", "id": "surge", "every": 45.0, "first": 30.0},
		{"kind": "null", "id": "dead", "at": [320, 200], "r": 50.0},
	],
	"ds_approach": [
		{"kind": "structure", "id": "tower_w", "rect": [206, 280, 36, 56], "fall": [0, 1], "len": 80.0},
		{"kind": "structure", "id": "tower_e", "rect": [430, 380, 36, 56], "fall": [-1, 0], "len": 80.0},
		{"kind": "corrupt", "id": "scar", "at": [320, 250], "r": 60.0},
		{"kind": "corrupt", "id": "pyre", "at": [150, 560], "r": 50.0},
		{"kind": "barrage", "id": "walls", "every": 16.0, "first": 10.0},
	],
	"ds_bailey": [
		{"kind": "structure", "id": "house", "rect": [290, 290, 40, 56], "fall": [1, 0], "len": 80.0},
		{"kind": "structure", "id": "belfry", "rect": [470, 300, 36, 56], "fall": [0, 1], "len": 80.0},
		{"kind": "corrupt", "id": "well", "at": [450, 500], "r": 55.0},
		{"kind": "barrage", "id": "walls", "every": 16.0, "first": 10.0},
	],
}

## What a region's ground does, said once as a battle on it starts.
const NOTES := {
	"ashwatch_ridge": "The grass is tinder-dry: fire will spread. Frost puts it out; the brazier on the ridge sets the far field alight.",
	"stonehollow_quarry": "Boulders block the west way: blast them, or click them to set charges. The slopes shed rocks.",
	"greenwood_roads": "Thickets hide whoever is in them: troops strike from cover, and foes slip through unseen.",
	"mercy_fields": "Sacred ground heals your troops; foes standing on it defile it, and a Healer can cleanse it.",
	"deepdelve_switchbacks": "Carts run the track (pull the lever to send one), and the powder seams blow if fired.",
	"sable_crossing": "The floodgate lever floods the ford: then only the bridges cross.",
	"monastery_steps": "The ledges are high ground; foes knocked back on the steps tumble, and over the edge they fall.",
	"monastery_gate": "The ledge over the steps is high ground; foes knocked back on the steps tumble.",
	"city_market": "Winches raise the drawbridge and shut the street gate: close a way and the enemy goes round.",
	"city_exchange": "The middle drawbridge can be raised from its winch.",
	"spires_circle": "Rifts open and close, the ground flares, and power surges; nothing casts on the dead stone.",
	"ds_approach": "Broken towers can come down; corrupted ground saps your troops, and the walls loose stones.",
	"ds_bailey": "Broken buildings can come down; corrupted ground saps your troops, and the walls loose stones.",
}
