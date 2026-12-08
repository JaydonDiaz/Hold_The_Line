extends "res://scripts/mission/rules.gd"
## Last Stand (spec section 19): the army you have is the army you get. The battle starts
## with a set force on the field (the mission's "allies", here the whole army); no troops
## can be hired (walls and repairs still can), gold comes in thin, and the waves only grow.
## A few reinforcements arrive every few waves, and nothing else: so every soldier counts,
## and Healers and reviving the downed count most (the downed hold on longer here). Keep the
## keep standing to the last wave to win; how many of the army are still standing then is
## how well it went.
##
## Mission data: "type": "laststand", "laststand": {"hire": [kinds still hireable] (default
##   none), "gold": share of the usual gold from kills and waves (default 0.5),
##   "down_time": the downed hold on this much longer (default 1.6),
##   "reinforce": {"every": waves, "troops": [[kind, n, tiers]...], "note"}}
## Endless: reinforcements keep coming; the score is the waves held.

const Data = preload("res://scripts/data/data.gd")

var army_start := 0
var arrived := 0
var seen_wave := 0


func _l() -> Dictionary:
	return mission.get("laststand", {})


func start() -> void:
	main.down_time *= float(_l().get("down_time", 1.6))
	army_start = army().size()
	main.events.on("troop_fell", func(_d): spoil("A soldier was lost for good"))


## The soldiers standing (or downed, and still to be saved): not walls or emplacements.
func army() -> Array:
	return main.battlefield.get_warriors().filter(func(w): return not w.is_emplacement() and not w.wall_guard and not w.summoned and w.clone_of == null and not w.is_queued_for_deletion())


## No hiring here, but for what the mission allows (and walls and repairs).
func allows(key: String) -> bool:
	if not Data.WARRIORS.has(key) or key == "barricade":
		return true
	return (_l().get("hire", []) as Array).has(key)


func lock_reason(_key: String) -> String:
	return "No one comes to be hired in a Last Stand"


func gold_share() -> float:
	return float(_l().get("gold", 0.5))


func process(_delta: float) -> void:
	if main.game_over:
		return
	if main.wave != seen_wave and main.wave_active:
		seen_wave = main.wave
		var r: Dictionary = _l().get("reinforce", {})
		var every := int(r.get("every", 0))
		if every > 0 and seen_wave > 1 and (seen_wave - 1) % every == 0:
			_reinforce(r)


## A few more make it through to the keep: out of the gate, the player's to post.
func _reinforce(r: Dictionary) -> void:
	var n := 0
	var gate := Vector2(main.FIELD_W / 2.0, main.CASTLE_Y - 30.0)
	for row in r.get("troops", []):
		for i in int(row[1]):
			var spot: Vector2 = main.paths.open_spot(main.hiring._clamp_post(gate + Vector2((n - 1.5) * 34.0, -40.0 - 30.0 * (n % 2))))
			var w = Warrior_.new()
			w.setup(row[0], Data.WARRIORS[row[0]], main, spot)
			w.spent = 0
			if row.size() > 2:
				w.tiers = (row[2] as Array).duplicate()
				w._apply_upgrades()
				w.hp = w.max_hp
			w.position = gate
			main.warrior_layer.add_child(w)
			n += 1
	arrived += n
	main.effects.sfx("horn", 1.2)
	main.hud.show_message(str(r.get("note", "%d more have fought their way through to the keep!" % n)))


func status() -> String:
	var a := army()
	var up := a.filter(func(w): return w.is_active()).size()
	var down := a.size() - up
	return "The army: %d standing%s  ·  no recruits%s" % [up, ", %d down" % down if down > 0 else "",
			"  ·  reinforcements every %d waves" % int(_l().get("reinforce", {}).get("every", 0)) if int(_l().get("reinforce", {}).get("every", 0)) > 0 else ""]


func score() -> int:
	return main.wave if endless() else army().size()


func score_text(s: int) -> String:
	return "%d waves" % s if endless() else "%d soldiers standing" % s


func summary(won: bool) -> String:
	var left := army().size()
	if won:
		return "The keep held. %d soldiers stood at the end, of %d (and %d who came later)." % [left, army_start, arrived]
	return "The keep fell on wave %d. %d soldiers were still fighting." % [main.wave, left]
