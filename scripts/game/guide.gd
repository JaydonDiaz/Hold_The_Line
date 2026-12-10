extends RefCounted
## The field guide (Phase 7): the expansion's mechanics introduced as they first come up in
## a real battle, not all at once. The first time something happens (a soldier promoted, a
## formation held, a synergy waking...), a short card says what it was, with a button to its
## page in the Codex. Each card shows once for this player (kept in user://settings.cfg beside
## the volumes, never in a save), at most one a wave and never in the first wave of a battle,
## so the opening mission stays the basics. Never in the Tutorial (it teaches the basics its
## own way) or in a test run (Wardrobe.for_player).
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const SECTION := "guide"
static var path := "user://settings.cfg"

## event -> [card title, what it was, the Codex section to read more in]
const TIPS := {
	"promoted": ["A soldier promoted", "Each soldier earns rank of their own by doing their job: a little more health and damage each rank, and at Legendary a passive of their own. Kept when downed and revived, lost if they fall for good.", "Veterancy and service records"],
	"legend": ["A Legendary passive", "A Legendary soldier's passive just went off: each of the ten troops has its own, shown with a golden flash.", "Veterancy and service records"],
	"formation_formed": ["Formation held", "A formation gives its bonus only while it's held: its members in their places, with the make-up it needs. Scatter it or thin it out and it breaks.", "Formations"],
	"synergy": ["A crosspath synergy", "Two of a unit's paths at Tier III wake a synergy for that pair, at no cost: it just went off.", "Crosspath synergies"],
	"reaction": ["Troops working together", "Different troops and their effects react together (fire on a frozen foe, a song behind a charge...) whatever their upgrades.", "Inter-unit reactions"],
	"elite_arrived": ["An elite foe", "A foe with a trait: a ring of its colour at its feet and a glyph over its head. Hover it to read what it does.", "Elite foes"],
	"foe_found": ["A hidden foe", "Some foes hide: drawn faint, your troops can't pick them out until they're found, by a troop close by, by being struck, or in a Beacon Tower's light.", "Concealment and detection"],
	"gateway_link": ["Gateways linked", "Two Runic Gateways link. Give troops the Gateway stance (More orders) to send them across, out of the fight.", "Runic Gateway"],
	"reinforcement": ["An ally answers", "Each people in the Line can be called on once or twice a battle, from the bar under the castle's abilities.", "Faction reinforcements"],
	"champion": ["A champion on the field", "A named leader, with an aura and an ability of their own. Downed, they're carried back, never lost.", "Champions"],
	"relic": ["A relic at work", "A relic you carry just went off. Each changes how a battle plays.", "Relics"],
	"hazard": ["The ground itself", "Each region's ground plays its own way: everything dangerous is shown before it happens.", "Regional terrain"],
}
const LIFE := 14.0   # seconds a card stays up

static var seen := {}   # tip -> true, for this player
var main
var enabled := false
var shown_wave := -1    # the wave a card was last shown in
var card = null         # the card on screen (hud.gd builds it)
var last := ""          # the tip shown last (tests read it)


func _init(m) -> void:
	main = m
	for kind in TIPS:
		main.events.on(kind, func(_d): _heard(kind))


## Switched on for a player's battle (not the Tutorial, not a test).
func start(on: bool) -> void:
	enabled = on
	if on:
		load_seen()


static func load_seen() -> void:
	seen.clear()
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK:
		return
	for k in cfg.get_value(SECTION, "seen", []):
		seen[str(k)] = true


static func _save_seen() -> void:
	if path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(path)   # (keeps the volumes and the rest)
	cfg.set_value(SECTION, "seen", seen.keys())
	cfg.save(path)


## Forgets every card seen, so they show again (Settings).
static func reset() -> void:
	seen.clear()
	_save_seen()


func _heard(kind: String) -> void:
	if not enabled or main.game_over or not main.started or main.tutorial or seen.has(kind):
		return
	if main.wave <= 1 or shown_wave == main.wave:
		return   # (not in the first wave, one a wave)
	if main.hud == null or main.hud.story != null:
		return
	seen[kind] = true
	_save_seen()
	shown_wave = main.wave
	last = kind
	var t: Array = TIPS[kind]
	card = main.hud.show_guide(t[0], t[1], t[2], LIFE)
