extends RefCounted
## Freeplay's sandbox panel (game/custom_waves.gd): the custom wave editor (what comes, how
## many, how strong, where from, how quickly, as a warband or not, in a blizzard or not;
## saved and loaded in three slots) and the test controls (promote, restore, hold foes still).

const Forge = preload("res://scripts/ui/forge.gd")
const Data = preload("res://scripts/data/data.gd")
const EliteData = preload("res://scripts/data/elites_data.gd")
const VD = preload("res://scripts/data/veterancy_data.gd")

var hud
var box: Panel = null
var rows: VBoxContainer = null
var slot := "1"


func _init(h) -> void:
	hud = h


func toggle(main) -> void:
	if box != null and is_instance_valid(box):
		box.queue_free()
		box = null
		return
	var c = main.custom
	var w: float = minf(hud.ui_w - 16.0, 560.0)
	box = Panel.new()
	box.add_theme_stylebox_override("panel", Forge.box("bar"))
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.size = Vector2(w, 506)
	box.position = Vector2((hud.ui_w - w) / 2.0, 60)
	hud.add_child(box)
	var title: Label = hud._label(box, Vector2(10, 6), Vector2(w - 60, 22), Color(1, 0.85, 0.3), 16)
	title.text = "Sandbox: custom wave"
	var close: Button = hud._button(box, Vector2(w - 34, 6), Vector2(28, 24), "X")
	close.pressed.connect(func(): toggle(main))
	rows = VBoxContainer.new()
	rows.position = Vector2(10, 34)
	rows.size = Vector2(w - 20, 250)
	box.add_child(rows)
	_fill(main)
	var y := 292.0
	var add: Button = hud._button(box, Vector2(10, y), Vector2(110, 28), "Add foes")
	add.pressed.connect(func():
		c.add_entry()
		_fill(main))
	var iv := SpinBox.new()
	iv.min_value = 0.1
	iv.max_value = 5.0
	iv.step = 0.1
	iv.value = c.interval
	iv.prefix = "every"
	iv.suffix = "s"
	iv.position = Vector2(128, y)
	iv.size = Vector2(130, 28)
	iv.value_changed.connect(func(v): c.interval = v)
	box.add_child(iv)
	var wb := CheckButton.new()
	wb.text = "As a warband"
	wb.button_pressed = c.warband
	wb.position = Vector2(266, y)
	wb.toggled.connect(func(on): c.warband = on)
	hud._font_size(wb, "font_size", 12)
	box.add_child(wb)
	var bz := CheckButton.new()
	bz.text = "Blizzard"
	bz.button_pressed = c.blizzard
	bz.position = Vector2(410, y)
	bz.toggled.connect(func(on): c.blizzard = on)
	hud._font_size(bz, "font_size", 12)
	box.add_child(bz)
	y += 36.0
	var slots := OptionButton.new()
	for s in ["1", "2", "3"]:
		slots.add_item("Slot " + s)
	slots.select(["1", "2", "3"].find(slot))
	slots.position = Vector2(10, y)
	slots.size = Vector2(90, 28)
	slots.item_selected.connect(func(i): slot = ["1", "2", "3"][i])
	box.add_child(slots)
	var sv: Button = hud._button(box, Vector2(106, y), Vector2(80, 28), "Save")
	sv.pressed.connect(func():
		c.save(slot)
		hud.show_message("Custom wave saved in slot " + slot))
	var ld: Button = hud._button(box, Vector2(192, y), Vector2(80, 28), "Load")
	ld.pressed.connect(func():
		if c.load_slot(slot):
			toggle(main)
			toggle(main)
		else:
			hud.show_message("Nothing saved in slot " + slot))
	var go: Button = hud._button(box, Vector2(w - 130, y), Vector2(120, 28), "Send wave")
	go.pressed.connect(func(): c.send())
	y += 44.0
	var test: Label = hud._label(box, Vector2(10, y), Vector2(200, 20), Color(1, 0.85, 0.3), 13)
	test.text = "Testing"
	y += 22.0
	var rank := OptionButton.new()
	for r in VD.RANKS:
		rank.add_item(r["name"])
	rank.position = Vector2(10, y)
	rank.size = Vector2(110, 28)
	box.add_child(rank)
	var pr: Button = hud._button(box, Vector2(126, y), Vector2(130, 28), "Promote")
	pr.tooltip_text = "Give the selected troops this rank (and its Legendary passive at Legendary): select them first"
	pr.pressed.connect(func(): c.promote(main.groups.selection(), rank.selected))
	var rs: Button = hud._button(box, Vector2(262, y), Vector2(130, 28), "Heal all")
	rs.tooltip_text = "Revive the downed and heal everyone"
	rs.pressed.connect(func(): c.restore_all())
	var hs := CheckButton.new()
	hs.text = "Hold foes still"
	hs.button_pressed = c.hold_still
	hs.position = Vector2(400, y)
	hs.toggled.connect(func(on): c.set_hold_still(on))
	hud._font_size(hs, "font_size", 12)
	box.add_child(hs)
	y += 36.0
	# The battlefield: a region's ground to try (its terrain on), or the open meadow.
	var fl: Label = hud._label(box, Vector2(10, y + 4), Vector2(90, 20), Color(0.9, 0.85, 0.7), 12)
	fl.text = "Battlefield"
	var field := OptionButton.new()
	var all: Array = c.fields()
	for f in all:
		field.add_item(f[1])
	field.select(maxi(all.map(func(f): return f[0]).find(c.field), 0))
	field.position = Vector2(100, y)
	field.size = Vector2(220, 28)
	field.tooltip_text = "Fight on a region's map with its terrain: fire, boulders, thickets, sacred ground, carts, floodgates, ledges, drawbridges, rifts, falling towers"
	field.item_selected.connect(func(i): c.set_field(all[i][0]))
	box.add_child(field)


