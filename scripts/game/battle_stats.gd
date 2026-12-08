extends RefCounted
## The battle's statistics: what each kind of unit did (damage, kills, healing, revives),
## gold in and out, damage to the castle and objectives, casualties and what caused them.
## Each soldier's own share is on their record (troops/soldier.gd `battle`); this keeps the
## totals the post-battle report and the achievements read.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

var main
var by_kind := {}          # kind -> {"damage", "kills", "healed", "revives"}
var gold_in := 0
var gold_out := 0
var castle_damage := 0.0
var causes := {}           # what brought troops down -> [times downed, lost for good]
var formations := {}       # layout -> [damage turned aside, extra damage taken] while held
var downed := 0
var lost := 0
var _last_gold := -1


func _init(m) -> void:
	main = m


func add_kind(kind: String, stat: String, amount: float) -> void:
	var d: Dictionary = by_kind.get_or_add(kind, {})
	d[stat] = float(d.get(stat, 0.0)) + amount


func casualty_cause(cause: String, fell: bool) -> void:
	var c: Array = causes.get_or_add(cause, [0, 0])
	if fell:
		c[1] += 1
		lost += 1
	else:
		c[0] += 1
		downed += 1


## A held formation's cover on a blow: `saved` damage turned aside (negative: taken extra,
## from the side, or an area attack on a packed one).
func formation_effect(layout: String, saved: float) -> void:
	var f: Array = formations.get_or_add(layout, [0.0, 0.0])
	if saved >= 0.0:
		f[0] += saved
	else:
		f[1] -= saved


func castle_hit(amount: float) -> void:
	castle_damage += amount


## Each frame: gold that came in or went out since the last (not in Freeplay: its gold is endless).
func tick() -> void:
	if main.freeplay or not main.started:
		_last_gold = -1
		return
	if _last_gold >= 0:
		var d: int = main.gold - _last_gold
		if d > 0:
			gold_in += d
		elif d < 0:
			gold_out -= d
	_last_gold = main.gold


## The soldiers who did the most of `stat` this battle (records, living and fallen), best first.
func top(stat: String, n := 3, kinds: Array = []) -> Array:
	var rows := []
	for w in main.battlefield.get_warriors():
		if w.soldier != null and (kinds.is_empty() or kinds.has(w.kind)):
			rows.append([float(w.soldier.battle.get(stat, 0.0)), w.soldier.name, w.kind])
	rows = rows.filter(func(r): return r[0] >= 1.0)
	rows.sort_custom(func(a, b): return a[0] > b[0])
	return rows.slice(0, n)


## The post-battle report, as [heading, lines] sections: how it went, the troops who did
## most, support, casualties and what caused them, damage to the castle and objectives,
## gold, promotions and deeds. From the soldiers' records and the battle's tallies.
func report(won: bool) -> Array:
	var out := []
	var ws: Array = main.battlefield.get_warriors().filter(func(w): return w.soldier != null)
	var obj := 0.0
	for k in main.obj_hits:
		obj += float(main.obj_hits[k])
	out.append(["Overall", ["%s: %s" % ["Victory" if won else "Defeat", rating(won)],
			"Waves held: %d" % main.waves.waves_survived(),
			"Troops downed: %d, lost for good: %d" % [downed, lost],
			"Castle damage taken: %d%s" % [roundi(castle_damage), ("   Objectives: %d" % roundi(obj)) if obj > 0.0 else ""],
			"Gold earned: %d, spent: %d" % [gold_in, gold_out]]])
	var best := []
	var by_xp := ws.filter(func(w): return w.soldier.veteran and w.soldier.battle_xp >= 1.0)
	by_xp.sort_custom(func(a, b): return a.soldier.battle_xp > b.soldier.battle_xp)
	for w in by_xp.slice(0, 3):
		best.append("%s (%s): %d XP" % [w.soldier.name, w.data["name"], roundi(w.soldier.battle_xp)])
	if not best.is_empty():
		out.append(["Most effective", best])
	var dmg := []
	for r in top("damage", 3):
		dmg.append("%s (%s): %d damage" % [r[1], Data.WARRIORS[r[2]]["name"], roundi(r[0])])
	if not dmg.is_empty():
		out.append(["Highest damage", dmg])
	var sup := []
	for r in top("healed", 2):
		sup.append("%s: %d healed" % [r[1], roundi(r[0])])
	for r in top("revives", 2):
		sup.append("%s: %d revived" % [r[1], roundi(r[0])])
	if not sup.is_empty():
		out.append(["Support", sup])
	var kinds := []
	var ks: Array = by_kind.keys()
	ks.sort_custom(func(a, b): return float(by_kind[a].get("damage", 0.0)) > float(by_kind[b].get("damage", 0.0)))
	for k in ks.slice(0, 6):
		var d: Dictionary = by_kind[k]
		kinds.append("%s: %d damage, %d kills%s" % [Data.WARRIORS.get(k, {}).get("name", k), roundi(d.get("damage", 0.0)), roundi(d.get("kills", 0.0)),
				(", %d healed" % roundi(d["healed"])) if d.get("healed", 0.0) >= 1.0 else ""])
	if not kinds.is_empty():
		out.append(["By kind of unit", kinds])
	var fm := []
	for k in formations:
		fm.append("%s: turned aside %d damage%s" % [Formation.NAMES.get(k, k), roundi(formations[k][0]),
				(", took %d extra (flanks, area attacks)" % roundi(formations[k][1])) if formations[k][1] >= 1.0 else ""])
	if not fm.is_empty():
		out.append(["Formations", fm])
	var cas := []
	var cs: Array = causes.keys()
	cs.sort_custom(func(a, b): return causes[a][0] + causes[a][1] > causes[b][0] + causes[b][1])
	for c in cs.slice(0, 4):
		cas.append("%s: %d downed%s" % [c, causes[c][0], (", %d lost" % causes[c][1]) if causes[c][1] > 0 else ""])
	for rec in main.service.fallen.slice(0, 5):
		cas.append("Fallen: %s, %s (%s), wave %d" % [rec["name"], Data.WARRIORS.get(rec["kind"], {}).get("name", rec["kind"]),
				VD.RANKS[VD.rank_of(float(rec["xp"]))]["name"], int(rec["wave"])])
	if not cas.is_empty():
		out.append(["Casualties", cas])
	var promo := []
	for p in main.service.promotions.slice(-6):
		promo.append("%s (%s) rose to %s" % [p[0], Data.WARRIORS.get(p[1], {}).get("name", p[1]), VD.RANKS[p[2]]["name"]])
	if not promo.is_empty():
		out.append(["Promotions", promo])
	var deeds := []
	for w in ws:
		for d in w.soldier.battle_deeds:
			if not d.begins_with("First kill"):
				deeds.append("%s: %s" % [w.soldier.name, d])
	if not deeds.is_empty():
		out.append(["Deeds", deeds.slice(0, 6)])
	return out


## A word for how the battle went.
func rating(won: bool) -> String:
	if not won:
		return "the line was broken" if lost > 0 else "overwhelmed"
	if lost == 0 and downed == 0 and castle_damage <= 0.0:
		return "flawless"
	if lost == 0:
		return "decisive"
	return "hard-won" if lost <= 3 else "costly"


const Data = preload("res://scripts/data/data.gd")
const VD = preload("res://scripts/data/veterancy_data.gd")
const Formation = preload("res://scripts/troops/formation.gd")
