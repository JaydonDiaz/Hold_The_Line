extends SceneTree
## The dynamic music (Phase 7): the Line motif and its arrangements (audio/line_music.gd),
## the battle state layers and stings in the player (audio/audio.gd), and the director that
## picks them from the battle (game/music_director.gd).
## Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/music_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## L  The Line: the motif is chord tones on any chord; nine peoples' arrangements and the
##    united one, each with its instruments; every battle piece has a people (Dawnspire's
##    the united Line, the meadow's Ashwatch's)
## C  Composing: each state layer is as long as its piece and not silent; stings and both
##    cadences of every people are made and not silent
## P  The player: battle pieces carry the four state layers after the Bard parts (calm ones
##    don't); a map's battle music asks for its people's cadences; set_state fades only the
##    layers; a sting that isn't made yet says so (the caller falls back)
## D  The director: the wave's drums ramp in; heavy combat from foes at grips; a boss's
##    dread; the last stand when the castle is nearly gone; no flicker (a layer holds);
##    back to calm between waves; no sting while a story scene plays; the end's cadence
##    (or the old victory sound when it isn't ready)

const LineMusic = preload("res://scripts/audio/line_music.gd")
const Audio = preload("res://scripts/audio/audio.gd")
var main
var fails := 0
var checks := 0
var only := ""


func check(ok: bool, what: String) -> void:
	checks += 1
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	root.get_node("Campaign").save_path = "user://music_test.cfg"
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		only = args[0]
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _secs(s: float) -> void:
	await _frames(int(s * 60.0))


func _on(s: String) -> bool:
	return only == "" or s in only


func _run() -> void:
	seed(7)
	if _on("L"):
		_line()
	if _on("C"):
		_composing()
	if _on("P"):
		await _player()
	if _on("D"):
		await _director()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://music_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://music_test.cfg"))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


static func _loud(buf: PackedFloat32Array) -> float:
	var peak := 0.0
	for i in range(0, buf.size(), 7):
		peak = maxf(peak, absf(buf[i]))
	return peak


# --- L ---

func _line() -> void:
	var ok := true
	for chord in [[50, [0, 4, 7]], [45, [0, 3, 7]], [43, [0, 4, 7, 10]]]:
		for k in 4:
			for nt in LineMusic.motif_bar(k, chord[0], chord[1]):
				var pc: int = (int(nt[2]) - int(chord[0])) % 12
				if not (chord[1] as Array).has(pc):
					ok = false
	check(ok, "the Line motif is chord tones on any chord")
	var names: Array = LineMusic.ARRANGEMENTS.keys()
	check(names.size() == 10 and names.has("united"), "nine peoples' arrangements and the united Line (%d)" % names.size())
	for fac in ["ashwatch", "greenwood", "mercyvale", "deepdelve", "frostmarch", "monastery", "freecities", "spires"]:
		check(LineMusic.ARRANGEMENTS.has(fac), "...%s has its own (%s)" % [fac, LineMusic.ARRANGEMENTS.get(fac, {}).get("lead", "?")])
	check(LineMusic.ARRANGEMENTS["greenwood"]["lead"] == "woodwind" and LineMusic.ARRANGEMENTS["mercyvale"]["lead"] == "choir"
			and LineMusic.ARRANGEMENTS["deepdelve"]["drums"] == "heavy" and LineMusic.ARRANGEMENTS["frostmarch"]["lead"] == "bells",
			"...in the instruments asked for (woodwinds, choir, heavy percussion, bells...)")
	var styles := 0
	var unknown := []
	for style in Audio.BATTLES:
		styles += 1
		if not LineMusic.ARRANGEMENTS.has(LineMusic.faction_of("battle_" + style)):
			unknown.append(style)
	check(unknown.is_empty(), "every one of the %d battle pieces has a people" % styles)
	check(LineMusic.faction_of("battle") == "ashwatch" and LineMusic.faction_of("battle_throne") == "united"
			and LineMusic.faction_of("battle_market") == "freecities", "the meadow's is Ashwatch's, the throne room's the united Line")
	check(LineMusic.UNITED.size() == 9, "the united Line passes the motif through all nine peoples")


# --- C ---

