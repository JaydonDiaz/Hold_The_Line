extends RefCounted
## Freeplay's controls, the end of a battle (summary, records), playing again and the game speed.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

const Main = preload("res://scripts/main.gd")
const Data = preload("res://scripts/data/data.gd")
const Maps = preload("res://scripts/campaign/maps.gd")
const Share = preload("res://scripts/ui/share.gd")

var main: Main

const FREEPLAY_MAX_LEVEL := 40
var freeplay_level := 1  # wave level used for freeplay spawns
var run_survived := 0     # the waves survived, as the battle ended
var paused := false       # tactical pause: the battle stands still; orders, selection and planning go on


func _init(m: Main) -> void:
	main = m


# --- Freeplay ------------------------------------------------------------

func change_freeplay_level(step: int) -> void:
	freeplay_level = clampi(freeplay_level + step, 1, FREEPLAY_MAX_LEVEL)


## Queues the selected wave on top of whatever is already coming.
func spawn_freeplay_wave() -> void:
	if not main.started or main.game_over:
		return
	if main.dragging != null:
		main.groups._end_drag()
	main.spawn_queue.append_array(main.waves._banded(main.waves._build_wave(freeplay_level), freeplay_level))
	main.spawn_interval = maxf(0.35, 0.9 - freeplay_level * 0.03)
	main.hud.show_message("Wave %d incoming" % freeplay_level)


func spawn_single(kind: String) -> void:
	if main.dragging != null:
		main.groups._end_drag()
	main.waves._spawn_enemy(kind, freeplay_level)


func clear_enemies() -> void:
	main.spawn_queue.clear()
	main.bands.clear()
	main.band_due.clear()
	for e in main.battlefield.get_enemies():
		e.dead = true
		e.queue_free()


func _finish(won: bool) -> void:
	if won and main.challenge != null and not main.challenge.met():
		won = false   # (United We Stand: a win needs every faction fielded)
	if paused:
		set_paused(false)
	main.music.finish(won)   # (the music fades; the region's victory or defeat cadence)
	run_survived = main.wave if won else main.waves.waves_survived()   # (counted while the wave being fought is still on)
	main.game_over = true
	main.victory = won
	main.wave_active = false
	Engine.time_scale = 1.0
	main.formation_ctl._cancel()
	main.enemy_layer.process_mode = Node.PROCESS_MODE_DISABLED
	main.warrior_layer.process_mode = Node.PROCESS_MODE_DISABLED
	main.wall_layer.process_mode = Node.PROCESS_MODE_DISABLED
	var survived := run_survived
	main.service.on_battle_over(won)
	main.alliance.on_battle_over(won)   # (the champion's record, the Hall of Remembrance: saved with the battle)
	main.events.emit("battle_over", {"won": won})
	if won:
		main.contracts.on_win()
	if main.campaign:
		var flawless: bool = won and main.rules.flawless()
		if flawless:
			for k in main.battle_xp:
				main.battle_xp[k] *= 1.0 + Campaign.CD.FLAWLESS_BONUS   # perfect play: more learned
		Campaign.finish_mission(won, main.missions._mission_flags() if won else [], main.rules.xp_gains(won, main.battle_xp))
		var note := ""
		if won:
			note = ("Flawless! Every unit learns %d%% more." % roundi(Campaign.CD.FLAWLESS_BONUS * 100.0)) if flawless else \
					"Not flawless (%s): a perfect win trains every unit %d%% more." % [main.rules.flaw.to_lower(), roundi(Campaign.CD.FLAWLESS_BONUS * 100.0)]
		main.hud.flawless_note = [note, flawless]
		main.hud.show_campaign_end(won, main.mission, survived, _summary(won))
		main.hud.army.add_report_button(main, won)
		return
	if main.battle_id != "":
		_finish_battle_mode(won)
		return
	var previous := _save_record(survived)
	var where: String = Maps.get_map(main.map_id).get("name", "") if main.map_id != "" else ""
	main.hud.show_end(won, survived, previous, main.endless, "Your army is gone" if main.routed else "",
			Share.run_text("Classic" + (", " + where if where != "" else ""), Data.DIFFICULTIES[main.difficulty]["name"], survived, survived > previous) if main.waves.survival() and survived > 0 else "")
	main.hud.army.add_report_button(main, won)


