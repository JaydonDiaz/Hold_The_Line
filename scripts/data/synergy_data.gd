extends RefCounted
## Crosspath synergies and inter-unit reactions, as data. Run by game/interactions.gd.
##
## A synergy is had by a troop or emplacement with two paths at Tier III (the six-upgrade
## limit makes Tier III + Tier III a build of its own, against a Tier IV + Tier II). It needs
## no extra purchase: it wakes the moment the second path reaches Tier III, and is gone if
## either path is ever below it.
##
## Each synergy:
##   kind, paths [a, b]   who has it and which two paths (path indices, troops_data.gd)
##   name, desc           as shown on the troop's card, the upgrade preview and the codex
##   on                   the moment it can go off (see TRIGGERS)
##   if                   (optional) a condition on that moment (see CONDITIONS)
##   nth                  (optional) only every nth time the moment comes
##   cd                   seconds before the same troop's synergy can go off again
##   fx                   what it does, in order (see the effect kinds in interactions.gd _run)
##
## Damage in fx is a share ("share") of a base ("of", default "attack": the troop's own hit,
## with all its buffs) or a flat number ("flat"). Nothing a synergy or reaction does can set
## off another (interactions.gd keeps a depth guard), so none can feed itself or each other.

## The moments a synergy can go off.
const TRIGGERS := {
	"hit": "its attack lands", "kill": "it kills a foe", "block": "it blocks or dodges a blow",
	"heal": "it heals an ally", "revive": "it revives an ally", "intercept": "it catches a foe charging in",
	"support": "it makes a supporting thrust", "impale": "an Impaling Strike lands", "shove": "it hooks or shoves a foe",
	"chain": "its chain lightning strikes", "lance": "its Arcane Lance strikes", "blade": "its spellblade strikes",
	"shard": "its icicle or Glacial Spear strikes", "status": "it puts a status on a foe", "smoke": "it vanishes in smoke",
	"chain_end": "a Chain Assassination ends", "opener": "its opening strike lands", "kunai": "it throws a kunai",
	"sabotage": "it sabotages a foe", "dash": "it charges", "dash_hit": "its charge lands", "offhand": "its off-hand strikes",
	"barrage": "it looses an Evasive Barrage", "rain": "its fire rain falls", "volley": "it looses a volley",
	"finisher": "its combo's last blow lands", "blink": "it Shadow Steps", "flash": "its Blinding Flash goes off",
	"aura_start": "its crimson or golden aura flares", "spell": "it casts a spell", "trap": "one of its charges goes off",
	"ward_break": "a ward it gave breaks", "rune": "a rune strikes", "smite": "its Consecration sears",
	"gem": "it finds a gem", "wall_struck": "a foe strikes it", "soak": "it takes a blow", "tick": "now and then in a wave",
	"transit": "a troop goes through it", "burst": "its bolt bursts where it stops", "repel": "its runes throw foes back", "call": "its rally signal goes up",
}