func _composing() -> void:
	for track in ["battle", "battle_ridge", "battle_throne"]:
		var info: Dictionary = Audio._track_info(track)
		var want: int = int(info["chords"].size() * 16 * info["step"] * LineMusic.RATE) + 1
		for layer in LineMusic.STATE_LAYERS:
			var buf := LineMusic.compose_layer(track, layer, info)
			check(buf.size() == want and _loud(buf) > 0.02, "%s's %s layer: as long as the piece, and heard (peak %.2f)" % [track, layer, _loud(buf)])
	for sting in LineMusic.STINGS:
		var buf := LineMusic.compose_sting(sting)
		check(buf.size() > LineMusic.RATE and _loud(buf) > 0.05, "the %s sting is made (%.1f s)" % [sting, buf.size() / float(LineMusic.RATE)])
	var quiet := []
	for fac in LineMusic.ARRANGEMENTS:
		for won in [true, false]:
			var buf := LineMusic.compose_cadence(fac, won)
			if _loud(buf) < 0.05 or buf.size() < LineMusic.RATE * 2:
				quiet.append("%s %s" % [fac, won])
	check(quiet.is_empty(), "every people's victory and defeat cadence is made %s" % str(quiet))
	var win := LineMusic.compose_cadence("ashwatch", true)
	var lose := LineMusic.compose_cadence("ashwatch", false)
	check(lose.size() > win.size(), "the defeat is slower than the victory")


# --- P ---

func _player() -> void:
	check(Audio._parts_of("battle_ridge") == Audio.INSTRUMENTS + LineMusic.STATE_LAYERS, "a battle piece: the Bard parts, then the four state layers")
	check(Audio._parts_of("calm") == Audio.INSTRUMENTS, "a calm piece: only the Bard parts")
	var pieces: Array = Audio._pieces()
	check(pieces.has("battle:line") and pieces.has("sting:breach") and pieces.has("sting:boss") and pieces.has("cadence:ashwatch:win"),
			"made at the start: the meadow battle's layers, the stings, Ashwatch's cadences")
	check(Audio._piece_count() == pieces.size(), "...and counted")
	await _fresh()
	var audio = main.audio
	audio.prepare("battle_market")
	Audio._cache_lock.lock()
	var asked: Array = Audio._wanted_first.duplicate()
	Audio._cache_lock.unlock()
	check(asked.has("cadence:freecities:win") or Audio._cache.has("cadence:freecities:win"), "the Market Road's music asks for the Free Cities' cadences")
	check(asked.has("battle_market:line") or Audio._cache.has("battle_market:line"), "...and its state layers")
	# A battle piece with all its parts, put in by hand (the composer is slow headless).
	var parts := [AudioStreamWAV.new()]
	for p in Audio._parts_of("battle"):
		parts.append(AudioStreamWAV.new())
	audio._music_ready({"battle_test": parts})
	var sync: AudioStreamSynchronized = audio._music["battle_test"]
	var first_layer := 1 + Audio.INSTRUMENTS.size()
	check(sync.get_sync_stream_volume(first_layer) <= Audio.LAYER_OFF + 0.1, "the state layers start silent")
	audio.set_state({"drums": 1.0, "line": 0.5}, 0.1)
	await _secs(0.4)
	check(absf(sync.get_sync_stream_volume(first_layer)) < 0.5, "set_state: the drums come in")
	check(absf(sync.get_sync_stream_volume(first_layer + 3) - linear_to_db(0.5)) < 0.5, "...the line at half")
	check(sync.get_sync_stream_volume(first_layer + 1) <= Audio.LAYER_OFF + 0.1, "...the others stay out")
	check(sync.get_sync_stream_volume(0) == 0.0, "...and the piece itself is untouched")
	audio._music.erase("battle_test")
	audio.set_state({}, 0.1)
	audio._stings.erase("sting:nothing")
	check(not audio.play_sting("sting:nothing"), "a sting not made yet says so")


func _fresh() -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("normal")
	main.gold = 99999
	await _frames(2)


func _hire(kind: String, at: Vector2):
	main.placing_type = kind
	main.hiring.hire_at(at)
	main.placing_type = ""
	main.selected = null
	var all: Array = main.battlefield.get_warriors().filter(func(w): return w.kind == kind)
	var w = all[all.size() - 1]
	w.build_left = 0.0
	w.position = w.post
	return w


func _foe(kind: String, at: Vector2, hp := 99999.0):
	main.waves._spawn_enemy(kind, 1, at)
	var e = main.enemy_layer.get_child(main.enemy_layer.get_child_count() - 1)
	e.max_hp = hp
	e.hp = hp
	e.speed = 0.0
	e.damage = 0.0
	return e


