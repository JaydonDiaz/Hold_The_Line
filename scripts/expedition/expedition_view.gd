extends Control
## The Expedition's screen between battles (spec section 21): the road, from the start at
## the bottom to the boss at the top, every place with what it is, how dangerous and what it
## promises; the gold, the army and the relics; a stop's choices; and the summary at the end.
## Built in code on the HUD's helpers (`hud`), 640 x 1040 like the campaign map.

signal battle(node_id: String)
signal menu
signal sound(name: String)

const ED = preload("res://scripts/expedition/expedition_data.gd")
const RD = preload("res://scripts/data/relics_data.gd")
const Data = preload("res://scripts/data/data.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const VD = preload("res://scripts/data/veterancy_data.gd")

const W := 640.0
const H := 1040.0
const MAP_TOP := 172.0
const MAP_BOTTOM := 650.0
const PANEL_Y := 700.0
const CHOICE_H := 50.0
const NODE_R := 22.0

var hud
var trip                  # the Expedition (expedition.gd)
var selected := ""       # the place picked on the road
var panel: Control       # what's under the road: the place picked, a stop's choices, the army...
var head: Label
var node_buttons := {}   # node id -> Button
var t := 0.0
var showing := "road"    # "road", "army", "relics", "summary"


func setup(h, e) -> void:
	hud = h
	trip = e
	size = Vector2(W, H)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.11, 0.14)
	bg.size = size
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.show_behind_parent = true   # (under the road this draws)
	add_child(bg)
	var title: Label = hud._label(self, Vector2(0, 14), Vector2(W, 40), Color(1, 0.85, 0.4), 30)
	title.text = "Expedition"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head = hud._label(self, Vector2(16, 56), Vector2(W - 32, 50), Color(0.9, 0.9, 0.9), 15)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bx := 16.0
	for b in [["Army", "army"], ["Relics", "relics"], ["Road", "road"], ["Main menu", "menu"]]:
		var btn: Button = hud._button(self, Vector2(bx, 102), Vector2(146, 38), b[0])
		var key: String = b[1]
		btn.pressed.connect(func(): _tab(key))
		bx += 154.0
	for id in trip.run["route"]["nodes"]:
		var n: Dictionary = trip.node(id)
		var b := Button.new()
		b.flat = true
		b.size = Vector2(NODE_R * 2, NODE_R * 2)
		b.position = node_pos(id) - Vector2(NODE_R, NODE_R)
		b.tooltip_text = ED.NODES[n["kind"]]["name"]
		b.pressed.connect(func(): pick(id))
		var icon := TextureRect.new()
		icon.texture = Sprites.frames(ED.NODES[n["kind"]]["look"])[0]
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.size = Vector2(34, 34)
		icon.position = Vector2(5, 3)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icon)
		add_child(b)
		node_buttons[id] = b
	refresh()


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


## Where place `id` is drawn: its column up the screen, spread across it.
func node_pos(id: String) -> Vector2:
	var n: Dictionary = trip.node(id)
	var cols: Array = trip.run["route"]["cols"]
	var col: Array = cols[int(n["col"])]
	var y := MAP_BOTTOM - (MAP_BOTTOM - MAP_TOP) * float(n["col"]) / float(cols.size() - 1)
	var x := W * (float(n["row"]) + 0.5) / float(col.size())
	return Vector2(x, y)


func _draw() -> void:
	if showing != "road":
		return
	var nodes: Dictionary = trip.run["route"]["nodes"]
	var next: Array = trip.next_nodes()
	for id in nodes:
		for l in nodes[id]["links"]:
			var walked: bool = trip.run["done"].has(id) and (trip.run["done"].has(l) or trip.run["at"] == l)
			draw_line(node_pos(id), node_pos(l), Color(1, 0.85, 0.4, 0.9) if walked else Color(1, 1, 1, 0.18), 4.0 if walked else 2.0)
	for id in nodes:
		var n: Dictionary = nodes[id]
		var c: Color = ED.NODES[n["kind"]]["color"]
		var p := node_pos(id)
		if trip.run["done"].has(id):
			c = c.darkened(0.55)
		elif not next.has(id):
			c = c.darkened(0.3)
		draw_circle(p, NODE_R + 3.0, Color(0.05, 0.04, 0.06))
		draw_circle(p, NODE_R, c)
		if next.has(id):
			draw_arc(p, NODE_R + 6.0 + sin(t * 4.0) * 2.0, 0, TAU, 32, Color(1, 1, 0.7), 3.0)
		if id == selected:
			draw_arc(p, NODE_R + 11.0, 0, TAU, 32, Color(1, 1, 1), 2.0)
		if id == trip.run["at"]:
			draw_circle(p + Vector2(0, -NODE_R - 10), 6.0, Color(1, 0.3, 0.3))
		for i in int(ED.NODES[n["kind"]]["risk"]):
			draw_circle(p + Vector2(-10 + i * 10, NODE_R + 8), 3.5, Color(1, 0.4, 0.35))


