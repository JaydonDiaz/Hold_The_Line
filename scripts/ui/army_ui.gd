extends RefCounted
## The army's own bits of the HUD, kept out of hud.gd: the control-group bar down the field's
## right edge (each group's number, size, health and downed), the pause button and banner.
## Made by hud.gd (`hud.army`), refreshed with it each frame (only what changed is set).

const Forge = preload("res://scripts/ui/forge.gd")
const GROUP_W := 42.0
const GROUP_H := 36.0

var hud
var group_btns := {}       # n -> Button
var group_bars := {}       # n -> ColorRect (its troops' health)
var group_shown := {}      # n -> the state last drawn (so text is set only when it changes)
var add_btn: Button        # "+": the selection made the next free group (no keyboard needed)
var pause_btn: Button
var army_btn: Button
var view_btn: Button
var view_box: Control = null
var sandbox_btn: Button
var sandbox   # ui/sandbox_ui.gd
var pause_banner: Label
var scout_card: PanelContainer   # the scouts' report on the next wave, between waves
var scout_text: Label
var scout_btn: Button            # shows or hides it
var scout_open := true
var scout_key := []              # what the shown report was made for (made again only when that changes)
const SCOUT_W := 270.0
var notice_labels: Array = []    # the threat notices (game/notices.gd), newest at the bottom
var notice_shown := []


