extends RefCounted
## Concealment and detection. A foe that can hide (enemy.concealed) can't be picked out by
## your troops (warrior._is_valid) until it's found, and is drawn faint till then. It's found:
##   - by a troop close by (SPOT; Assassins, and Archers with Eagle Eye, further: SPOT_KEEN)
##   - by being struck (anything that lands on it: an area blast finds it too)
##   - by striking (it commits to an attack: found while it fights)
##   - in a Beacon Tower's light (a deeper concealment needs a Piercing Light; nothing hides
##     in the Light of the Dawn)
## Found, it stays found a while (FOUND; a Piercing Light, twice as long). So it can always
## be countered without a Beacon: guard what it's after and it walks into someone.
## Part of the game controller: nothing here runs unless a concealed foe is on the field.

var main
var _tick_t := 0.0
const SPOT := 60.0          # a troop sees a hidden foe this close (gap between them)
const SPOT_KEEN := 120.0    # ...an Assassin, or an Archer with Eagle Eye (Range II)
const FOUND := 1.5          # found, a foe stays found this long after
const FAINT := 0.35         # a hidden foe is drawn this faint


func _init(m) -> void:
	main = m


## Whether foe e is hidden from your troops just now.
static func hidden(e) -> bool:
	return e.concealed and e.revealed_t <= 0.0


## Struck: found (an area blast finds it as well as a blade).
func struck(e) -> void:
	_found(e, FOUND)


func _found(e, t: float) -> void:
	var was: bool = hidden(e)
	e.revealed_t = maxf(e.revealed_t, t)
	if was:
		e.modulate.a = 1.0
		main.effects.spawn_burst(e.position, 18.0, Color(1.0, 0.95, 0.7))
		main.events.emit("foe_found", {"foe": e})


func _keen(w) -> bool:
	return w.kind == "assassin" or (w.kind == "archer" and int(w.tiers[1]) >= 2)


func tick(delta: float) -> void:
	_tick_t -= delta
	if _tick_t > 0.0:
		return
	_tick_t = 0.2
	for e in main.battlefield.get_enemies():
		if not e.concealed or e.dead:
			continue
		if e.fighting or e.last_foe_t > 0.0 or e.fuse >= 0.0:
			_found(e, FOUND)   # (committed to an attack)
		elif main.beacons.dawn_at(e.position):
			_found(e, FOUND)
		else:
			for b in main.beacons.lights_at(e.position):
				var level := 2 if int(b.tiers[0]) >= 2 else 1
				if level >= int(e.conceal_level):
					_found(e, FOUND * float(b.ext.get("reveal", 1.0)))
					break
			if hidden(e):
				for w in main.battlefield.warriors_near(e.position, SPOT_KEEN + 40.0):
					if not w.is_active() or w.is_emplacement() and w.kind != "beacon":
						continue
					var reach: float = SPOT_KEEN if _keen(w) and int(e.conceal_level) <= 1 else SPOT
					if w.position.distance_to(e.position) - w.RADIUS - e.radius <= reach:
						_found(e, FOUND)
						break
		e.modulate.a = FAINT if hidden(e) else 1.0