const SYNERGIES := [
	# --- Knight (swordsman): Damage, Blades, Health, Charge --------------------------------
	{"id": "bladestorm", "kind": "swordsman", "paths": [0, 1], "name": "Bladestorm",
		"desc": "Every fourth blow, his two blades and the axe's sweep become one spin: 80% to every foe around him",
		"on": "hit", "nth": 4, "cd": 0.0, "fx": [{"do": "damage", "at": "self", "radius": 46.0, "share": 0.8}]},
	{"id": "riposte", "kind": "swordsman", "paths": [0, 2], "name": "Riposte",
		"desc": "A blow blocked on his shield: his next strike within 3s hits 2x and stuns 0.5s",
		"on": "block", "cd": 2.0, "fx": [{"do": "next_hit", "mult": 2.0, "time": 3.0, "stun": 0.5}]},
	{"id": "breaker_charge", "kind": "swordsman", "paths": [0, 3], "name": "Breaker Charge",
		"desc": "His charge lands with a cleaving sweep: full damage to every foe round the one he hits",
		"on": "dash_hit", "cd": 2.0, "fx": [{"do": "damage", "at": "target", "radius": 50.0, "share": 1.0, "skip_target": true}]},
	{"id": "counterblade", "kind": "swordsman", "paths": [1, 2], "name": "Counterblade",
		"desc": "A blocked blow is answered at once: an off-hand cut at the attacker for 100%",
		"on": "block", "cd": 1.0, "fx": [{"do": "damage", "at": "attacker", "share": 1.0}]},
	{"id": "momentum_flurry", "kind": "swordsman", "paths": [1, 3], "name": "Momentum Flurry",
		"desc": "After a charge, his blades come 40% faster for 3s",
		"on": "dash", "cd": 3.0, "fx": [{"do": "boost", "who": "self", "stat": "rate", "mult": 0.6, "time": 3.0}]},
	{"id": "iron_ram", "kind": "swordsman", "paths": [2, 3], "name": "Iron Ram",
		"desc": "He charges behind his shield: a ward worth 15% of his health (3s), and the foe he hits reels 0.6s",
		"on": "dash_hit", "cd": 3.0, "fx": [{"do": "ward", "who": "self", "share": 0.15, "time": 3.0}, {"do": "status", "what": "stun", "time": 0.6}]},

	# --- Pikeman: Spearwall, Impaler, Phalanx, Hook & Shove ---------------------------------
	{"id": "run_through", "kind": "pikeman", "paths": [0, 1], "name": "Run Through",
		"desc": "A foe caught charging in is run through: the pike goes on into the foe behind it for 70%",
		"on": "intercept", "cd": 1.5, "fx": [{"do": "line", "share": 0.7, "length": 70.0, "width": 22.0}]},
	{"id": "iron_phalanx", "kind": "pikeman", "paths": [0, 2], "name": "Iron Phalanx",
		"desc": "When he catches a foe, the Pikemen beside him thrust at it too (60%), and all of them stand 10% firmer for 3s",
		"on": "intercept", "cd": 3.0, "fx": [{"do": "allies_strike", "kind": "pikeman", "radius": 90.0, "share": 0.6},
				{"do": "boost", "who": "allies", "kind": "pikeman", "radius": 90.0, "stat": "guard", "mult": 0.9, "time": 3.0}]},
	{"id": "brace_and_heave", "kind": "pikeman", "paths": [0, 3], "name": "Brace and Heave",
		"desc": "A foe caught charging in is heaved back 3 ft and slowed 30% for 1.5s (big ones barely)",
		"on": "intercept", "cd": 2.0, "fx": [{"do": "status", "what": "push", "dist": 30.0}, {"do": "status", "what": "slow", "amount": 0.3, "time": 1.5}]},
	{"id": "rending_ranks", "kind": "pikeman", "paths": [1, 2], "name": "Rending Ranks",
		"desc": "His supporting thrusts tear through the foe's guard: it takes 12% more from everyone for 3s",
		"on": "support", "cd": 0.0, "fx": [{"do": "status", "what": "corrode", "amount": 0.12, "time": 3.0}]},
	{"id": "pinning_strike", "kind": "pikeman", "paths": [1, 3], "name": "Pinning Strike",
		"desc": "An Impaling Strike pins the foe to the ground for 0.8s (big ones just slowed)",
		"on": "impale", "cd": 0.0, "fx": [{"do": "status", "what": "pin", "time": 0.8}]},
	{"id": "rank_guard", "kind": "pikeman", "paths": [2, 3], "name": "Rank Guard",
		"desc": "Shoving a foe off, he covers the ally nearest it: a ward worth 12% of its health (3s)",
		"on": "shove", "cd": 4.0, "fx": [{"do": "ward", "who": "nearest_ally", "radius": 110.0, "share": 0.12, "time": 3.0}]},

	# --- Archer: Damage, Range, Volley, Trick Shots ------------------------------------------
	{"id": "deadeye", "kind": "archer", "paths": [0, 1], "name": "Deadeye",
		"desc": "A critical arrow doesn't stop: it flies on through every foe in a line behind its mark (60%)",
		"on": "hit", "if": "crit", "cd": 0.5, "fx": [{"do": "line", "share": 0.6, "length": 140.0, "width": 18.0, "of": "ctx"}]},
	{"id": "ricochet", "kind": "archer", "paths": [0, 2], "name": "Ricochet",
		"desc": "An arrow that kills glances on to the nearest foe within 8 ft for 70%",
		"on": "kill", "if": "direct", "cd": 0.4, "fx": [{"do": "extra_shot", "share": 0.7, "reach": 80.0}]},
	{"id": "searing_rain", "kind": "archer", "paths": [0, 3], "name": "Armor-Piercing Rain",
		"desc": "Her fire rain carries piercing heads: foes under it take 20% more damage for 4s",
		"on": "rain", "cd": 0.0, "fx": [{"do": "status", "at": "spot", "radius": 75.0, "what": "corrode", "amount": 0.2, "time": 4.0}]},
	{"id": "called_shot", "kind": "archer", "paths": [1, 2], "name": "Called Shot",
		"desc": "A critical hit Marks its foe for 4s: the archers in reach go for it, for 15% more",
		"on": "hit", "if": "crit", "cd": 2.0, "fx": [{"do": "status", "what": "hunted", "amount": 0.15, "time": 4.0}]},
	{"id": "acrobats_aim", "kind": "archer", "paths": [1, 3], "name": "Acrobat's Aim",
		"desc": "An Evasive Barrage is loosed with perfect aim: every arrow of it a critical hit",
		"on": "barrage", "cd": 0.0, "fx": [{"do": "boost", "who": "self", "stat": "crit", "mult": 1.0, "time": 0.8}]},
	{"id": "flaming_volley", "kind": "archer", "paths": [2, 3], "name": "Barrage of Flames",
		"desc": "Each volley that strikes three foes or more brings her next fire rain 1.5s sooner",
		"on": "volley", "if": "three", "cd": 0.0, "fx": [{"do": "refund", "var": "rain_timer", "secs": 1.5}]},

	# --- Mage: Storm, Arcane Lance, Fire, Spellblade -----------------------------------------
	{"id": "lightning_lance", "kind": "mage", "paths": [0, 1], "name": "Lightning Lance",
		"desc": "Her lance conducts: from its mark, lightning leaps to 3 more foes for 35% of the lance",
		"on": "lance", "cd": 0.0, "fx": [{"do": "chain", "of": "lance", "share": 0.35, "jumps": 3}]},
	{"id": "plasma_storm", "kind": "mage", "paths": [0, 2], "name": "Plasma Storm",
		"desc": "Chain lightning sets everything it strikes burning (her fireballs' burn, 3s)",
		"on": "chain", "cd": 0.0, "fx": [{"do": "status", "at": "struck", "what": "burn", "of": "fireball", "time": 3.0}]},
	{"id": "stormblade", "kind": "mage", "paths": [0, 3], "name": "Stormblade",
		"desc": "Her sword strikes build a charge: every third one looses her full chain lightning from the blade, stunning 0.3s",
		"on": "blade", "nth": 3, "cd": 0.0, "fx": [{"do": "chain", "of": "chain", "share": 1.0, "jumps": 5, "stun": 0.3}]},
	{"id": "meteor_lance", "kind": "mage", "paths": [1, 2], "name": "Meteor Lance",
		"desc": "Her lance falls like a meteor: it bursts round its mark for 40% of its damage, setting them burning",
		"on": "lance", "cd": 0.0, "fx": [{"do": "damage", "at": "target", "radius": 55.0, "of": "lance", "share": 0.4, "school": "magic", "skip_target": true},
				{"do": "status", "at": "target", "radius": 55.0, "what": "burn", "of": "fireball", "time": 3.0}]},
	{"id": "focused_edge", "kind": "mage", "paths": [1, 3], "name": "Focused Edge",
		"desc": "Each sword strike brings her next lance 0.6s sooner",
		"on": "blade", "cd": 0.0, "fx": [{"do": "refund", "var": "lance_timer", "secs": 0.6}]},
	{"id": "inferno_knight", "kind": "mage", "paths": [2, 3], "name": "Inferno Knight",
		"desc": "Her sword sweeps in fire: struck foes burn, and the ground at her feet burns for 2s (12 dmg/s)",
		"on": "blade", "cd": 2.0, "fx": [{"do": "status", "at": "struck", "what": "burn", "of": "fireball", "time": 3.0},
				{"do": "zone", "at": "target", "style": "fire", "radius": 40.0, "time": 2.0, "dps": 12.0}]},

	# --- Frost Witch: Deep Cold, Blizzard, Flash Freeze, Shattercraft -----------------------
	{"id": "permafrost", "kind": "frost", "paths": [0, 1], "name": "Permafrost",
		"desc": "Her bolts leave the ground frozen for 2.5s: a patch that slows everything on it 40%",
		"on": "hit", "cd": 3.0, "fx": [{"do": "zone", "at": "target", "style": "ice", "radius": 55.0, "time": 2.5, "slow": 0.4}]},
	{"id": "cold_snap", "kind": "frost", "paths": [0, 2], "name": "Cold Snap",
		"desc": "A foe she freezes gives off a cold snap: foes round it slowed 50% for 2s",
		"on": "status", "if": "freeze", "cd": 1.5, "fx": [{"do": "status", "at": "target", "radius": 60.0, "what": "slow", "amount": 0.5, "time": 2.0}]},
	{"id": "rime_spears", "kind": "frost", "paths": [0, 3], "name": "Rime Spears",
		"desc": "Her Glacial Spears chill what they pierce: slowed 50% for 2s",
		"on": "shard", "cd": 0.0, "fx": [{"do": "status", "at": "struck", "what": "slow", "amount": 0.5, "time": 2.0}]},
	{"id": "ice_storm", "kind": "frost", "paths": [1, 2], "name": "Ice Storm",
		"desc": "Her blizzard freezes: foes in a bolt's chill have half her freeze chance to freeze for 0.8s",
		"on": "hit", "cd": 1.0, "fx": [{"do": "status", "at": "target", "radius": "slow_radius", "what": "freeze_roll", "time": 0.8, "chance": 0.5}]},
	{"id": "brittle_gale", "kind": "frost", "paths": [1, 3], "name": "Brittle Gale",
		"desc": "Her bolts' chill makes up to 3 more foes round her mark Brittle",
		"on": "hit", "cd": 2.5, "fx": [{"do": "status", "at": "target", "radius": "slow_radius", "what": "brittle", "max": 3}]},
	{"id": "glacial_burst", "kind": "frost", "paths": [2, 3], "name": "Glacial Burst",
		"desc": "A foe she has frozen dies in a burst of ice: her spear's damage to all round it",
		"on": "kill", "if": "frozen", "cd": 1.0, "fx": [{"do": "damage", "at": "target", "radius": 55.0, "of": "shard", "share": 1.0, "school": "ice"}]},

	# --- Martial Artist: Spirit, Brawling, Secret Arts, Discipline --------------------------
	{"id": "spirit_fist", "kind": "martial", "paths": [0, 1], "name": "Spirit Fist",
		"desc": "His combo's last blow bursts with ki: 60% of a spirit bolt to every foe round its mark",
		"on": "finisher", "cd": 0.0, "fx": [{"do": "damage", "at": "target", "radius": 40.0, "of": "blast", "share": 0.6, "school": "ki"}]},
	{"id": "phantom_barrage", "kind": "martial", "paths": [0, 2], "name": "Phantom Barrage",
		"desc": "Stepping out of the shadows, he looses a ring of spirit bolts: a bolt's damage to every foe round him",
		"on": "blink", "cd": 0.0, "fx": [{"do": "damage", "at": "self", "radius": 65.0, "of": "blast", "share": 1.0, "school": "ki"}]},
	{"id": "crimson_spirit", "kind": "martial", "paths": [0, 3], "name": "Crimson Spirit",
		"desc": "In his crimson or golden aura, his spirit bolts set foes burning (8 dmg/s, 3s)",
		"on": "hit", "if": "aura", "cd": 0.0, "fx": [{"do": "status", "at": "struck", "what": "burn", "dps": 8.0, "time": 3.0}]},
	{"id": "shadow_strike", "kind": "martial", "paths": [1, 2], "name": "Shadow Strike",
		"desc": "His first blow after a Shadow Step hits 1.6x and stuns 0.4s",
		"on": "blink", "cd": 0.0, "fx": [{"do": "next_hit", "mult": 1.6, "time": 2.0, "stun": 0.4}]},
	{"id": "endless_fury", "kind": "martial", "paths": [1, 3], "name": "Endless Fury",
		"desc": "Each combo finished in his aura keeps it burning 0.5s longer (up to 3s more each time it flares)",
		"on": "finisher", "if": "aura", "cd": 0.0, "fx": [{"do": "extend_aura", "secs": 0.5, "cap": 3.0}]},
	{"id": "radiant_wrath", "kind": "martial", "paths": [2, 3], "name": "Radiant Wrath",
		"desc": "His aura flares with a blinding flash: foes round him stunned 1.2s",
		"on": "aura_start", "cd": 0.0, "fx": [{"do": "status", "at": "self", "radius": 90.0, "what": "stun", "time": 1.2}]},

	# --- Assassin: Ambush, Sabotage, Stealth, Execution -------------------------------------
	{"id": "silencing_blade", "kind": "assassin", "paths": [0, 1], "name": "Silencing Blade",
		"desc": "An opening strike on a foe readying something breaks it off outright and blacks it out 2s",
		"on": "opener", "cd": 0.0, "fx": [{"do": "status", "what": "sever"}, {"do": "status", "what": "blackout", "time": 2.0}]},
	{"id": "phantom", "kind": "assassin", "paths": [0, 2], "name": "Phantom",
		"desc": "A Chain Assassination ends in smoke where it fell: foes lose him for 1.5s while he slips off",
		"on": "chain_end", "cd": 0.0, "fx": [{"do": "smoke", "at": "self", "hide": 1.5, "time": 2.0}]},
	{"id": "coup_de_grace", "kind": "assassin", "paths": [0, 3], "name": "Coup de Grace",
		"desc": "An opening strike that kills makes his Deathblow and Chain ready at once (every 10s)",
		"on": "kill", "if": "opener_kill", "cd": 10.0, "fx": [{"do": "refund", "var": "death_t", "share": 1.0}, {"do": "refund", "var": "chain_t", "share": 1.0}]},
	{"id": "vanishing_kunai", "kind": "assassin", "paths": [1, 2], "name": "Vanishing Kunai",
		"desc": "Throwing a kunai, he drops out of sight: foes lose him for 1s",
		"on": "kunai", "cd": 0.0, "fx": [{"do": "hide", "time": 1.0}]},
	{"id": "exploit_opening", "kind": "assassin", "paths": [1, 3], "name": "Exploit the Opening",
		"desc": "A foe he sabotages is left open: it takes 20% more damage for 3s",
		"on": "sabotage", "cd": 0.0, "fx": [{"do": "status", "what": "corrode", "amount": 0.2, "time": 3.0}]},
	{"id": "from_the_shadows", "kind": "assassin", "paths": [2, 3], "name": "From the Shadows",
		"desc": "Out of his smoke, his next cut within 3s is a Deathblow (1.75x), whatever the foe's health",
		"on": "smoke", "cd": 0.0, "fx": [{"do": "next_hit", "mult": 1.75, "time": 3.0, "stun": 0.0}]},

	# --- Healer: Mending, Radiance, Renewal, Divine Retribution ------------------------------
	{"id": "overflowing_grace", "kind": "healer", "paths": [0, 1], "name": "Overflowing Grace",
		"desc": "Healing past full health isn't lost: it becomes a ward (up to 10% of the ally's health, 4s; once in 3s)",
		"on": "heal", "if": "overheal", "cd": 3.0, "fx": [{"do": "ward", "who": "target", "of": "over", "cap": 0.1, "time": 4.0}]},
	{"id": "rekindled", "kind": "healer", "paths": [0, 2], "name": "Rekindled",
		"desc": "Allies she revives come back regenerating 4% of their health a second for 5s",
		"on": "revive", "cd": 0.0, "fx": [{"do": "regen", "who": "target", "share": 0.04, "time": 5.0}]},
	{"id": "smiting_grace", "kind": "healer", "paths": [0, 3], "name": "Smiting Grace",
		"desc": "Her heals smite the foe nearest the one healed: holy damage worth half the heal",
		"on": "heal", "cd": 1.0, "fx": [{"do": "damage", "at": "nearest_foe", "reach": 120.0, "of": "amount", "share": 0.5, "school": "magic"}]},
	{"id": "radiant_rebirth", "kind": "healer", "paths": [1, 2], "name": "Radiant Rebirth",
		"desc": "A revive sends out a wave of light: allies round the one revived heal 20% of their health",
		"on": "revive", "cd": 0.0, "fx": [{"do": "heal", "who": "allies", "at": "target", "radius": 100.0, "share": 0.2}]},
	{"id": "aegis_of_light", "kind": "healer", "paths": [1, 3], "name": "Aegis of Light",
		"desc": "Every 8s, her area heal leaves a small ward on each ally it reaches (8% of their health, 4s)",
		"on": "heal", "cd": 8.0, "fx": [{"do": "ward", "who": "allies", "at": "target", "radius": "heal_area", "share": 0.08, "time": 4.0}]},
	{"id": "angels_embrace", "kind": "healer", "paths": [2, 3], "name": "Angel's Embrace",
		"desc": "Revived allies rise under a ward worth 35% of their health (5s), and holy light bursts round them: 15 dmg",
		"on": "revive", "cd": 0.0, "fx": [{"do": "ward", "who": "target", "share": 0.35, "time": 5.0},
				{"do": "damage", "at": "target", "radius": 55.0, "flat": 15.0, "school": "magic"}]},

	# --- Bard: Inspire, Discord, Spellsong, Bewitch ------------------------------------------
	{"id": "crescendo", "kind": "bard", "paths": [0, 1], "name": "Crescendo",
		"desc": "Every 6 foes slain within her song, it swells: allies in it fight 20% harder for 4s",
		"on": "song_kill", "nth": 6, "cd": 4.0, "fx": [{"do": "boost", "who": "allies", "at": "self", "radius": "song", "stat": "damage", "mult": 1.2, "time": 4.0}]},
	{"id": "verdant_anthem", "kind": "bard", "paths": [0, 2], "name": "Verdant Anthem",
		"desc": "Each spell she casts lifts her allies: those in her song heal 4% of their health",
		"on": "spell", "cd": 0.0, "fx": [{"do": "heal", "who": "allies", "at": "self", "radius": "song", "share": 0.04}]},
	{"id": "enthralling_chorus", "kind": "bard", "paths": [0, 3], "name": "Enthralling Chorus",
		"desc": "Her Confusion stirs her allies: those in her song attack 20% faster for 4s",
		"on": "spell", "if": "confuse", "cd": 0.0, "fx": [{"do": "boost", "who": "allies", "at": "self", "radius": "song", "stat": "rate", "mult": 0.8, "time": 4.0}]},
	{"id": "discordant_thicket", "kind": "bard", "paths": [1, 2], "name": "Discordant Thicket",
		"desc": "Her plants, vines and tornado carry her Discord to all they catch, for 4s",
		"on": "spell", "if": "nature", "cd": 0.0, "fx": [{"do": "status", "at": "spot", "radius": "spell", "what": "discord", "time": 4.0}]},
	{"id": "maddening_dirge", "kind": "bard", "paths": [1, 3], "name": "Maddening Dirge",
		"desc": "Her Confusion holds 1.5s longer on foes under her Discord",
		"on": "spell", "if": "confuse", "cd": 0.0, "fx": [{"do": "status", "at": "spot", "radius": "spell", "what": "confuse_more", "time": 1.5}]},
	{"id": "wildsong", "kind": "bard", "paths": [2, 3], "name": "Wildsong",
		"desc": "Foes caught in her vines, plants or tornado are bewitched too: confused 1.5s",
		"on": "spell", "if": "nature", "cd": 5.0, "fx": [{"do": "status", "at": "spot", "radius": "spell", "what": "confuse", "time": 1.5}]},

	# --- Alchemist: Toxins, Acids, Volatiles, Trapcraft --------------------------------------
	{"id": "caustic_fumes", "kind": "alchemist", "paths": [0, 1], "name": "Caustic Fumes",
		"desc": "Her toxic clouds carry acid: foes in them are corroded as if splashed",
		"on": "hit", "cd": 2.0, "fx": [{"do": "status", "at": "spot", "radius": "cloud", "what": "corrode", "of": "corrode"}]},
	{"id": "plaguebringer", "kind": "alchemist", "paths": [0, 2], "name": "Plaguebringer",
		"desc": "Foes her flasks kill burst in a plume of poison: two stacks on everything round them",
		"on": "kill", "if": "direct", "cd": 0.5, "fx": [{"do": "status", "at": "target", "radius": 60.0, "what": "poison", "stacks": 2}]},
	{"id": "gas_mines", "kind": "alchemist", "paths": [0, 3], "name": "Gas Mines",
		"desc": "Her charges go off in a toxic cloud that lingers 3s",
		"on": "trap", "cd": 0.0, "fx": [{"do": "zone", "at": "spot", "style": "toxic", "radius": 55.0, "time": 3.0, "poison": true}]},
	{"id": "acid_burst", "kind": "alchemist", "paths": [1, 2], "name": "Acid Burst",
		"desc": "Foes her flasks kill spatter acid: everything round them corroded for 4s",
		"on": "kill", "if": "direct", "cd": 0.5, "fx": [{"do": "status", "at": "target", "radius": 60.0, "what": "corrode", "of": "corrode"}]},
	{"id": "dissolving_snare", "kind": "alchemist", "paths": [1, 3], "name": "Dissolving Snare",
		"desc": "Her charges melt what they catch: 3% of its most health (bosses 1%)",
		"on": "trap", "cd": 0.0, "fx": [{"do": "melt", "at": "spot", "radius": 60.0, "share": 0.03}]},
	{"id": "sympathetic_detonation", "kind": "alchemist", "paths": [2, 3], "name": "Sympathetic Detonation",
		"desc": "A charge going off sets off her other charges within 12 ft",
		"on": "trap", "cd": 0.0, "fx": [{"do": "detonate", "radius": 120.0}]},

	# --- Emplacements ---------------------------------------------------------------------
	{"id": "earthshaker", "kind": "cannon", "paths": [0, 1], "name": "Earthshaker",
		"desc": "A shell that lands among 4 foes or more knocks them all down: stunned 0.5s",
		"on": "hit", "if": "four", "cd": 4.0, "fx": [{"do": "status", "at": "struck", "what": "stun", "time": 0.5}]},
	{"id": "siege_inferno", "kind": "cannon", "paths": [0, 3], "name": "Siege Inferno",
		"desc": "Burning foes its shells kill leave a patch of fire behind (2s, 15 dmg/s)",
		"on": "kill", "if": "burning", "cd": 1.0, "fx": [{"do": "zone", "at": "target", "style": "fire", "radius": 34.0, "time": 2.0, "dps": 15.0}]},
	{"id": "rolling_barrage", "kind": "cannon", "paths": [2, 3], "name": "Rolling Barrage",
		"desc": "Every fourth reload, a second incendiary shell at another crowd (60%)",
		"on": "hit", "nth": 4, "cd": 0.0, "fx": [{"do": "extra_shot", "share": 0.6, "reach": 9999.0}]},
	{"id": "harpoon", "kind": "ballista", "paths": [0, 2], "name": "Harpoon",
		"desc": "Every third bolt drags its first foe 4 ft back up the field, slowed 40% for 2s",
		"on": "hit", "nth": 3, "cd": 0.0, "fx": [{"do": "status", "what": "push_back", "dist": 40.0}, {"do": "status", "what": "slow", "amount": 0.4, "time": 2.0}]},
	{"id": "skyburst", "kind": "ballista", "paths": [1, 3], "name": "Skyburst",
		"desc": "A bolt that strikes a flyer bursts in the air: 60% to every flyer near it",
		"on": "hit", "if": "flyer", "cd": 0.5, "fx": [{"do": "damage", "at": "target", "radius": 70.0, "share": 0.6, "flyers": true, "skip_target": true}]},
	{"id": "shrapnel_bolts", "kind": "ballista", "paths": [2, 3], "name": "Shrapnel Bolts",
		"desc": "Its bursts scatter shrapnel: foes caught bleed 6 dmg/s for 3s",
		"on": "burst", "cd": 0.0, "fx": [{"do": "status", "at": "spot", "radius": 60.0, "what": "burn", "dps": 6.0, "time": 3.0}]},
	{"id": "refracted_storm", "kind": "obelisk", "paths": [0, 1], "name": "Refracted Storm",
		"desc": "Foes its lightning strikes are lit up for its prism: 20% more damage taken for 3s",
		"on": "rune", "if": "storm", "cd": 0.0, "fx": [{"do": "status", "at": "struck", "what": "corrode", "amount": 0.2, "time": 3.0}]},
	{"id": "solar_focus", "kind": "obelisk", "paths": [1, 2], "name": "Solar Focus",
		"desc": "Its prism rays set what they burn through alight, like its glyphs",
		"on": "rune", "if": "ray", "cd": 0.0, "fx": [{"do": "status", "at": "struck", "what": "burn", "of": "glyph", "time": 3.0}]},
	{"id": "rift_pyre", "kind": "obelisk", "paths": [2, 3], "name": "Rift Pyre",
		"desc": "Foes its rift throws back land in a fire glyph (3s)",
		"on": "rune", "if": "rift", "cd": 0.0, "fx": [{"do": "zone", "at": "struck", "style": "fire", "radius": 45.0, "time": 3.0, "of": "glyph"}]},
	{"id": "triage", "kind": "medbay", "paths": [0, 2], "name": "Triage",
		"desc": "A revive at the bay steadies everyone in its radius: 10% of their health back",
		"on": "revive", "cd": 6.0, "fx": [{"do": "heal", "who": "allies", "at": "self", "radius": "range", "share": 0.1}]},
	{"id": "holy_ground", "kind": "medbay", "paths": [1, 3], "name": "Holy Ground",
		"desc": "Every 6s its Consecration wards the allies in its radius too (6% of their health, 3s)",
		"on": "smite", "cd": 6.0, "fx": [{"do": "ward", "who": "allies", "at": "self", "radius": "range", "share": 0.06, "time": 3.0}]},
	{"id": "martyrs_rest", "kind": "medbay", "paths": [2, 3], "name": "Martyr's Rest",
		"desc": "Foes its Consecration kills give up their strength: allies in its radius heal 3% each time",
		"on": "kill", "cd": 0.3, "fx": [{"do": "heal", "who": "allies", "at": "self", "radius": "range", "share": 0.03}]},
	{"id": "rally_cry", "kind": "statue", "paths": [1, 3], "name": "Rally Cry",
		"desc": "Every 15s in a wave, the allies in its radius surge: 15% faster moves and attacks for 5s",
		"on": "tick", "cd": 15.0, "fx": [{"do": "boost", "who": "posted", "stat": "rate", "mult": 0.87, "time": 5.0}, {"do": "boost", "who": "posted", "stat": "speed", "mult": 1.15, "time": 5.0}]},
	{"id": "last_bastion", "kind": "statue", "paths": [0, 2], "name": "Last Bastion",
		"desc": "An ally in its radius brought below 30% health is warded (15% of its health, 3s; each once in 20s)",
		"on": "tick", "cd": 0.5, "fx": [{"do": "ward", "who": "posted_low", "share": 0.15, "time": 3.0, "again": 20.0}]},
	{"id": "shock_wire", "kind": "barricade", "paths": [0, 3], "name": "Shock Wire",
		"desc": "Charged barbs: a foe striking the wall is stunned 0.4s (each once in 3s)",
		"on": "wall_struck", "cd": 0.0, "fx": [{"do": "status", "what": "stun", "time": 0.4, "again": 3.0}]},
	{"id": "bulwark_crew", "kind": "barricade", "paths": [1, 2], "name": "Bulwark Crew",
		"desc": "Struck below half health, the crew shores it up: a ward worth 20% of its health (once in 15s)",
		"on": "soak", "if": "half", "cd": 15.0, "fx": [{"do": "ward", "who": "self", "share": 0.2, "time": 6.0}]},
	{"id": "keeps_endurance", "kind": "tower", "paths": [0, 3], "name": "Keep's Endurance",
		"desc": "Brought below 30% health, the masons work three times as hard for 5s (once in 20s)",
		"on": "soak", "if": "low", "cd": 20.0, "fx": [{"do": "boost", "who": "self", "stat": "repair", "mult": 3.0, "time": 5.0}]},
	{"id": "gem_rush", "kind": "mine", "paths": [1, 3], "name": "Gem Rush",
		"desc": "A gem found sends the miners back down: one more haul this wave",
		"on": "gem", "cd": 0.0, "fx": [{"do": "extra_haul"}]},
	{"id": "guiding_light", "kind": "beacon", "paths": [0, 2], "name": "Guiding Light",
		"desc": "Troops posted in its radius hit the foes it Marks 10% harder",
		"on": "passive", "cd": 0.0, "fx": []},
	{"id": "searing_light", "kind": "beacon", "paths": [0, 3], "name": "Searing Light",
		"desc": "Its light burns the hidden: foes it finds take 6 holy dmg/s while in it",
		"on": "passive", "cd": 0.0, "fx": []},
	{"id": "vigil_flame", "kind": "beacon", "paths": [2, 3], "name": "Vigil Flame",
		"desc": "Its rally signal wards the troops it lifts (10% of their health, 4s)",
		"on": "call", "cd": 0.0, "fx": [{"do": "ward", "who": "posted", "share": 0.1, "time": 4.0}]},
	{"id": "field_ambulance", "kind": "gateway", "paths": [0, 2], "name": "Field Ambulance",
		"desc": "Troops sent through under 35% health are mended 15% more (still once in 30s)",
		"on": "passive", "cd": 0.0, "fx": []},
	{"id": "warding_rift", "kind": "gateway", "paths": [2, 3], "name": "Warding Rift",
		"desc": "Each time its runes throw foes back, allies near it are warded (8% of their health, 3s)",
		"on": "repel", "cd": 0.0, "fx": [{"do": "ward", "who": "allies", "at": "self", "radius": "range", "share": 0.08, "time": 3.0}]},
	{"id": "anchored_rift", "kind": "gateway", "paths": [1, 3], "name": "Anchored Rift",
		"desc": "Anchored runes move even the big ones (not bosses) the full distance",
		"on": "passive", "cd": 0.0, "fx": []},
]

