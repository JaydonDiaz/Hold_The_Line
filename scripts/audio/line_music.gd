extends RefCounted
## The Line's music (Phase 7): the Line motif, each faction's arrangement of it, the battle
## state layers laid over every battle piece, and the short stings and cadences. All of it is
## composed in code like the rest of the game's music (audio.gd), on the composer thread.
##
## The Line motif: four bars, "Hold - the - Line" rising to the octave and coming home. Like
## the Dawnspire hymn it's written as chord tones, so it fits any piece's chords:
## each note is [16th it starts on, 16ths it lasts, chord tone (0 root, 1 third, 2 fifth), octave].
##
## Battle state layers (STATE_LAYERS), each a loop as long as the battle piece and in its
## chords, so they play in time with it and can be faded in and out (music_director.gd):
##   drums  the wave's opening percussion, in the faction's own style
##   heavy  heavy combat: a driving low pulse, toms into each phrase
##   dread  a boss on the field: a low drone, a rub against the root, the great drum
##   line   the last stand: the Line motif in the faction's arrangement, with its harmony
## The faction is the battle piece's region (FACTION_OF); Dawnspire's pieces are "united":
## the motif passes from people to people, then all of them play it together.

const RATE := 22050

const LINE_MOTIF := [
	[[0, 3, 0, 0], [3, 1, 0, 0], [4, 4, 2, 0], [8, 8, 0, 1]],
	[[0, 4, 1, 1], [4, 2, 0, 1], [6, 2, 2, 0], [8, 8, 1, 0]],
	[[0, 3, 2, 0], [3, 1, 2, 0], [4, 4, 0, 1], [8, 4, 1, 1], [12, 4, 0, 1]],
	[[0, 6, 2, 0], [6, 2, 1, 0], [8, 8, 0, 0]],
]

const STATE_LAYERS := ["drums", "heavy", "dread", "line"]

## Each people's arrangement: the motif's instrument ("lead"), what doubles it below
## ("under"), the harmony held in the bars between ("pad") and the opening drums' style.
const ARRANGEMENTS := {
	"ashwatch": {"name": "Ashwatch", "lead": "brass", "under": "lowbrass", "pad": "strings", "drums": "military"},
	"stonehollow": {"name": "Stonehollow", "lead": "brass", "under": "lowbrass", "pad": "lowbrass", "drums": "anvil"},
	"greenwood": {"name": "Woodland Watch", "lead": "woodwind", "under": "pluck", "pad": "strings", "drums": "hand"},
	"mercyvale": {"name": "Sanctuary", "lead": "choir", "under": "strings", "pad": "choir", "drums": "soft"},
	"deepdelve": {"name": "Mining Guild", "lead": "lowbrass", "under": "lowbrass", "pad": "lowbrass", "drums": "heavy"},
	"frostmarch": {"name": "Northern Covenant", "lead": "bells", "under": "strings", "pad": "strings", "drums": "soft"},
	"monastery": {"name": "Martial Order", "lead": "pluck", "under": "woodwind", "pad": "bells", "drums": "taiko"},
	"freecities": {"name": "Free Cities", "lead": "fiddle", "under": "brass", "pad": "pizz", "drums": "lively"},
	"spires": {"name": "Mage Conclave", "lead": "ethereal", "under": "bells", "pad": "ethereal", "drums": "soft"},
	"united": {"name": "The United Line", "lead": "brass", "under": "lowbrass", "pad": "choir", "drums": "war"},
}
## The order the united arrangement passes the motif along (a bar each), before all play it.
const UNITED := ["ashwatch", "greenwood", "mercyvale", "deepdelve", "frostmarch", "monastery", "freecities", "spires", "stonehollow"]