## How the battle went, for the end screen.
func _summary(won: bool) -> String:
	if main.routed:
		return "Every troop was lost, with no gold left to raise more."
	if main.challenge != null:
		return main.challenge.summary(won)
	return main.rules.summary(won)


## A survival run's waves, kept if they beat its best.
func _keep_survival_record(survived: int) -> void:
	if main.battle_id == "":
		_save_record(survived)
		return
	if main.records_path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(main.records_path)
	var key := "%s@%s" % [main.battle_id, main.difficulty]
	if survived > int(cfg.get_value("survive", key, 0)):
		cfg.set_value("survive", key, survived)
		cfg.save(main.records_path)


## A Battle Modes scenario over: how long it lasted, its best (waves survived, kept per
## scenario and difficulty), and the way to play it again.
func _finish_battle_mode(won: bool) -> void:
	if main.expedition != null:
		_finish_expedition_battle(won)
		return
	var survived := run_survived
	var best := main.waves._best_record() if main.records_path != "" else main.best_before
	var record := ""
	if main.challenge != null:
		record = main.challenge.finish(won)   # (its medal, kept with its record)
	else:
		_keep_survival_record(survived)
		record = "New best!" if survived > best else "Best: %d waves" % best
	main.hud.show_battle_end(won, main.mission["name"], _summary(won), record, "battle:%s:%s" % [main.battle_id, main.difficulty], survived, "Play again",
			main.challenge.share_text(won) if main.challenge != null else (Share.run_text(main.mission["name"], Data.DIFFICULTIES[main.difficulty]["name"], survived, survived > best) if survived > 0 else ""))
	main.hud.army.add_report_button(main, won)


## An Expedition's battle over: the army, gold and spoils back to the Expedition, and on to
## the road (or its summary, if this was the end of it).
func _finish_expedition_battle(won: bool) -> void:
	var out: Dictionary = main.expedition.after_battle(main, won)
	var bits := []
	if won:
		bits.append("+%d gold" % out["reward"])
		if out["salvage"] > 0:
			bits.append("+%d salvage" % out["salvage"])
		if out["relic"]:
			bits.append("a relic to choose")
	if not out["lost"].is_empty():
		bits.append("%d lost for good" % out["lost"].size())
	var over: String = main.expedition.run["over"]
	var line := ", ".join(bits)
	if over == "won":
		line = "The expedition is won! " + line
	elif over == "lost":
		line = "The expedition ends here."
	main.hud.show_battle_end(won, main.mission["name"], _summary(won), line, "expedition", -1, "Continue" if over == "" else "Summary")
	main.hud.army.add_report_button(main, won)


## Plays a Battle Modes scenario again from the start (the scene reloads, as for any game).
func play_again(key: String) -> void:
	Campaign.screen = key
	_restart()


## Records the waves survived if it beats this mode's best; returns the best from before.
func _save_record(survived: int) -> int:
	if main.records_path == "" or main.tutorial:
		return 0
	var cfg := ConfigFile.new()
	cfg.load(main.records_path)
	var key := main.difficulty + ("@" + main.map_id if main.map_id != "" else "")   # each battlefield keeps its own best
	var previous: int = cfg.get_value("best", key, 0)
	if survived > previous:
		cfg.set_value("best", key, survived)
		cfg.save(main.records_path)
	return previous


func _restart() -> void:
	Engine.time_scale = 1.0
	main.get_tree().reload_current_scene()


## Tactical pause (P, or its button): everything on the field stands still (troops, enemies,
## shots, the waves' clock); the player can still select, give orders, set formations and
## look things over. What was ordered happens once it's unpaused.
func toggle_pause() -> void:
	if main.game_over or not main.started:
		return
	set_paused(not paused)


func set_paused(on: bool) -> void:
	paused = on
	var mode := Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	for n in [main.warrior_layer, main.enemy_layer, main.wall_layer, main.fx_layer, main.corpse_layer, main.objective_layer,
			main.roof_layer, main.camp, main.hazards, main.castle]:
		if n != null and is_instance_valid(n):
			n.process_mode = mode
	if on and main.dragging != null:
		main.groups._end_drag()
	main.events.emit("paused" if on else "resumed")


func cycle_speed() -> void:
	if main.game_over:
		return
	Engine.time_scale = 1.0 if Engine.time_scale >= 3.0 else Engine.time_scale + 1.0