# --- The panels ---------------------------------------------------------------------------

func refresh() -> void:
	var r: Dictionary = trip.run
	var hurt: int = (r["army"] as Array).filter(func(a): return a.get("injured", false) or float(a.get("hp", 1.0)) < 0.5).size()
	head.text = "Gold %d     Army %d%s     Relics %d/%d     %s" % [int(r["gold"]), (r["army"] as Array).size(),
			" (%d hurt)" % hurt if hurt > 0 else "", (r["relics"] as Array).size(), RD.MAX_HELD, Data.DIFFICULTIES[r["difficulty"]]["name"]]
	for id in node_buttons:
		node_buttons[id].visible = showing == "road"
		node_buttons[id].disabled = not trip.can_go(id) and id != selected
	if panel != null:
		panel.queue_free()
	panel = Control.new()
	panel.position = Vector2(0, PANEL_Y if showing == "road" else MAP_TOP)
	if showing == "road" and r["over"] == "" and not r["pending"].is_empty():
		panel.position.y = minf(PANEL_Y, H - 48.0 - trip.pending_offer().size() * CHOICE_H)   # (room for every choice)
	panel.size = Vector2(W, H - panel.position.y)
	add_child(panel)
	if r["over"] != "":
		showing = "summary"
		panel.position.y = MAP_TOP
		_summary()
	elif showing == "army":
		_army()
	elif showing == "relics":
		_relics()
	elif not r["pending"].is_empty():
		_choices()
	elif selected != "":
		_place()
	else:
		var l: Label = hud._label(panel, Vector2(20, 20), Vector2(W - 40, 60), Color(0.85, 0.85, 0.85), 17)
		l.text = "Choose where to go next: a glowing place on the road." if trip.run["at"] != "" else "The road begins. Choose where to go first."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	queue_redraw()


func _tab(key: String) -> void:
	if key == "menu":
		menu.emit()
		return
	if trip.run["over"] != "":
		return
	showing = key
	refresh()


func pick(id: String) -> void:
	if not trip.run["pending"].is_empty():
		return
	selected = id
	sound.emit("click")
	refresh()


## The place picked: what it is, how dangerous, what it promises; Go if it's on the way.
func _place() -> void:
	var n: Dictionary = trip.node(selected)
	var d: Dictionary = ED.NODES[n["kind"]]
	var name: Label = hud._label(panel, Vector2(20, 6), Vector2(W - 40, 34), d["color"], 24)
	name.text = d["name"]
	var txt: Label = hud._label(panel, Vector2(20, 42), Vector2(W - 40, 110), Color(0.9, 0.9, 0.9), 16)
	var lines := [d["text"], "Danger: %s     Promise: %s" % [["none", "some", "high", "great"][int(d["risk"])], d["reward"]]]
	if trip.is_battle(selected):
		lines.append("A battle of %d waves." % ED.waves(int(n["col"]), n["kind"]))
	txt.text = "\n".join(lines)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if trip.can_go(selected):
		var go: Button = hud._button(panel, Vector2(W / 2 - 110, 200), Vector2(220, 56), "To battle" if trip.is_battle(selected) else "Go there")
		go.pressed.connect(func(): go_to(selected))


## Goes to place `id`: a battle starts; anywhere else, its choices come up.
func go_to(id: String) -> void:
	if not trip.can_go(id):
		return
	selected = ""
	if trip.is_battle(id):
		trip.run["at"] = id
		trip.save()
		battle.emit(id)
		return
	trip.enter(id)
	sound.emit("place")
	refresh()


