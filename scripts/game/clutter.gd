extends RefCounted
## How busy the battlefield looks (Phase 7): the player's settings for effects and combat
## text, kept in user://settings.cfg beside the volumes (never in a save). effects.gd asks
## here before it makes each flash, burst or floating word.
##   fx    2 Full (as made), 1 Reduced (small bursts and sparkles thinned once the field is
##         busy, fewer falling bodies), 0 Minimal (only the big effects: attacks' beams and
##         bolts, large blasts, a boss's)
##   text  2 All, 1 Key only (no numbers: gold, damage, healing; names of what happened kept:
##         promotions, synergies, formations, abilities), 0 Off (no floating words; the
##         notices and messages in the panel stay)

const SECTION := "display"
const FX_NAMES := ["Minimal", "Reduced", "Full"]
const TEXT_NAMES := ["Off", "Key only", "All"]
const BUSY := 40            # Reduced: effects on the field before the small ones are thinned
const SMALL := 30.0         # a burst smaller than this is a small one
static var path := "user://settings.cfg"
static var fx := 2
static var text := 2


## The saved choice (a test keeps the defaults: everything shown).
static func load_choice() -> void:
	fx = 2
	text = 2
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK:
		return
	fx = clampi(int(cfg.get_value(SECTION, "effects", 2)), 0, 2)
	text = clampi(int(cfg.get_value(SECTION, "text", 2)), 0, 2)


static func set_levels(new_fx: int, new_text: int) -> void:
	fx = clampi(new_fx, 0, 2)
	text = clampi(new_text, 0, 2)
	if path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(path)   # (keeps the volumes and the Wardrobe)
	cfg.set_value(SECTION, "effects", fx)
	cfg.set_value(SECTION, "text", text)
	cfg.save(path)


## A floating word that's only a number (gold, damage, health, "+12%"): the first to go.
static func minor_text(t: String) -> bool:
	if t.length() <= 2:
		return true
	var c := t[0]
	if c == "+" or c == "-" or c == "x" and t.length() > 1 and t[1].is_valid_int():
		return true
	return c.is_valid_int()


## Whether floating word `t` is shown.
static func show_text(t: String) -> bool:
	return text == 2 or (text == 1 and not minor_text(t))


## Whether a burst (flash...) of `radius` is shown with `busy` effects already on the field.
static func show_burst(radius: float, busy: int) -> bool:
	if fx == 2 or radius >= SMALL:
		return true
	return fx == 1 and busy < BUSY


## The most falling bodies at once.
static func corpse_cap() -> int:
	return [8, 20, 40][fx]