## Inter-unit reactions: what two kinds of troop (or a troop and an effect) do together.
## Each is worked out where it happens (interactions.gd); this is its name, its rule, the
## numbers, and who it needs. "again": seconds before the same foe reacts again.
const REACTIONS := {
	"shatter_shot": {"name": "Shatter Shot", "needs": ["frost", "cannon"],
		"desc": "An explosion on a frozen foe shatters the ice: 40% more damage, and shards hit foes round it for 30% (Shattercraft's own shatter still counts)",
		"mult": 1.4, "shards": 0.3, "radius": 55.0, "again": 3.0},
	"sword_and_pike": {"name": "Held at Swordpoint", "needs": ["swordsman", "pikeman"],
		"desc": "A foe locked in a fight with a Knight takes 25% more from Pikemen's thrusts",
		"mult": 1.25},
	"easy_prey": {"name": "Easy Prey", "needs": ["assassin", "bard"],
		"desc": "A bewitched (confused) foe is always unwary to an Assassin, and his cuts on it hit 30% harder",
		"mult": 1.3},
	"ignition": {"name": "Ignition", "needs": ["mage", "alchemist"],
		"desc": "Fire on a poisoned foe ignites the poison: a burst of flame (4x the poison's dps per stack) round it; the poison is spent",
		"per_stack": 4.0, "radius": 60.0, "again": 4.0},
	"steady_discipline": {"name": "Steady Discipline", "needs": ["healer", "martial"],
		"desc": "Healing a Martial Artist in his crimson or golden aura keeps it burning 0.4s longer (up to 2s an aura)",
		"secs": 0.4, "cap": 2.0},
	"pinned_targets": {"name": "Pinned Targets", "needs": ["ballista", "pikeman"],
		"desc": "Ballista bolts hit foes a Pikeman has just caught or pinned 40% harder",
		"mult": 1.4, "window": 1.5},
	"polar_magnetism": {"name": "Polar Magnetism", "needs": ["frost", "mage"],
		"desc": "Slowed foes are dragged 50% further by a Storm mage's magnetizing blasts, and her chain lightning hits them 20% harder",
		"pull": 1.5, "mult": 1.2},
	"marked_prey": {"name": "Marked Prey", "needs": ["assassin", "archer"],
		"desc": "A foe an Assassin strikes from hiding or sabotages is Marked for 4s: Archers go for it, for 20% more",
		"amount": 0.2, "time": 4.0},
	"thermal_shock": {"name": "Thermal Shock", "needs": ["frost", "fire"],
		"desc": "Freezing a burning foe cracks it: 25 dmg plus 3x its burn, and the fire goes out",
		"flat": 25.0, "per_dps": 3.0, "again": 5.0},
	"sitting_ducks": {"name": "Sitting Ducks", "needs": ["bard", "cannon"],
		"desc": "Foes held in a Bard's vines take 20% more from explosions and flasks",
		"mult": 1.2},
}


## The synergy `kind` has with these tiers ({} if none). Two Tier III paths (six upgrades)
## can only be one pair, so a unit has at most one.
static func for_unit(kind: String, tiers: Array) -> Dictionary:
	for s in SYNERGIES:
		if s["kind"] != kind:
			continue
		var p: Array = s["paths"]
		if p[0] < tiers.size() and p[1] < tiers.size() and int(tiers[p[0]]) >= 3 and int(tiers[p[1]]) >= 3:
			return s
	return {}


## The synergy a kind would get from paths a and b at Tier III ({} if that pair has none).
static func for_pair(kind: String, a: int, b: int) -> Dictionary:
	for s in SYNERGIES:
		if s["kind"] == kind and ((s["paths"][0] == a and s["paths"][1] == b) or (s["paths"][0] == b and s["paths"][1] == a)):
			return s
	return {}


static func by_id(id: String) -> Dictionary:
	for s in SYNERGIES:
		if s["id"] == id:
			return s
	return {}


static func of_kind(kind: String) -> Array:
	return SYNERGIES.filter(func(s): return s["kind"] == kind)