## The entry rows afresh: kind, how many, level, where from, and a remove button.
func _fill(main) -> void:
	for ch in rows.get_children():
		ch.queue_free()
	var c = main.custom
	var kinds: Array = Data.ENEMIES.keys()
	for i in c.entries.size():
		var e: Dictionary = c.entries[i]
		var row := HBoxContainer.new()
		var k := OptionButton.new()
		for kind in kinds:
			k.add_item(_name(kind))
		k.select(kinds.find(e["kind"]))
		k.custom_minimum_size = Vector2(140, 26)
		k.item_selected.connect(func(j): e["kind"] = kinds[j])
		row.add_child(k)
		for f in [["count", 1, c.MAX_COUNT, "x"], ["level", 1, 60, "lvl "]]:
			var sb := SpinBox.new()
			sb.min_value = f[1]
			sb.max_value = f[2]
			sb.value = e[f[0]]
			sb.prefix = f[3]
			sb.custom_minimum_size = Vector2(90, 26)
			var field: String = f[0]
			sb.value_changed.connect(func(v): e[field] = int(v))
			row.add_child(sb)
		var at := OptionButton.new()
		for p in c.PLACES:
			at.add_item(p.capitalize())
		at.select(c.PLACES.find(e["at"]))
		at.custom_minimum_size = Vector2(90, 26)
		at.item_selected.connect(func(j): e["at"] = c.PLACES[j])
		row.add_child(at)
		# An elite modifier for the whole entry (one that doesn't suit the kind is left off).
		var el := OptionButton.new()
		var ids: Array = [""] + EliteData.ELITES.keys()
		for id in ids:
			el.add_item("Plain" if id == "" else EliteData.ELITES[id]["name"])
		el.select(maxi(ids.find(str(e.get("elite", ""))), 0))
		el.custom_minimum_size = Vector2(100, 26)
		el.tooltip_text = "Elite modifier"
		el.item_selected.connect(func(j): e["elite"] = ids[j])
		row.add_child(el)
		var rm := Button.new()
		rm.text = "x"
		rm.pressed.connect(func():
			c.entries.erase(e)
			_fill(main))
		row.add_child(rm)
		rows.add_child(row)


static func _name(kind: String) -> String:
	var n: String = Data.ENEMIES[kind].get("name", "")
	if n != "":
		return n
	var W = load("res://scripts/game/waves.gd")
	return W.FOE_HINTS[kind][0] if W.FOE_HINTS.has(kind) else kind.capitalize()