## Which people's arrangement goes with each battle piece (by its BATTLES style; "" is the
## meadow's own "battle"). Anything not listed is Ashwatch's: the Line's home.
const FACTION_OF := {
	"quarry": "stonehollow", "highpass": "stonehollow",
	"greenwood": "greenwood", "darkwood": "greenwood", "fens": "greenwood",
	"deepdelve": "deepdelve", "mercy": "mercyvale",
	"frostpass": "frostmarch", "frostlake": "frostmarch", "whiteout": "frostmarch",
	"steps": "monastery", "gate": "monastery",
	"market": "freecities", "council": "freecities", "carnival": "freecities",
	"spires": "spires", "relight": "spires", "archive": "spires",
	"siege": "united", "bailey": "united", "dawngate": "united", "dawnfield": "united", "dawn": "united",
	"gatehall": "united", "banners": "united", "cells": "united", "stores": "united", "chapel": "united",
	"dungeon": "united", "gallery": "united", "throne": "united", "treasury": "united",
}

const STINGS := ["breach", "boss"]


## The people whose arrangement goes with battle track `track` ("battle", "battle_<style>").
static func faction_of(track: String) -> String:
	if not track.begins_with("battle"):
		return "ashwatch"
	return FACTION_OF.get(track.substr(7) if track.begins_with("battle_") else "", "ashwatch")


static var _A = null   # audio.gd, for its synthesizer (loaded when first needed: it loads this)


static func _audio():
	if _A == null:
		_A = load("res://scripts/audio/audio.gd")
	return _A


static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


static func _v(buf: PackedFloat32Array, t: float, dur: float, f0: float, f1: float, wave: String, vol: float, curve: float, duty := 0.5, rs := 0) -> void:
	_audio()._voice(buf, int(t * RATE), dur, f0, f1, wave, vol, curve, duty, [], rs)


## One note on an instrument of the arrangements, built from the synthesizer's voices.
static func play(buf: PackedFloat32Array, t: float, dur: float, midi: int, inst: String, vol := 1.0) -> void:
	var f := _hz(midi)
	match inst:
		"brass":
			_v(buf, t, dur, f, f, "saw", 0.05 * vol, 0.45)
			_v(buf, t, dur, f * 1.004, f * 1.004, "square", 0.022 * vol, 0.5, 0.35)
		"lowbrass":
			_v(buf, t, dur, f / 2.0, f / 2.0, "saw", 0.055 * vol, 0.4)
			_v(buf, t, dur, f / 4.0, f / 4.0, "tri", 0.07 * vol, 0.4)
		"woodwind":
			_v(buf, t, dur, f, f * 1.002, "sine", 0.08 * vol, 0.6)
			_v(buf, t, dur, f * 2.0, f * 2.0, "tri", 0.012 * vol, 0.8)
			_v(buf, t, minf(dur, 0.06), 5000.0, 5000.0, "noise", 0.01 * vol, 2.0, 0.5, 17 + midi)
		"choir":
			for d in [0.995, 1.0, 1.005]:
				_v(buf, t, dur, f * d, f * d, "sine", 0.03 * vol, 0.22)
			_v(buf, t, dur, f * 2.0, f * 2.0, "sine", 0.008 * vol, 0.3)
		"strings":
			for d in [0.997, 1.003]:
				_v(buf, t, dur, f * d, f * d, "saw", 0.02 * vol, 0.3)
		"bells":
			_v(buf, t, maxf(dur, 0.9), f * 2.0, f * 2.0, "tri", 0.05 * vol, 2.4)
			_v(buf, t, maxf(dur, 0.9), f * 5.52, f * 5.52, "sine", 0.015 * vol, 3.0)
			_v(buf, t, dur, f, f, "sine", 0.03 * vol, 0.9)
		"pluck":
			_v(buf, t, minf(dur, 0.6), f, f, "square", 0.05 * vol, 3.0, 0.25)
			_v(buf, t, minf(dur, 0.5), f * 2.0, f * 2.0, "tri", 0.025 * vol, 3.5)
			if dur > 0.5:
				_v(buf, t + dur * 0.5, minf(dur * 0.5, 0.4), f, f, "square", 0.025 * vol, 3.0, 0.25)   # (a second pluck: the note kept alive)
		"fiddle":
			_v(buf, t, dur, f, f, "saw", 0.04 * vol, 0.5)
			_v(buf, t, dur, f * 1.006, f * 0.998, "saw", 0.015 * vol, 0.6)
		"pizz":
			_v(buf, t, 0.18, f, f, "tri", 0.07 * vol, 3.0)
			_v(buf, t + dur * 0.5, 0.18, f, f, "tri", 0.05 * vol, 3.0)
		"ethereal":
			_v(buf, t, dur, f, f, "sine", 0.06 * vol, 0.3)
			_v(buf, t, dur, f * 2.003, f * 1.997, "sine", 0.02 * vol, 0.5)
			_v(buf, t, dur, f * 3.0, f * 3.0, "tri", 0.008 * vol, 0.8)
		_:
			_v(buf, t, dur, f, f, "square", 0.04 * vol, 0.8, 0.5)


