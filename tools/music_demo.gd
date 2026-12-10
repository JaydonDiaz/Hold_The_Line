extends SceneTree
## Renders the dynamic music to WAV files to listen to outside the game: a battle piece in
## each of its states (as music_director.gd mixes them), the stings, and every people's
## victory and defeat cadences.
##   Godot --headless --path . -s tools/music_demo.gd -- <out dir> [battle style, e.g. ridge] [people...]
## Writes <style>_1_wave.wav, _2_heavy.wav, _3_boss.wav, _4_last_stand.wav, sting_breach.wav,
## sting_boss.wav, cadence_<people>_win.wav / _lose.wav (every people, or those named).

const LineMusic = preload("res://scripts/audio/line_music.gd")

## The director's mixes (music_director.gd): layer -> level.
const STATES := [["1_wave", {"drums": 0.8}], ["2_heavy", {"drums": 0.8, "heavy": 0.75}],
		["3_boss", {"drums": 0.8, "heavy": 0.5, "dread": 0.8}], ["4_last_stand", {"drums": 1.0, "heavy": 0.8, "dread": 0.4, "line": 1.0}]]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://music_demo"
	var style: String = args[1] if args.size() > 1 else "ridge"
	var peoples: Array = args.slice(2) if args.size() > 2 else LineMusic.ARRANGEMENTS.keys()
	DirAccess.make_dir_recursive_absolute(out)
	var A = load("res://scripts/audio/audio.gd")
	var track: String = "battle_" + style if style != "battle" else "battle"
	var info: Dictionary = A._track_info(track)
	var base: AudioStreamWAV = A._compose_battle() if style == "battle" else A._compose_battle_style(style)
	var plain := _floats(base)
	var layers := {}
	for l in LineMusic.STATE_LAYERS:
		layers[l] = LineMusic.compose_layer(track, l, info)
	for st in STATES:
		var mix := plain.duplicate()
		for l in st[1]:
			var lv: float = st[1][l]
			var buf: PackedFloat32Array = layers[l]
			for i in mini(mix.size(), buf.size()):
				mix[i] += buf[i] * lv
		_save(A._to_stream(mix, false), "%s/%s_%s.wav" % [out, style, st[0]])
	for s in LineMusic.STINGS:
		_save(A._to_stream(LineMusic.compose_sting(s), false), "%s/sting_%s.wav" % [out, s])
	for f in peoples:
		for won in [true, false]:
			_save(A._to_stream(LineMusic.compose_cadence(f, won), false), "%s/cadence_%s_%s.wav" % [out, f, "win" if won else "lose"])
	print("music demo: written to %s (the people of %s: %s)" % [out, track, LineMusic.faction_of(track)])
	quit(0)


## A 16-bit stream back to floats (the base piece is only made as a stream).
static func _floats(s: AudioStreamWAV) -> PackedFloat32Array:
	var data := s.data
	var out := PackedFloat32Array()
	out.resize(data.size() / 2)
	for i in out.size():
		var x := data.decode_s16(i * 2) / 32000.0
		out[i] = x / maxf(0.05, 1.0 - absf(x) * 0.35)   # (undoes the soft limit, near enough)
	return out


static func _save(s: AudioStreamWAV, path: String) -> void:
	s.loop_mode = AudioStreamWAV.LOOP_DISABLED
	s.save_to_wav(path)
