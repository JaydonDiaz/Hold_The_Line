extends RefCounted
## The battle's event bus: things that happen (a troop down, a promotion, a wall broken, a
## boss on the field...) told once, to whoever listens: battle stats, threat notices and
## achievements now; the dynamic music later. Only events, never every-frame state.
##   main.events.emit("troop_down", {"unit": w, "by": enemy})
##   main.events.on("troop_down", func(d): ...)
## Kinds in use: troop_down, troop_revived, troop_fell, promoted, legend, kill, boss_arrived,
## elite_arrived, emplacement_wrecked, wall_broken, castle_hit, objective_hit, breach,
## formation_formed, formation_broken, wave_started, wave_cleared, battle_over, hazard.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

var main
var _listeners := {}   # kind -> [Callable]
var counts := {}       # kind -> how many this battle (tests and stats read it)


func _init(m) -> void:
	main = m


func on(kind: String, f: Callable) -> void:
	if not _listeners.has(kind):
		_listeners[kind] = []
	_listeners[kind].append(f)


func emit(kind: String, data := {}) -> void:
	counts[kind] = int(counts.get(kind, 0)) + 1
	for f in _listeners.get(kind, []):
		if f.is_valid():
			f.call(data)
