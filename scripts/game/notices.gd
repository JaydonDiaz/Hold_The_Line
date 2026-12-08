extends RefCounted
## Threat notices: short warnings in the field's corner, from the event bus (a troop down,
## a veteran badly hurt, the castle or an objective hit, a breach, a boss or an elite on the
## field, a formation broken, an emplacement wrecked, a hazard). Kept readable in a big
## battle: each kind has its own cooldown, the same kind close together is told as one
## ("3 troops down"), and at most a few lines show at once, the least urgent dropped first.
## Part of the game controller: `main` is main.gd, which holds the battle's state.

var main
var lines: Array = []          # shown now: {"kind", "text", "t", "n", "urgency"}
var _cool := {}                # kind -> seconds before it may be told again
var enabled := true
const MAX_LINES := 4
const LIFE := 5.0
const MERGE := 3.0             # the same kind within this long: one line, counted
## kind -> [cooldown (s), urgency (higher stays), colour]
const KINDS := {
	"troop_down": [0.0, 2, Color(1.0, 0.55, 0.45)],
	"veteran_critical": [8.0, 3, Color(1.0, 0.6, 0.35)],
	"castle_hit": [15.0, 3, Color(1.0, 0.45, 0.35)],
	"objective_hit": [12.0, 3, Color(1.0, 0.45, 0.35)],
	"breach": [10.0, 4, Color(1.0, 0.35, 0.3)],
	"boss_arrived": [3.0, 5, Color(1.0, 0.75, 0.3)],
	"elite_arrived": [6.0, 3, Color(1.0, 0.8, 0.45)],
	"formation_broken": [6.0, 1, Color(0.85, 0.85, 1.0)],
	"emplacement_wrecked": [4.0, 2, Color(1.0, 0.6, 0.4)],
	"hazard": [10.0, 3, Color(0.7, 0.9, 1.0)],
	"achievement": [0.0, 4, Color(1.0, 0.85, 0.3)],
	"beacon_warn": [3.0, 3, Color(1.0, 0.82, 0.45)],
}


func _init(m) -> void:
	main = m
	for k in KINDS:
		main.events.on(k, func(d): _heard(k, d))


func _heard(kind: String, d: Dictionary) -> void:
	if not enabled or main.game_over or not main.started:
		return
	var text := _text(kind, d)
	if text == "":
		return
	# The same kind just told: counted on its line, not a new one.
	for l in lines:
		if l["kind"] == kind and l["t"] < MERGE and kind == "troop_down":
			l["n"] += 1
			l["text"] = "%d troops down" % l["n"]
			l["t"] = 0.0
			return
	if float(_cool.get(kind, 0.0)) > 0.0:
		return
	_cool[kind] = float(KINDS[kind][0])
	lines.append({"kind": kind, "text": text, "t": 0.0, "n": 1, "urgency": int(KINDS[kind][1])})
	while lines.size() > MAX_LINES:
		var least := 0
		for i in lines.size():
			if lines[i]["urgency"] < lines[least]["urgency"] or (lines[i]["urgency"] == lines[least]["urgency"] and lines[i]["t"] > lines[least]["t"]):
				least = i
		lines.remove_at(least)


func _text(kind: String, d: Dictionary) -> String:
	match kind:
		"troop_down":
			var w = d.get("unit")
			if w == null or not is_instance_valid(w) or w.soldier == null:
				return "A troop is down"
			return "%s is down!" % (w.soldier.name if w.soldier.veteran else w.data["name"])
		"veteran_critical":
			var w = d.get("unit")
			return "%s (%s) is badly hurt" % [w.soldier.name, w.soldier.rank_name()] if is_instance_valid(w) and w.soldier != null else ""
		"castle_hit":
			return "The castle is under attack"
		"objective_hit":
			var o = d.get("objective")
			return ("The %s is under attack" % o.label.to_lower()) if o != null and is_instance_valid(o) and "label" in o else "An objective is under attack"
		"breach":
			return "The line is breached: enemies at the gates!"
		"boss_arrived":
			return "%s takes the field!" % d.get("name", "A great foe")
		"elite_arrived":
			if d.has("title"):
				return "An elite %s joins the fight" % str(d["title"])
			var n: String = {"warlord": "A Warlord", "wyvern": "A Wyvern", "gravebinder": "A Gravebinder"}.get(d.get("kind", ""), "An elite foe")
			return "%s joins the fight" % n
		"formation_broken":
			return "A formation is broken"
		"emplacement_wrecked":
			var w = d.get("unit")
			return ("A %s is wrecked" % w.data["name"]) if w != null and is_instance_valid(w) else "An emplacement is wrecked"
		"hazard":
			return str(d.get("text", "Danger on the field"))
		"achievement":
			return "Achievement: %s" % d.get("name", "")
		"beacon_warn":
			return "Beacon: " + str(d.get("text", ""))
	return ""


func tick(delta: float) -> void:
	for k in _cool.keys():
		_cool[k] = maxf(0.0, _cool[k] - delta)
	for l in lines:
		l["t"] += delta
	lines = lines.filter(func(l): return l["t"] < LIFE)