## A stop's choices (or a won battle's relics).
func _choices() -> void:
	var p: Dictionary = trip.run["pending"]
	var kind: String = trip.node(p["node"])["kind"] if p.get("kind", "") == "event" else "relic"
	var d: Dictionary = ED.NODES[kind]
	var back := ColorRect.new()   # (the choices may reach up over the start of the road)
	back.color = Color(0.12, 0.11, 0.14, 0.94)
	back.size = panel.size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(back)
	var name: Label = hud._label(panel, Vector2(20, 4), Vector2(W - 40, 32), d["color"], 22)
	name.text = d["name"] if p.get("kind", "") == "event" else "Spoils: choose a relic"
	var y := 40.0
	for o in trip.pending_offer():
		var cost := int(o.get("cost", 0))
		var label: String = o["label"] + ("  (%d gold)" % cost if cost > 0 else "")
		var b: Button = hud._button(panel, Vector2(20, y), Vector2(W - 40, CHOICE_H - 4.0), "")
		var top: Label = hud._label(b, Vector2(10, 2), Vector2(W - 60, 22), Color(1, 0.9, 0.6), 15)
		top.text = label
		var sub: Label = hud._label(b, Vector2(10, 24), Vector2(W - 60, 20), Color(0.85, 0.85, 0.85), 12)
		sub.text = o.get("text", "")
		var taken: bool = (p.get("taken", []) as Array).has(o["key"]) and not o.get("again", false)
		b.disabled = taken or cost > int(trip.run["gold"])
		var key: String = o["key"]
		b.pressed.connect(func(): choose(key))
		y += CHOICE_H


func choose(key: String) -> void:
	var why: String = trip.choose(key)
	if why != "":
		hud.show_message(why)
		return
	sound.emit("coin" if key.begins_with("buy") or key.begins_with("hire") else "click")
	refresh()


## The army: every soldier, their rank, upgrades and health.
func _army() -> void:
	var l: Label = hud._label(panel, Vector2(20, 0), Vector2(W - 40, H - MAP_TOP - 20), Color(0.9, 0.9, 0.9), 14)
	var lines := []
	for rec in trip.run["army"]:
		var s: Dictionary = rec.get("soldier", {})
		var ups := 0
		for x in rec.get("tiers", []):
			ups += int(x)
		lines.append("%s%s  %s, %d upgrade%s, %d%% health%s" % [Data.WARRIORS[rec["kind"]]["name"], " \"%s\"" % s["name"] if s.get("name", "") != "" else "",
				VD.RANKS[VD.rank_of(float(s.get("xp", 0.0)))]["name"], ups, "" if ups == 1 else "s", roundi(float(rec.get("hp", 1.0)) * 100.0),
				"  (injured)" if rec.get("injured", false) else ""])
	l.text = "Your army\n\n" + ("\n".join(lines) if not lines.is_empty() else "No one left.")


## The relics: what each does, and leaving one behind (to make room).
func _relics() -> void:
	var y := 0.0
	var title: Label = hud._label(panel, Vector2(20, y), Vector2(W - 40, 30), Color(1, 0.85, 0.4), 20)
	title.text = "Relics carried (%d of %d)" % [(trip.run["relics"] as Array).size(), RD.MAX_HELD]
	y += 36.0
	for id in trip.run["relics"]:
		var r: Dictionary = RD.RELICS[id]
		var l: Label = hud._label(panel, Vector2(20, y), Vector2(W - 170, 58), RD.RARITY_COLORS[r["rarity"]], 15)
		l.text = "%s (%s)\n%s" % [r["name"], r["rarity"], r["text"]]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var b: Button = hud._button(panel, Vector2(W - 140, y + 6), Vector2(120, 40), "Leave it")
		var rid: String = id
		b.pressed.connect(func():
			trip.drop_relic(rid)
			refresh())
		y += 66.0
	if (trip.run["relics"] as Array).is_empty():
		var l: Label = hud._label(panel, Vector2(20, y), Vector2(W - 40, 30), Color(0.8, 0.8, 0.8), 15)
		l.text = "None yet: elite battles, shrines, merchants and finds give them."


## The end of the expedition: how it went, kept in the records.
func _summary() -> void:
	for id in node_buttons:
		node_buttons[id].visible = false
	if not trip.run.get("recorded", false):
		trip.keep_record(hud.get_parent().records_path)
		if trip.run["over"] == "won":
			hud.get_parent().achieve.grant("expedition")
		trip.run["recorded"] = true
		trip.save()
	var title: Label = hud._label(panel, Vector2(0, 0), Vector2(W, 44), Color(1, 0.85, 0.3) if trip.run["over"] == "won" else Color(1, 0.45, 0.4), 32)
	title.text = "The expedition is won!" if trip.run["over"] == "won" else "The expedition is over"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var l: Label = hud._label(panel, Vector2(24, 56), Vector2(W - 48, 560), Color(0.9, 0.9, 0.9), 15)
	l.text = "\n".join(trip.summary_lines())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var b: Button = hud._button(panel, Vector2(W / 2 - 110, 640), Vector2(220, 56), "Main menu")
	b.pressed.connect(func(): menu.emit())