# --- D ---

func _director() -> void:
	await _fresh()
	var dir = main.music
	check(dir.state == "prep", "before the first wave: calm (prep)")
	main.waves.start_wave()
	main.spawn_queue.clear()
	main.bands.clear()
	main.band_due.clear()
	for e in main.battlefield.get_enemies():
		e.dead = true
		e.queue_free()
	var keep = _foe("goblin", Vector2(60, 120))   # (one far off: the wave stays on)
	await _secs(1.2)
	check(dir.state == "wave", "a wave begins: %s" % dir.state)
	var d1: float = dir.levels.get("drums", 0.0)
	await _secs(4.0)
	var d2: float = dir.levels.get("drums", 0.0)
	check(d1 > 0.0 and d2 > d1, "...the drums come in gradually (%.2f, then %.2f)" % [d1, d2])
	check(not dir.levels.has("heavy"), "...no heavy layer with one foe far off")
	# Heavy combat: a crowd at grips with a line of Knights.
	var troops := []
	for i in 6:
		troops.append(_hire("swordsman", Vector2(200 + i * 40, 420)))
	var crowd := []
	for i in 14:
		crowd.append(_foe("goblin", Vector2(200 + (i % 6) * 40, 400 + (i / 6) * 8)))
	await _secs(1.2)
	check(dir.state == "heavy" and dir.levels.has("heavy"), "many foes at grips with the troops: heavy combat (%s)" % dir.state)
	for e in crowd:
		e.dead = true
		e.queue_free()
	await _secs(2.0)
	check(dir.levels.has("heavy"), "...which holds a while after the fight thins (no flicker)")
	await _secs(LineMusic.RATE * 0.0 + dir.HOLD + dir.RELEASE)
	check(not dir.levels.has("heavy"), "...and goes once it's been quiet a while")
	# A boss.
	var boss = _foe("goblin", Vector2(320, 150))
	boss.boss = true
	main.events.emit("boss_arrived", {"kind": "goblin", "name": "Test"})
	await _secs(1.2)
	check(dir.state == "boss" and dir.levels.has("dread"), "a boss on the field: its dread (%s)" % dir.state)
	# The last stand.
	main.castle_hp = main.castle_max * 0.2
	await _secs(1.2)
	check(dir.state == "last_stand" and float(dir.levels.get("line", 0.0)) == 1.0, "the castle nearly fallen: the last stand, the Line (%s)" % dir.state)
	check(float(dir.levels.get("dread", 0.0)) < 0.8, "...the boss's dread kept under it")
	var lvl: Dictionary = main.audio._state
	check(float(lvl.get("line", 0.0)) == 1.0, "...asked of the player")
	main.castle_hp = main.castle_max
	# Stings: none while a story scene plays; rate-limited.
	dir._sting_at.clear()
	dir._last_sting = -99.0
	main.audio._stings["sting:breach"] = AudioStreamWAV.new()
	main.hud.story = Control.new()
	dir._breach()
	check(not dir._sting_at.has("breach"), "no breach sting while someone's talking")
	main.hud.story.free()
	main.hud.story = null
	dir._breach()
	check(dir._sting_at.has("breach"), "...one once they're done")
	var at: float = dir._sting_at["breach"]
	dir._breach()
	check(dir._sting_at["breach"] == at, "...and not again at once")
	# Between waves.
	boss.dead = true
	boss.queue_free()
	keep.dead = true
	keep.queue_free()
	main.waves._end_wave()
	await _secs(1.2)
	check(dir.state == "prep" and dir.levels.is_empty() and float(main.audio._state.get("line", 0.0)) == 0.0, "the wave over: calm again, every layer out")
	# The end: a cadence if it's made, the old sound if not.
	main.audio._stings.erase("cadence:ashwatch:win")
	dir.finish(true)
	check(dir.finished == "victory", "the end, the cadence not made yet: the old victory sound")
	main.audio._stings["cadence:ashwatch:lose"] = AudioStreamWAV.new()
	main.audio.music_volume = 0.6
	dir.finish(false)
	check(dir.finished == "cadence:ashwatch:lose", "...made: Ashwatch's defeat cadence on the meadow")
	main.audio.music_volume = 0.0
	dir.finish(false)
	check(dir.finished == "defeat", "...but with the music off, the old defeat sound (the effects volume)")