## The motif's notes for one bar (`k` of four) on a chord, as [start 16th, length 16ths, MIDI].
static func motif_bar(k: int, root: int, tones: Array, lift := 0) -> Array:
	var out := []
	for m in LINE_MOTIF[k % 4]:
		out.append([m[0], m[1], root + 12 + lift + int(tones[int(m[2]) % tones.size()]) + 12 * int(m[3])])
	return out


## One of the battle state layers for a battle track (`info`: audio.gd's step and chords).
static func compose_layer(track: String, layer: String, info: Dictionary) -> PackedFloat32Array:
	var step: float = info["step"]
	var chords: Array = info["chords"]
	var buf := PackedFloat32Array()
	buf.resize(int(chords.size() * 16 * step * RATE) + 1)
	var fac := faction_of(track)
	var arr: Dictionary = ARRANGEMENTS[fac]
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		match layer:
			"drums":
				_drums(buf, t0, step, b, arr["drums"])
			"heavy":
				# A low pulse in eighths on the root, the fifth on the last two; toms into every
				# fourth bar, a crash at the head of each four.
				for i in 8:
					var midi: int = root - 24 + (7 if i >= 6 else 0)
					_v(buf, t0 + i * 2 * step, step * 1.7, _hz(midi), _hz(midi), "saw", 0.06, 1.0)
					_v(buf, t0 + i * 2 * step, step * 1.7, _hz(midi + 12), _hz(midi + 12), "square", 0.02, 1.4, 0.3)
				if b % 4 == 0:
					_v(buf, t0, 1.1, 6500.0, 3000.0, "noise", 0.08, 1.0, 0.5, 404 + b)
				if b % 4 == 3:
					for k in 4:
						_v(buf, t0 + (12 + k) * step, 0.14, 200.0 - k * 30.0, 70.0, "sine", 0.32, 2.0)
			"dread":
				# A low drone on the root, throbbing in eighths; a minor second rubbing above it
				# every other bar; the great drum on the bar's head and its third beat.
				for i in 8:
					var amp := 0.06 if i % 2 == 0 else 0.035
					_v(buf, t0 + i * 2 * step, step * 2.0, _hz(root - 24), _hz(root - 24), "saw", amp, 0.5)
				_v(buf, t0, step * 16, _hz(root - 12), _hz(root - 12), "tri", 0.05, 0.3)
				if b % 2 == 1:
					_v(buf, t0 + 8 * step, step * 8, _hz(root + 1), _hz(root + 1), "tri", 0.025, 0.4)
				_v(buf, t0, 0.6, 70.0, 30.0, "sine", 0.5, 1.2)
				_v(buf, t0 + 8 * step, 0.45, 62.0, 30.0, "sine", 0.32, 1.4)
			"line":
				_line_bar(buf, t0, step, b, root, tones, fac, arr)
	return buf


