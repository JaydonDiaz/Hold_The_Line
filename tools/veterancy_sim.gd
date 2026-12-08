extends SceneTree
## Veterancy pacing: a mixed-army bot plays Classic (on into endless) and records every
## soldier's XP after each wave, to see how fast soldiers rank up in realistic play.
## Run from the project folder:
##   godot --headless --path . --fixed-fps 60 -s tools/veterancy_sim.gd -- [mode=normal] [seed=1] [set=0] [to=40]
##   set = which army mix (0-2, see SETS); to = the last wave to play
##   [keep]       the castle is mended whenever it's nearly down, so the run reaches `to`
##   [bonus=150]  extra gold after each wave (a player who builds better than this bot)
## (The simple bot alone falls around wave 8-12 on Normal: use keep and bonus to see wave 40.)
## Prints, per soldier still on record: "VS kind=.. id=.. hired=.. xp10=.. xp20=.. xp30=.. xp40=.. rank=.. fell=.."
## and "VR kind=.. id=.. r1=.. r2=.. r3=.. r4=.." (the wave each rank was reached, -1 never).
## Also prints "VJ {json}" per soldier: the raw deed amounts it earned by each wave cleared
## (before XP_BASE and XP_RULES), so other XP numbers can be tried offline on the same play.
## Uses no save: records_path is cleared, Classic never touches the campaign save.

const Data = preload("res://scripts/data/data.gd")
const VD = preload("res://scripts/data/veterancy_data.gd")
const MELEE_KINDS := ["swordsman", "pikeman", "martial", "assassin"]
# Army mixes: the order troops are hired (repeats once the list runs out).
const SETS := [
	["swordsman", "archer", "pikeman", "mage", "healer", "martial", "bard", "frost", "assassin", "alchemist", "swordsman", "archer", "healer", "mage"],
	["pikeman", "archer", "swordsman", "frost", "bard", "assassin", "healer", "alchemist", "martial", "mage", "pikeman", "archer", "bard", "frost"],
	["martial", "mage", "assassin", "archer", "healer", "swordsman", "alchemist", "bard", "pikeman", "frost", "martial", "healer", "archer", "alchemist"],
]
const MELEE_POSTS := [Vector2(320, 360), Vector2(160, 360), Vector2(480, 360), Vector2(80, 420), Vector2(560, 420), Vector2(240, 420), Vector2(400, 420),
		Vector2(240, 330), Vector2(400, 330), Vector2(320, 450), Vector2(160, 450), Vector2(480, 450), Vector2(80, 360), Vector2(560, 360),
		Vector2(120, 330), Vector2(520, 330)]
const RANGED_POSTS := [Vector2(320, 560), Vector2(160, 580), Vector2(480, 580), Vector2(240, 680), Vector2(400, 680), Vector2(80, 640), Vector2(560, 640),
		Vector2(320, 640), Vector2(160, 700), Vector2(480, 700), Vector2(240, 600), Vector2(400, 600), Vector2(80, 560), Vector2(560, 560),
		Vector2(240, 520), Vector2(400, 520)]
const MAX_WARRIORS := 28
# Path order per unit: the first goes to tier 4, the second to tier 2.
var PLANS := {"swordsman": [0, 1], "pikeman": [0, 1], "archer": [0, 2], "mage": [1, 2], "frost": [1, 2], "martial": [0, 1],
		"assassin": [0, 1], "healer": [0, 2], "bard": [0, 2], "alchemist": [2, 0]}

var main
var order: Array = []
var frames := 0
var buys := 0
var last_wave := 0
var to_wave := 40
var keep := false
var bonus := 0
var wave_frames := 0
var stalls := 0
var recs := {}    # soldier id -> {kind, hired, xp: {wave: xp}, raw: {wave: {deed: amount}}, ranks: [wave per rank], fell}


