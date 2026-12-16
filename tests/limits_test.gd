extends SceneTree
## What keeps a long battle from bringing a phone down: foes on the field are limited (the
## rest of the wave, and the next, wait for room), so are effects, and the music made for
## each map is dropped once its map is left behind. (tests/soak.gd measures a whole battle.)

const Data = preload("res://scripts/data/data.gd")
const Audio = preload("res://scripts/audio/audio.gd")

var checks := 0
var fails := 0
var main


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL ", what)


func _initialize() -> void:
	root.get_node("Campaign").save_path = "user://limits_test.cfg"
	root.get_node("Campaign").started_once = true
	seed(5)
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func hold_fort() -> void:
	for o in main.rules.objectives():
		o.hp = o.max_hp


func _run() -> void:
	await frames(3)
	main.hud.hide_mode_select()
	main.missions._on_mode_chosen("battle:hill_fort:normal")
	await frames(5)

	# Waves piling up on an encircled fort nobody's defending, wave 40 on.
	check(Data.MAX_FOES >= Data.MAX_WAVE_SIZE, "a whole Classic wave fits on the field: the limit never touches one")
	main.wave = 39
	main.waves.start_wave(true)
	check(main.spawn_queue.size() > Data.MAX_FOES, "wave 40 is bigger than the field holds")
	var peak := 0
	for i in 60 * 120:
		await process_frame
		hold_fort()
		peak = maxi(peak, main.battlefield.get_enemies().size())
	check(peak >= Data.MAX_FOES, "two minutes on, the field is full (%d)" % peak)
	check(peak <= Data.MAX_FOES + Data.MAX_MINIONS, "...and no fuller than it may be (%d)" % peak)
	check(main.battlefield.crowded(), "...so it's crowded")
	var left: int = main.spawn_queue.size()
	var wave: int = main.wave
	check(left > 0, "the rest wait their turn (%d)" % left)

	# A foe's own summons stop a little past the limit; a war horn calls no more.
	for i in 60:
		main.waves.spawn_minion("goblin", 1, Vector2(100, 100))
	check(main.battlefield.get_enemies().size() <= Data.MAX_FOES + Data.MAX_MINIONS + 1, "summons stop past the limit (%d)" % main.battlefield.get_enemies().size())
	main.waves.reinforce(["goblin", "goblin"], 1)
	check(main.spawn_queue.size() <= left, "a war horn over a full field adds nobody")

	# Room made: the ones waiting come on, and the battle goes on to its next wave.
	for e in main.battlefield.get_enemies().duplicate():
		e.take_damage(1e9)
	await frames(60 * 5)
	check(main.spawn_queue.size() < left, "with room again, the rest come on")
	for i in 60 * 150:
		await process_frame
		hold_fort()
		if i % 30 == 0:
			for e in main.battlefield.get_enemies().duplicate():
				e.take_damage(1e9)
		if main.wave > wave:
			break
	check(main.wave > wave, "and the next wave comes once they're all in")

	# Effects: limited, but never the projectiles.
	for i in 600:
		main.effects.spawn_text(Vector2(100, 100), "+5", Color.WHITE)
		main.effects.spawn_burst(Vector2(100, 100), 40.0, Color.WHITE)
		main.effects.spawn_bolt(PackedVector2Array([Vector2.ZERO, Vector2(50, 50)]), Color.WHITE)
	check(main.fx_layer.get_child_count() <= main.effects.MAX_FX, "effects stop at their limit (%d)" % main.fx_layer.get_child_count())
	var n: int = main.fx_layer.get_child_count()
	main.effects.add_projectile(Node2D.new())
	check(main.fx_layer.get_child_count() == n + 1, "a projectile flies all the same")
	for c in main.fx_layer.get_children():
		c.free()
	main.effects.spawn_bolt(PackedVector2Array([Vector2(50, 50)]), Color.WHITE)
	check(main.fx_layer.get_child_count() == 0, "lightning with one point draws nothing (it logged an error every frame)")

	await _music()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## Maps' own music: the last few kept, the rest dropped. (Stand-ins for the pieces: the real
## ones take seconds each to compose.)
func _music() -> void:
	var audio = main.audio
	audio._stop = true   # (the composer stands down)
	if audio._thread != null and audio._thread.is_started():
		audio._thread.wait_to_finish()
	audio._thread = null
	Audio._wanted_first.clear()
	var maps := ["battle_ridge", "calm_embers", "battle_quarry", "battle_village", "battle_fens", "battle_frostpass"]
	var fake := AudioStreamWAV.new()
	for track in maps:
		audio.prepare(track)
		if audio._thread != null and audio._thread.is_started():
			audio._thread.wait_to_finish()
		for piece in [track] + Audio._parts_of(track).map(func(i): return track + ":" + i):
			Audio._cache[piece] = fake
		Audio._made += 1
		audio._pick_up()
		check(audio._music.has(track), "%s is taken up" % track)
	var held := {}
	for piece in Audio._cache:
		if Audio.on_demand(piece.get_slice(":", 0)):
			held[piece.get_slice(":", 0)] = true
	check(held.size() <= Audio.KEEP_MAPS, "six maps on, only the last few maps' music is kept (%s)" % ", ".join(held.keys()))
	check(held.has("battle_frostpass") and held.has("battle_fens"), "...the newest ones")
	check(not audio._music.has("battle_ridge") and not audio._music.has("calm_embers"), "...and the player let go of the old")

	# What's playing is never dropped, however long ago it was asked for.
	audio._playing_track = "battle_fens"
	for track in ["battle_ridge", "battle_quarry", "battle_village"]:
		audio.prepare(track)
		if audio._thread != null and audio._thread.is_started():
			audio._thread.wait_to_finish()
	check(Audio._cache.has("battle_fens") and audio._music.has("battle_fens"), "the music playing stays")
	check(Audio._wanted_first.all(func(p): return not p.begins_with("battle_frostpass")), "pieces for a map left behind aren't composed")

	# An old map visited again: its music is asked for again, and taken up again.
	audio._playing_track = ""
	audio.prepare("calm_embers")
	if audio._thread != null and audio._thread.is_started():
		audio._thread.wait_to_finish()
	check("calm_embers" in Audio._wanted_first, "a map visited again has its music made again")
	Audio._cache["calm_embers"] = fake
	Audio._made += 1
	audio._pick_up()
	check(audio._music.has("calm_embers"), "...and taken up")