## The last stand's bar `b`: the motif in the first four bars of every eight (the united
## Line passes it from people to people), its harmony held in the other four.
static func _line_bar(buf: PackedFloat32Array, t0: float, step: float, b: int, root: int, tones: Array, fac: String, arr: Dictionary) -> void:
	if b % 8 < 4:
		var lead: String = arr["lead"]
		var under: String = arr["under"]
		var leads := [lead]
		if fac == "united":
			var turn := (b / 8) * 4 + b % 4
			leads = [ARRANGEMENTS[UNITED[turn % UNITED.size()]]["lead"], "brass"]
			if b % 8 == 3:
				leads = ["brass", "choir", "woodwind", "bells", "fiddle"]   # (all together)
		for nt in motif_bar(b % 4, root, tones):
			var at: float = t0 + nt[0] * step
			var len: float = step * nt[1]
			for l in leads:
				play(buf, at, len * 0.97, nt[2], l, 1.0 / sqrt(float(leads.size())))
			play(buf, at, len * 0.97, nt[2] - 12, under, 0.6)
	else:
		var pad: String = arr["pad"]
		for k in tones.size():
			var midi: int = root + 12 + int(tones[k])
			if pad in ["pizz", "pluck", "bells"]:
				for beat in 4:
					play(buf, t0 + beat * 4 * step, step * 4, midi + (12 if beat == 3 else 0), pad, 0.5)
			else:
				play(buf, t0, step * 15.8, midi, pad, 0.5)
		# A rising answer in the last of the four bars, leading back into the motif.
		if b % 8 == 7:
			for i in 4:
				var midi: int = root + 12 + int(tones[i % tones.size()]) + (12 if i == 3 else 0)
				play(buf, t0 + (8 + i * 2) * step, step * 2, midi, arr["lead"], 0.7)


## A bar of the wave's opening percussion, in a people's style.
static func _drums(buf: PackedFloat32Array, t0: float, step: float, b: int, style: String) -> void:
	for i in 16:
		var t := t0 + i * step
		match style:
			"military":
				# A snare in sixteenths, accents on the beat, the bass drum on one and three.
				_v(buf, t, 0.05, 4200.0, 2000.0, "noise", 0.09 if i % 4 == 0 else 0.035, 3.0, 0.5, 501 + i)
				if i % 8 == 0:
					_v(buf, t, 0.2, 110.0, 40.0, "sine", 0.4, 1.8)
			"anvil":
				if i % 8 == 4:
					_v(buf, t, 0.3, 1900.0, 1880.0, "tri", 0.08, 2.5)
					_v(buf, t, 0.25, 5230.0, 5200.0, "sine", 0.03, 3.0)
				if i % 4 == 0:
					_v(buf, t, 0.18, 100.0, 40.0, "sine", 0.4, 1.8)
			"hand":
				if i in [0, 3, 6, 8, 11, 14]:
					_v(buf, t, 0.14, 240.0 if i % 2 == 0 else 320.0, 120.0, "sine", 0.25, 2.2)
				if i % 2 == 1:
					_v(buf, t, 0.03, 7000.0, 7000.0, "noise", 0.025, 3.0, 0.5, 611 + i)
			"soft":
				# Timpani: a soft roll into each bar, a stroke on its head.
				if i == 0:
					_v(buf, t, 0.7, 90.0, 80.0, "sine", 0.3, 1.2)
				if i >= 12:
					_v(buf, t, 0.12, 92.0, 85.0, "sine", 0.08 + 0.03 * (i - 12), 2.0)
			"heavy":
				if i % 2 == 0:
					_v(buf, t, 0.22, 80.0, 32.0, "sine", 0.32 if i % 4 == 0 else 0.2, 1.6)
				if i in [4, 12]:
					_v(buf, t, 0.15, 2200.0, 700.0, "noise", 0.16, 2.0, 0.5, 707 + i)
			"taiko":
				if i in [0, 6, 10] or (b % 2 == 1 and i in [13, 14, 15]):
					_v(buf, t, 0.4, 85.0, 45.0, "sine", 0.45, 1.5)
					_v(buf, t, 0.04, 1800.0, 900.0, "noise", 0.06, 3.0, 0.5, 808 + i)
			"lively":
				if i % 2 == 0:
					_v(buf, t, 0.06, 8000.0, 7000.0, "noise", 0.05 if i % 4 == 2 else 0.03, 2.5, 0.5, 909 + i)
				if i in [0, 7, 8]:
					_v(buf, t, 0.15, 130.0, 50.0, "sine", 0.35, 2.0)
			"war":
				if i % 4 == 0:
					_v(buf, t, 0.35, 90.0 if i % 8 == 0 else 115.0, 36.0, "sine", 0.45, 1.6)
				_v(buf, t, 0.05, 4200.0, 2000.0, "noise", 0.06 if i % 4 == 2 else 0.025, 3.0, 0.5, 1001 + i)