## The game's service, keeping count of every deed's raw amount as it goes by.
class Tally extends "res://scripts/game/service.gd":
	var raw := {}   # soldier id -> {deed: amount}, every deed offered

	func _earn(w, deed: String, amount: float) -> void:
		if amount > 0.0:
			var s = soldier_of(w)
			if s != null and s.veteran:
				var d: Dictionary = raw.get_or_add(s.id, {})
				d[deed] = float(d.get(deed, 0.0)) + amount
		super(w, deed, amount)


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	main.records_path = ""   # bot games don't count toward the player's best
	main.service = Tally.new(main)
	root.add_child(main)


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		var mode := "normal"
		var set_i := 0
		for a in OS.get_cmdline_user_args():
			if a.begins_with("mode="):
				mode = a.trim_prefix("mode=")
			elif a.begins_with("seed="):
				seed(int(a.trim_prefix("seed=")))
			elif a.begins_with("set="):
				set_i = int(a.trim_prefix("set="))
			elif a.begins_with("to="):
				to_wave = int(a.trim_prefix("to="))
			elif a.begins_with("bonus="):
				bonus = int(a.trim_prefix("bonus="))
			elif a == "keep":
				keep = true
		order = SETS[set_i % SETS.size()]
		main.setup.choose_mode(mode)
	if keep and main.castle_hp < main.castle_max * 0.3:
		main.castle_hp = main.castle_max
	_track()
	if not main.wave_active and not main.game_over and main.wave > last_wave:
		last_wave = main.wave
		_snapshot(main.wave)
		main.gold += bonus
		print("wave %2d cleared  castle %3d  gold %4d  warriors %d" % [main.wave, main.castle_hp, main.gold, main.battlefield.get_warriors().size()])
	if main.game_over or (not main.wave_active and main.wave >= to_wave):
		_report()
		print("RESULT: %s at wave %d, castle %d, stalls %d" % ["LOST" if main.game_over and not main.victory else "STOPPED", main.wave, main.castle_hp, stalls])
		return true
	if frames > 60 * 60 * 60 * 4:
		_report()
		print("RESULT: timed out at wave %d" % main.wave)
		return true
	if main.wave_active:
		wave_frames += 1
		if wave_frames > 60 * 300 and wave_frames % 60 == 0:
			# (a wave held up 5 minutes: a straggler stuck somewhere. Cleared, no credit to anyone.)
			stalls += 1
			for e in main.battlefield.get_enemies():
				e.queue_free()
	if not main.wave_active:
		wave_frames = 0
		_spend()
		main.waves.start_wave()
	return false


func _track() -> void:
	for w in main.battlefield.get_warriors():
		var s = w.soldier
		if s == null or not s.veteran:
			continue
		if not recs.has(s.id):
			recs[s.id] = {"kind": s.kind, "hired": main.wave, "xp": {}, "raw": {}, "ranks": [0, -1, -1, -1, -1], "fell": -1, "s": s}
		var r: Dictionary = recs[s.id]
		for i in range(1, 5):
			if s.rank >= i and r["ranks"][i] < 0:
				r["ranks"][i] = main.wave
	for id in recs:
		var r: Dictionary = recs[id]
		if r["fell"] < 0 and main.service.fallen.any(func(f): return int(f.get("id", -1)) == int(id)):
			r["fell"] = main.wave


func _snapshot(wave: int) -> void:
	for id in recs:
		var r: Dictionary = recs[id]
		if r["fell"] < 0:
			r["xp"][wave] = float(r["s"].xp)
			r["raw"][wave] = main.service.raw.get(id, {}).duplicate()


func _report() -> void:
	for id in recs:
		var r: Dictionary = recs[id]
		var s = r["s"]
		var parts := []
		for wv in [5, 10, 15, 20, 25, 30, 35, 40]:
			parts.append("xp%d=%d" % [wv, int(r["xp"].get(wv, -1.0))])
		print("VS kind=%s id=%d hired=%d %s rank=%d fell=%d final=%d dmg=%d heal=%d soak=%d kills=%d" % [r["kind"], id, r["hired"], " ".join(parts),
				s.rank, r["fell"], int(s.xp), int(s.stats["damage"]), int(s.stats["healed"]), int(s.stats["absorbed"]), int(s.stats["kills"])])
		print("VJ " + JSON.stringify({"kind": r["kind"], "id": id, "hired": r["hired"], "fell": r["fell"], "raw": r["raw"]}))
		print("VR kind=%s id=%d hired=%d r1=%d r2=%d r3=%d r4=%d fell=%d" % [r["kind"], id, r["hired"], r["ranks"][1], r["ranks"][2], r["ranks"][3], r["ranks"][4], r["fell"]])


func _spend() -> void:
	while true:
		var kind: String = order[buys % order.size()]
		var post = _free_post(MELEE_POSTS if MELEE_KINDS.has(kind) else RANGED_POSTS)
		for skip in order.size():   # (no room for this one: the next in the list that has room)
			if post != null:
				break
			buys += 1
			kind = order[buys % order.size()]
			post = _free_post(MELEE_POSTS if MELEE_KINDS.has(kind) else RANGED_POSTS)
		if main.battlefield.get_warriors().size() < MAX_WARRIORS and post != null:
			if main.gold < main.hiring.hire_cost(kind):
				return
			main.placing_type = kind
			main.hiring.hire_at(post)
			buys += 1
		else:
			var best = null
			var best_path := -1
			for w in main.battlefield.get_warriors():
				if not PLANS.has(w.kind):
					continue
				for path in PLANS[w.kind]:
					if w.path_state(path) == "ok":
						if best == null or w.upgrade_cost(path) < best.upgrade_cost(best_path):
							best = w
							best_path = path
						break
			if best == null or main.gold < best.upgrade_cost(best_path):
				return
			main.selected = best
			main.groups.upgrade_selected(best_path)


func _free_post(posts: Array):
	for p in posts:
		if main.hiring.can_post_at(p):
			return p
	return null