func _init(h) -> void:
	hud = h
	pause_btn = hud._button(hud, Vector2(0, 8), Vector2(GROUP_W, 26), "II")
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.tooltip_text = hud._keys("Tactical pause: the battle waits while you look things over and give orders [P]")
	pause_btn.visible = false
	army_btn = hud._button(hud, Vector2(0, 8), Vector2(GROUP_W, 26), "Army")
	army_btn.focus_mode = Control.FOCUS_NONE
	army_btn.visible = false
	hud._font_size(army_btn, "font_size", 11)
	army_btn.tooltip_text = hud._keys("Army overview: every troop, to filter, sort and select [I]")
	view_btn = hud._button(hud, Vector2(0, 8), Vector2(GROUP_W, 26), "View")
	view_btn.focus_mode = Control.FOCUS_NONE
	view_btn.visible = false
	hud._font_size(view_btn, "font_size", 11)
	view_btn.tooltip_text = hud._keys("Overlays: ranges, guard areas, auras, enemy routes, hazards, formations, threats [`: all on or off]")
	sandbox_btn = hud._button(hud, Vector2(0, 8), Vector2(GROUP_W + 20, 26), "Sandbox")
	sandbox_btn.focus_mode = Control.FOCUS_NONE
	sandbox_btn.visible = false
	hud._font_size(sandbox_btn, "font_size", 11)
	sandbox_btn.tooltip_text = "Custom waves (what, how many, how strong, from where, as a warband, in a blizzard; saved in slots) and test controls"
	sandbox = load("res://scripts/ui/sandbox_ui.gd").new(hud)
	pause_banner = hud._label(hud, Vector2(0, 46), Vector2(640, 30), Color(1.0, 0.9, 0.55), 22)
	pause_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_banner.text = "PAUSED  -  orders still work"
	hud._font_color(pause_banner, "font_outline_color", Color.BLACK)
	pause_banner.add_theme_constant_override("outline_size", 6)
	pause_banner.visible = false
	pause_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in range(1, 10):
		var b: Button = hud._button(hud, Vector2(0, 0), Vector2(GROUP_W, GROUP_H), str(n))
		b.focus_mode = Control.FOCUS_NONE
		b.visible = false
		hud._font_size(b, "font_size", 11)
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.position = Vector2(3, GROUP_H - 5)
		bar.size = Vector2(GROUP_W - 6, 3)
		b.add_child(bar)
		group_btns[n] = b
		group_bars[n] = bar
	scout_card = PanelContainer.new()
	scout_card.add_theme_stylebox_override("panel", Forge.box("bar"))
	scout_card.mouse_filter = Control.MOUSE_FILTER_PASS
	scout_card.visible = false
	scout_text = Label.new()
	scout_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scout_text.custom_minimum_size = Vector2(SCOUT_W - 16.0, 0)
	hud._font_size(scout_text, "font_size", 11)
	hud._font_color(scout_text, "font_color", Color(0.92, 0.9, 0.82))
	scout_card.add_child(scout_text)
	hud.add_child(scout_card)
	scout_btn = hud._button(hud, Vector2(0, 0), Vector2(64, 22), "Scouts")
	scout_btn.focus_mode = Control.FOCUS_NONE
	scout_btn.toggle_mode = true
	scout_btn.visible = false
	scout_btn.tooltip_text = "The scouts' report on the next wave: what they saw (better scouting tells you more)"
	scout_btn.pressed.connect(func(): scout_open = not scout_open)
	for i in 4:
		var l: Label = hud._label(hud, Vector2(8, 0), Vector2(300, 16), Color.WHITE, 12)
		hud._font_color(l, "font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 4)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.visible = false
		notice_labels.append(l)
	add_btn = hud._button(hud, Vector2(0, 0), Vector2(GROUP_W, 22), "+")
	add_btn.focus_mode = Control.FOCUS_NONE
	add_btn.visible = false
	add_btn.tooltip_text = "Make the selected troops a control group (or Ctrl+1-9)"


## Hooks the buttons up to this battle's controller.
func connect_main(main) -> void:
	pause_btn.pressed.connect(func(): main.modes.toggle_pause())
	army_btn.pressed.connect(func(): toggle_army(main))
	view_btn.pressed.connect(func(): toggle_view(main))
	sandbox_btn.pressed.connect(func(): sandbox.toggle(main))
	for n in group_btns:
		var b: Button = group_btns[n]
		b.pressed.connect(func(): main.groups.pick_group(n))
		b.gui_input.connect(func(ev):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				if ev.ctrl_pressed or ev.meta_pressed:
					main.orders.start_pick("rally", main.groups.control_group(n), n)
				else:
					main.groups.rally_group(n))
	add_btn.pressed.connect(func():
		for n in range(1, 10):
			if main.groups.control_group(n).is_empty():
				main.groups.assign_group(n)
				return)


func refresh(main) -> void:
	var on: bool = main.started and not main.game_over
	var right: float = hud.ui_w - GROUP_W - 6.0
	var top: float = hud.freeplay_bar_h() + 8.0 if main.freeplay else 8.0   # (under Freeplay's bar)
	pause_btn.visible = on
	pause_btn.position = Vector2(right, top)
	if pause_btn.text != (">" if main.modes.paused else "II"):
		pause_btn.text = ">" if main.modes.paused else "II"
	pause_banner.visible = on and main.modes.paused
	pause_banner.position = Vector2((hud.ui_w - pause_banner.size.x) / 2.0, hud.panel_top - 44.0)   # (at the foot of the field, out of the messages' way)
	var y := top + 32.0
	for n in group_btns:
		var b: Button = group_btns[n]
		var st: Array = main.groups.group_state(n) if on else [0, 0.0, 0, 0]
		b.visible = st[0] > 0
		if not b.visible:
			continue
		b.position = Vector2(right, y)
		y += GROUP_H + 4.0
		if group_shown.get(n, []) != st:
			group_shown[n] = st
			b.text = "%d · %d" % [n, st[0]] + ("\n%d down" % st[2] if st[2] > 0 else "")
			hud._font_size(b, "font_size", 10 if st[2] > 0 else 12)
			var bar: ColorRect = group_bars[n]
			bar.size.x = (GROUP_W - 6.0) * clampf(st[1], 0.0, 1.0)
			bar.color = Color(0.4, 0.9, 0.4) if st[1] > 0.6 else (Color(1.0, 0.8, 0.3) if st[1] > 0.3 else Color(1.0, 0.35, 0.3))
			b.tooltip_text = hud._keys("Group %d: %d troops, %d%% health%s%s.\nClick or [Shift+%d]: select (twice quickly: send its reserves in). [Ctrl+%d]: make the selection this group.\nRight-click: send it to its rally point; Ctrl+right-click: set one." % [
					n, st[0], roundi(st[1] * 100.0), (", %d downed" % st[2]) if st[2] > 0 else "", (", %d in reserve" % st[3]) if st[3] > 0 else "", n, n])
		var picked: bool = main.groups.selection() == main.groups.control_group(n)
		if b.button_pressed != picked:
			b.toggle_mode = true
			b.set_pressed_no_signal(picked)
	_refresh_scouts(main, on)
	_refresh_notices(main, on)
	_refresh_army(main, main.get_process_delta_time())
	army_btn.visible = on
	army_btn.position = Vector2(hud.ui_w - GROUP_W * 2.0 - 12.0, top)
	view_btn.visible = on
	view_btn.position = Vector2(hud.ui_w - GROUP_W * 3.0 - 18.0, top)
	sandbox_btn.visible = on and main.freeplay
	sandbox_btn.position = Vector2(hud.ui_w - GROUP_W * 4.0 - 44.0, top)
	if view_box != null and is_instance_valid(view_box):
		view_box.position = Vector2(hud.ui_w - view_box.size.x - 6.0, top + 30.0)
	var sel: Array = main.groups.selection() if on else []
	add_btn.visible = sel.size() >= 2 and not sel.all(func(w): return w.control_group > 0 and sel.all(func(o): return o.control_group == w.control_group))
	add_btn.position = Vector2(right, y)


## The scouts' report, between waves (the next wave's, made afresh only when it or the
## army changes); a button keeps it out of the way.
func _refresh_scouts(main, on: bool) -> void:
	var show: bool = on and not main.wave_active and not main.freeplay and not main.tutorial and not main.deploying
	var key := [main.wave, main.intel.level(), main.battlefield.get_warriors().size()] if show else []
	if show and key != scout_key:
		scout_key = key
		var lines: Array = main.intel.report()
		scout_text.text = "\n".join(lines)
		show = not lines.is_empty()
	elif show:
		show = scout_text.text != ""
	scout_btn.visible = show
	scout_btn.set_pressed_no_signal(scout_open)
	scout_card.visible = show and scout_open and not (army_box != null and is_instance_valid(army_box))   # (not over the Army list)
	var top := 40.0 if not hud.boss_bar.visible else 70.0
	scout_btn.position = Vector2(8, top)
	scout_card.position = Vector2(8, top + 26.0)
	scout_card.size = Vector2(SCOUT_W, 0)


## The threat notices, under the ability bar (below the scouts' card when that's up).
func _refresh_notices(main, on: bool) -> void:
	var ls: Array = main.notices.lines if on else []
	var top: float = 40.0 + (hud.freeplay_bar_h() if main.freeplay else 0.0) + (30.0 if hud.boss_bar.visible else 0.0) + (scout_card.size.y + 30.0 if scout_card.visible else 0.0)
	for i in notice_labels.size():
		var l: Label = notice_labels[i]
		if i >= ls.size():
			l.visible = false
			continue
		var n: Dictionary = ls[i]
		l.visible = true
		if l.text != n["text"]:
			l.text = n["text"]
			hud._font_color(l, "font_color", main.notices.KINDS[n["kind"]][2])
		l.position = Vector2(8, top + i * 17.0)
		l.modulate.a = clampf((main.notices.LIFE - float(n["t"])) / 1.0, 0.0, 1.0)


## On an end screen: a Battle report button (over the end screen's board), which opens it.
func add_report_button(main, won: bool) -> void:
	var b: Button = hud._button(hud, Vector2(0, 0), Vector2(200, 40), "Battle report")
	b.position = Vector2((hud.ui_w - 200.0) / 2.0, 220.0)
	b.tooltip_text = "Who did the most, the casualties and their causes, gold, promotions and deeds"
	b.pressed.connect(func(): show_report(main, won))
	report_btn = b


var report_btn: Button = null
var report_box: Control = null


func show_report(main, won: bool) -> void:
	if report_box != null and is_instance_valid(report_box):
		report_box.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.size = Vector2(hud.WIDTH, hud.HEIGHT)
	hud.add_child(dim)
	hud._center(dim)
	hud._bleed(dim)
	report_box = dim
	dim.color = Color(0, 0, 0, 0.9)
	var board := Panel.new()
	board.add_theme_stylebox_override("panel", Forge.box("bar"))
	board.position = Vector2(20, 24)
	board.size = Vector2(hud.WIDTH - 40, hud.HEIGHT - 48)
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.add_child(board)
	var head: Label = hud._label(dim, Vector2(0, 40), Vector2(hud.WIDTH, 36), Color(1, 0.85, 0.3), 26)
	head.text = "Battle report"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(40, 90)
	scroll.size = Vector2(hud.WIDTH - 80, hud.HEIGHT - 200)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dim.add_child(scroll)
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(hud.WIDTH - 100, 0)
	hud._font_size(body, "font_size", 15)
	hud._font_color(body, "font_color", Color(0.92, 0.9, 0.85))
	var text := ""
	for sec in main.stats.report(won):
		text += "%s\n" % sec[0].to_upper()
		for l in sec[1]:
			text += "   %s\n" % l
		text += "\n"
	body.text = text
	scroll.add_child(body)
	report_text = text
	var close: Button = hud._button(dim, Vector2((hud.WIDTH - 160) / 2.0, hud.HEIGHT - 96), Vector2(160, 44), "Close")
	close.pressed.connect(func(): dim.queue_free())


var report_text := ""


# --- Army overview -----------------------------------------------------------------------

## The army overview [I]: every troop on the field, to filter, sort and select. Filters:
## kind, rank, health, upgrade path, control group, order, what it's doing.
var army_box: Control = null
var army_list: VBoxContainer = null
var army_filters := {"kind": "", "rank": 0, "health": "", "path": "", "group": -1, "order": "", "status": ""}
var army_sort := "rank"
var _army_t := 0.0
const SORTS := ["rank", "health", "kills", "damage", "kind", "name"]


## A troop's state in a word: downed, falling back, in reserve, fighting, on the move, idle.
static func status_of(w) -> String:
	if w.down_timer > 0.0:
		return "downed"
	if w.retreating:
		return "retreating"
	if w.reserve:
		return "reserve"
	if w.target != null:
		return "fighting"
	if w.ordered or w.returning:
		return "moving"
	return "idle"


static func order_of(w) -> String:
	if w.reserve:
		return "reserve"
	if w.danger_mode == "fall_back":
		return "fall_back"
	return w.move_mode


## The troops shown for these filters, sorted.
static func army_rows(main, f: Dictionary, sort: String) -> Array:
	var out := []
	for w in main.battlefield.get_warriors():
		if w.wall_guard or w.summoned or w.clone_of != null or w.kind == "barricade" or w.is_emplacement():
			continue
		if f.get("kind", "") != "" and w.kind != f["kind"]:
			continue
		var rank: int = w.soldier.rank if w.soldier != null else 0
		if rank < int(f.get("rank", 0)):
			continue
		var hpf: float = w.hp / maxf(w.max_hp, 1.0)
		match f.get("health", ""):
			"hurt":
				if hpf >= 0.7 or w.down_timer > 0.0:
					continue
			"critical":
				if hpf >= 0.3 or w.down_timer > 0.0:
					continue
			"downed":
				if w.down_timer <= 0.0:
					continue
		if f.get("path", "") != "":
			var p := int(f["path"])
			if p >= w.tiers.size() or w.tiers[p] < 1:
				continue
		if int(f.get("group", -1)) >= 0 and w.control_group != int(f["group"]):
			continue
		if f.get("order", "") != "" and order_of(w) != f["order"]:
			continue
		if f.get("status", "") != "" and status_of(w) != f["status"]:
			continue
		out.append(w)
	var key := func(w):
		match sort:
			"rank":
				return -((w.soldier.xp if w.soldier != null else 0.0))
			"health":
				return w.hp / maxf(w.max_hp, 1.0) - (2.0 if w.down_timer > 0.0 else 0.0)
			"kills":
				return -float(w.soldier.stats["kills"]) if w.soldier != null else 0.0
			"damage":
				return -float(w.soldier.stats["damage"]) if w.soldier != null else 0.0
			"kind":
				return float(Data.WARRIORS.keys().find(w.kind))
		return 0.0
	if sort == "name":
		out.sort_custom(func(a, b): return (a.soldier.name if a.soldier != null else "") < (b.soldier.name if b.soldier != null else ""))
	else:
		out.sort_custom(func(a, b): return key.call(a) < key.call(b))
	return out


func toggle_army(main) -> void:
	if army_box != null and is_instance_valid(army_box):
		army_box.queue_free()
		army_box = null
		return
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", Forge.box("bar"))
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var w: float = minf(hud.ui_w - 16.0, 520.0)
	var h: float = clampf(hud.panel_top - 110.0, 300.0, 560.0)
	box.size = Vector2(w, h)
	box.position = Vector2((hud.ui_w - w) / 2.0, 90)
	hud.add_child(box)
	army_box = box
	var title: Label = hud._label(box, Vector2(10, 6), Vector2(w - 60, 22), Color(1, 0.85, 0.3), 16)
	title.text = "Army"
	var close: Button = hud._button(box, Vector2(w - 34, 6), Vector2(28, 24), "X")
	close.pressed.connect(func(): toggle_army(main))
	var medals: Button = hud._button(box, Vector2(w - 110, 6), Vector2(70, 24), "Medals")
	medals.tooltip_text = "Achievements: what you've earned (only for show) and what's still to earn"
	medals.pressed.connect(func(): show_medals(main))
	# Filters: dropdowns in two rows.
	var defs := [
		["kind", "Kind", [["", "Any kind"]] + _present_kinds(main)],
		["rank", "Rank", [[0, "Any rank"], [1, "Seasoned+"], [2, "Veteran+"], [3, "Elite+"], [4, "Legendary"]]],
		["health", "Health", [["", "Any health"], ["hurt", "Hurt"], ["critical", "Critical"], ["downed", "Downed"]]],
		["path", "Path", [["", "Any path"], ["0", "1st path"], ["1", "2nd path"], ["2", "3rd path"], ["3", "4th path"]]],
		["group", "Group", [[-1, "Any group"], [0, "No group"]] + range(1, 10).map(func(n): return [n, "Group %d" % n])],
		["order", "Order", [["", "Any order"], ["hold", "Hold"], ["guard", "Guard area"], ["free", "Free"], ["reserve", "Reserve"], ["fall_back", "Falls back"]]],
		["status", "Doing", [["", "Anything"], ["fighting", "Fighting"], ["idle", "Idle"], ["moving", "Moving"], ["retreating", "Retreating"], ["downed", "Downed"]]],
	]
	var fw := (w - 20.0) / 4.0
	for i in defs.size():
		var d: Array = defs[i]
		var ob := OptionButton.new()
		ob.position = Vector2(10 + (i % 4) * fw, 34 + (i / 4) * 30)
		ob.size = Vector2(fw - 4, 26)
		ob.focus_mode = Control.FOCUS_NONE
		hud._font_size(ob, "font_size", 11)
		for j in d[2].size():
			ob.add_item(str(d[2][j][1]), j)
			if d[2][j][0] == army_filters[d[0]]:
				ob.select(j)
		var field: String = d[0]
		var vals: Array = d[2].map(func(x): return x[0])
		ob.item_selected.connect(func(idx):
			army_filters[field] = vals[idx]
			_fill_army(main))
		box.add_child(ob)
	var sort_ob := OptionButton.new()
	sort_ob.position = Vector2(10 + 3 * fw, 64)
	sort_ob.size = Vector2(fw - 4, 26)
	sort_ob.focus_mode = Control.FOCUS_NONE
	hud._font_size(sort_ob, "font_size", 11)
	for j in SORTS.size():
		sort_ob.add_item("Sort: " + SORTS[j], j)
		if SORTS[j] == army_sort:
			sort_ob.select(j)
	sort_ob.item_selected.connect(func(idx):
		army_sort = SORTS[idx]
		_fill_army(main))
	box.add_child(sort_ob)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(10, 98)
	scroll.size = Vector2(w - 20, h - 150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	army_list = VBoxContainer.new()
	army_list.custom_minimum_size = Vector2(w - 34, 0)
	scroll.add_child(army_list)
	var all: Button = hud._button(box, Vector2(10, h - 42), Vector2(180, 32), "Select all shown")
	all.tooltip_text = "Select every troop this shows (then give them orders, or Ctrl+1-9 to make them a group)"
	all.pressed.connect(func():
		main.groups._set_group(army_rows(main, army_filters, army_sort))
		toggle_army(main))
	_fill_army(main)


func _present_kinds(main) -> Array:
	var ks := []
	for w in main.battlefield.get_warriors():
		if not w.is_emplacement() and not w.summoned and w.clone_of == null and not w.wall_guard and w.kind != "barricade" and not ks.has(w.kind):
			ks.append(w.kind)
	return ks.map(func(k): return [k, Data.WARRIORS[k]["name"]])


## The rows, afresh: one button per troop (click: select it).
func _fill_army(main) -> void:
	if army_list == null or not is_instance_valid(army_list):
		return
	for c in army_list.get_children():
		c.queue_free()
	var rows := army_rows(main, army_filters, army_sort)
	for w in rows:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 24)
		army_list.add_child(b)
		_row_cells(b, w)
		b.tooltip_text = "\n".join(hud.service_lines(w))
		var who = w
		b.pressed.connect(func():
			if is_instance_valid(who):
				main.groups._set_group([who]))
	if rows.is_empty():
		var l := Label.new()
		l.text = "No troops match."
		army_list.add_child(l)


## A row's columns: name, kind, rank, health, group, order, what it's doing.
const COLS := [150.0, 90.0, 70.0, 44.0, 30.0, 60.0, 60.0]
func _row_cells(b: Button, w) -> void:
	var s = w.soldier
	var cells := [s.name if s != null else w.data["name"], w.data["name"], s.rank_name() if s != null else "",
			"DOWN" if w.down_timer > 0.0 else "%d%%" % roundi(w.hp / maxf(w.max_hp, 1.0) * 100.0),
			("G%d" % w.control_group) if w.control_group > 0 else "", order_of(w).replace("_", " "), status_of(w)]
	var x := 6.0
	var hpf: float = w.hp / maxf(w.max_hp, 1.0)
	var room: float = b.get_parent().custom_minimum_size.x if b.get_parent() != null else 500.0
	for i in cells.size():
		if x + COLS[i] > room + 4.0:
			break   # (a narrow screen: the last columns are in its tip)
		var l := Label.new()
		l.text = cells[i]
		l.position = Vector2(x, 3)
		l.size = Vector2(COLS[i] - 4.0, 18)
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._font_size(l, "font_size", 11)
		var col := Color(0.92, 0.9, 0.85)
		if i == 2 and s != null and s.rank >= 4:
			col = Color(1.0, 0.82, 0.3)
		elif i == 3:
			col = Color(1.0, 0.4, 0.35) if w.down_timer > 0.0 or hpf < 0.3 else (Color(1.0, 0.8, 0.35) if hpf < 0.7 else Color(0.55, 0.95, 0.55))
		hud._font_color(l, "font_color", col)
		b.add_child(l)
		x += COLS[i]


func _row_text(w) -> String:
	var s = w.soldier
	var nm: String = s.name if s != null else w.data["name"]
	var rank: String = s.rank_name() if s != null else ""
	var hp := "DOWN" if w.down_timer > 0.0 else "%d%%" % roundi(w.hp / maxf(w.max_hp, 1.0) * 100.0)
	return "%-22s %-14s %-10s %5s  %s%s  %s" % [nm.substr(0, 22), w.data["name"], rank, hp,
			("G%d " % w.control_group) if w.control_group > 0 else "", order_of(w).replace("_", " "), status_of(w)]


## Each frame: the open overview's rows kept up to date (twice a second).
func _refresh_army(main, delta: float) -> void:
	if army_box == null or not is_instance_valid(army_box):
		return
	if not main.started or main.game_over:
		toggle_army(main)
		return
	_army_t -= delta
	if _army_t <= 0.0:
		_army_t = 0.5
		_fill_army(main)


const Data = preload("res://scripts/data/data.gd")


# --- Upgrade previews --------------------------------------------------------------------

var _preview_cache := {}   # "unit id:tiers:path" -> text


## What buying path p's next tier does to troop w's numbers, and the upgrades it'd leave:
## "If bought: Health 120 -> 162, Damage 16 -> 21 ... 2 of 6 upgrades left after". Worked out
## on a stand-in with the same upgrades and veterancy (never on the troop itself).
func upgrade_preview(w, p: int) -> String:
	var key := "%d:%s:%s:%d" % [w.get_instance_id(), str(w.tiers), str(w.mods.keys()), p]
	if _preview_cache.has(key):
		return _preview_cache[key]
	if _preview_cache.size() > 200:
		_preview_cache.clear()
	var t = w.get_script().new()
	t.mods = w.mods.duplicate(true)
	t.setup(w.kind, w.data, w.main, w.post)
	t.tiers = (w.tiers as Array).duplicate()
	t._apply_upgrades()
	var before := _numbers(t)
	t.tiers[p] += 1
	t._apply_upgrades()
	var after := _numbers(t)
	t.free()
	var bits := []
	for k in after:
		var a: float = before.get(k, 0.0)
		var b: float = after[k]
		if absf(a - b) > 0.01:
			bits.append("%s %s -> %s" % [k, _fmt(k, a), _fmt(k, b)])
	var left: int = w.MAX_UPGRADES - w.total_upgrades() - 1
	var notes := []
	if w.tiers[p] + 1 == 3:
		notes.append("Tier III: this becomes its look")
	if w.tiers[p] + 1 == 4:
		notes.append("Tier IV: this path's mastery")
	var out := "If bought: " + (", ".join(bits) if not bits.is_empty() else "its new ability (above)") + "."
	out += " %d of %d upgrades left after%s." % [left, w.MAX_UPGRADES, (" (" + "; ".join(notes) + ")") if not notes.is_empty() else ""]
	if left == 0:
		out += " That's its last: every other path stays where it is."
	var nxt: Array = (w.tiers as Array).duplicate()
	nxt[p] += 1
	var wakes: Dictionary = load("res://scripts/data/synergy_data.gd").for_unit(w.kind, nxt)
	if not wakes.is_empty() and wakes.get("id", "") != w.synergy.get("id", ""):
		out += " Wakes its crosspath synergy, %s: %s." % [wakes["name"], wakes["desc"]]
	_preview_cache[key] = out
	return out


static func _numbers(t) -> Dictionary:
	var n := {"Health": t.max_hp, "Damage": t.damage, "Attacks/s": 1.0 / maxf(t.cooldown, 0.05), "Range": t.attack_range,
			"Armour": t.armor * 100.0, "Speed": t.move_speed}
	if t.splash > 0.0:
		n["Splash"] = t.splash
	if t.song_radius > 0.0:
		n["Song reach"] = t.song_radius
	return n


static func _fmt(k: String, v: float) -> String:
	if k == "Attacks/s":
		return "%.2f" % v
	if k == "Armour":
		return "%d%%" % roundi(v)
	return str(roundi(v)) if absf(v - roundf(v)) < 0.05 or v >= 20.0 else "%.1f" % v


## The View button's list of overlays, each switched on or off.
func toggle_view(main) -> void:
	if view_box != null and is_instance_valid(view_box):
		view_box.queue_free()
		view_box = null
		return
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", Forge.box("bar"))
	var names: Array = main.drawing.OVERLAYS
	box.size = Vector2(190, 12 + names.size() * 26)
	hud.add_child(box)
	view_box = box
	for i in names.size():
		var k: String = names[i]
		var cb := CheckButton.new()
		cb.text = main.drawing.OVERLAY_NAMES[k]
		cb.position = Vector2(6, 6 + i * 26)
		cb.size = Vector2(178, 24)
		cb.focus_mode = Control.FOCUS_NONE
		hud._font_size(cb, "font_size", 11)
		cb.button_pressed = main.drawing.overlays.get(k, false)
		cb.toggled.connect(func(on):
			main.drawing.overlays[k] = on
			main.drawing.overlays_off = false)
		box.add_child(cb)


## The Medals board: every achievement, earned or not, and what each gives (only for show).
func show_medals(main) -> void:
	var AD = load("res://scripts/data/achievements_data.gd")
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.size = Vector2(hud.WIDTH, hud.HEIGHT)
	hud.add_child(dim)
	hud._center(dim)
	hud._bleed(dim)
	dim.color = Color(0, 0, 0, 0.9)
	var board := Panel.new()
	board.add_theme_stylebox_override("panel", Forge.box("bar"))
	board.position = Vector2(20, 24)
	board.size = Vector2(hud.WIDTH - 40, hud.HEIGHT - 48)
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.add_child(board)
	var head: Label = hud._label(dim, Vector2(0, 40), Vector2(hud.WIDTH, 36), Color(1, 0.85, 0.3), 26)
	head.text = "Medals  (%d of %d)" % [main.achieve.earned.size(), AD.LIST.size()]
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body: Label = hud._label(dim, Vector2(40, 90), Vector2(hud.WIDTH - 80, hud.HEIGHT - 200), Color(0.92, 0.9, 0.85), 14)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var t := ""
	for id in AD.LIST:
		var a: Dictionary = AD.LIST[id]
		t += "%s %s: %s\n      %s\n" % ["*" if main.achieve.has(id) else "-", a["name"], a["desc"], a["reward"] if main.achieve.has(id) else "(to earn)"]
	body.text = t
	medals_text = t
	var close: Button = hud._button(dim, Vector2((hud.WIDTH - 160) / 2.0, hud.HEIGHT - 96), Vector2(160, 44), "Close")
	close.pressed.connect(func(): dim.queue_free())


var medals_text := ""