## A short piece played once over the battle music (on the music bus): "breach" (an alarm
## of brass over a cymbal swell) or "boss" (a great horn and drum, a dark cluster).
static func compose_sting(name: String) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	match name:
		"breach":
			buf.resize(int(1.8 * RATE))
			_v(buf, 0.0, 1.2, 2500.0, 8000.0, "noise", 0.06, 0.4, 0.5, 1201)
			for k in 2:
				var t := 0.18 * k
				for midi in [62, 65, 68]:   # a diminished stab, struck twice
					play(buf, t, 0.16, midi, "brass", 1.4)
			for midi in [62, 66, 69]:
				play(buf, 0.42, 1.2, midi, "brass", 1.2)
			_v(buf, 0.42, 0.5, 100.0, 35.0, "sine", 0.55, 1.4)
		"boss":
			buf.resize(int(3.2 * RATE))
			_v(buf, 0.0, 0.9, 60.0, 28.0, "sine", 0.7, 1.0)
			_v(buf, 0.0, 0.6, 1400.0, 200.0, "noise", 0.2, 1.4, 0.5, 1301)
			play(buf, 0.15, 2.6, 38, "lowbrass", 1.6)
			play(buf, 0.6, 2.1, 45, "brass", 1.0)
			play(buf, 1.0, 1.7, 51, "brass", 0.8)   # (the tritone above the root)
			_v(buf, 1.9, 0.7, 55.0, 26.0, "sine", 0.6, 1.0)
	return buf


## A battle's end on the music bus: the Line motif's opening bar into a cadence, in the
## people's own instruments, bright and full for a victory (major, rising to the tonic) or
## slow and low for a defeat (minor, falling away).
static func compose_cadence(fac: String, won: bool) -> PackedFloat32Array:
	var arr: Dictionary = ARRANGEMENTS.get(fac, ARRANGEMENTS["ashwatch"])
	var step := 60.0 / (112.0 if won else 72.0) / 4.0
	var maj := [0, 4, 7]
	var mn := [0, 3, 7]
	var chords := [[50, maj], [55, maj], [57, maj], [50, maj]] if won else [[50, mn], [46, maj], [43, mn], [50, mn]]
	var buf := PackedFloat32Array()
	buf.resize(int((chords.size() * 16 * step + 1.5) * RATE))
	var leads := [arr["lead"]]
	if fac == "united":
		leads = ["brass", "choir", "woodwind", "fiddle"]
	for b in chords.size():
		var root: int = chords[b][0]
		var tones: Array = chords[b][1]
		var t0: float = b * 16 * step
		var notes: Array
		if b == 0:
			notes = motif_bar(0, root, tones)
		elif won:
			notes = [[0, 8, root + 12 + int(tones[1])], [8, 8, root + 12 + int(tones[2])]] if b < 3 else [[0, 16, root + 24]]
		else:
			notes = [[0, 8, root + 12 + int(tones[2])], [8, 8, root + 12 + int(tones[1])]] if b < 3 else [[0, 16, root + 12]]
		var last_bar := b == chords.size() - 1
		for nt in notes:
			var len: float = step * nt[1] * (1.0 if not last_bar else 1.6)
			for l in leads:
				play(buf, t0 + nt[0] * step, len, nt[2], l, 1.1 / sqrt(float(leads.size())))
		# The harmony under it, and a drum stroke on each chord (the last held longer).
		var held: float = step * 16 * (1.6 if last_bar else 1.0)
		for k in tones.size():
			play(buf, t0, held, root + int(tones[k]), arr["pad"], 0.6)
		play(buf, t0, held, root - 12, arr["under"], 0.6)
		_v(buf, t0, 0.5 if won else 0.8, 95.0 if won else 70.0, 35.0, "sine", 0.4 if won else 0.3, 1.4)
		if won and last_bar:
			_v(buf, t0, 1.4, 7000.0, 3500.0, "noise", 0.08, 1.0, 0.5, 1401)
	return buf
