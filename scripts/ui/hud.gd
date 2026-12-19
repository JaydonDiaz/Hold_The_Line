extends CanvasLayer
## Bottom panel (stats, hire buttons, selected warrior), wave messages and end screen.

signal hire_pressed(kind: String)
signal start_wave_pressed
signal upgrade_pressed(path: int)
signal sell_pressed
signal target_pressed
signal orders_pressed
signal song_pressed
signal back_pressed
signal climb_pressed
signal speed_pressed
signal auto_pressed
signal restart_pressed
signal battle_again(key: String)
signal action_pressed
signal contract_pressed   # the Free Cities: sign the contract on offer
signal merc_pressed       # ...hire sellswords
signal menu_confirmed
signal mode_chosen(mode: String)
signal freeplay_level_changed(step: int)
signal freeplay_spawn_pressed(kind: String)
signal freeplay_clear_pressed
signal castle_pressed(path: int)
signal ability_pressed(key: String)
signal repair_pressed(chunk: int)
signal power_pressed(key: String)
signal reinforce_pressed(key: String)   # an allied faction's reinforcement (game/alliance.gd)
signal group_kind_pressed(kind: String)
signal count_pressed          # the hire count: 1, 3 or 5 at a click
signal sell_all_confirmed     # the player's said yes to selling the selected group
signal campaign_retry
signal campaign_map

const Wardrobe = preload("res://scripts/game/wardrobe.gd")
const Clutter = preload("res://scripts/game/clutter.gd")
const Codex = preload("res://scripts/game/codex.gd")
const SynergyData = preload("res://scripts/data/synergy_data.gd")
const Forge = preload("res://scripts/ui/forge.gd")
const Data = preload("res://scripts/data/data.gd")
const Warrior = preload("res://scripts/troops/warrior.gd")
const Sprites = preload("res://scripts/art/sprites.gd")
const Maps = preload("res://scripts/campaign/maps.gd")
const AllianceData = preload("res://scripts/data/alliance_data.gd")
const Portraits = preload("res://scripts/campaign/portraits.gd")
const CD = preload("res://scripts/data/campaign_data.gd")
const MapViewer = preload("res://scripts/ui/map_viewer.gd")
const TitleScene = preload("res://scripts/art/title_scene.gd")
const WorldMap = preload("res://scripts/campaign/world_map.gd")
const Scenarios = preload("res://scripts/mission/scenarios.gd")
const Story = preload("res://scripts/campaign/story.gd")
const Cutscene = preload("res://scripts/campaign/cutscene.gd")
const ArmyUI = preload("res://scripts/ui/army_ui.gd")
var army   # the control-group bar, pause, and the army's other panels (ui/army_ui.gd)
const LOCKED_TINT := Color(1, 1, 1, 0.4)
const PATH_KEYS := ["Q", "W", "E", "R"]
const TOP := 768.0
# The panel's tabs: key, label, hotkey.
# (The castle's own upgrades come up when the castle is clicked, not on a tab.)
const TABS := [["troops", "Troops", "Z"], ["emplacements", "Emplacements", "X"],
		["abilities", "Abilities", "V"], ["repair", "Repair", "B"]]
var TAB_W := 108.0
var CONTENT_X := 126.0   # the tabs' contents start right of the tab column
var CONTENT_Y := 50.0
var CONTENT_H := 128.0
const WIDTH := 640.0
const HEIGHT := 1040.0

var gold_label: Label
var lives_label: Label
var wave_label: Label
var speed_btn: Button
var auto_btn: Button
var start_btn: Button
var hire_buttons := {}
var tab_buttons := {}     # "troops" / "emplacements" / "abilities" / "repair"
var castle_cards := []    # the castle's upgrade paths, shown when the castle is clicked
var ability_buttons := {} # the Abilities tab: ability -> its buy / use button
var repair_buttons := []  # the Repair tab: one per Data.REPAIR_CHUNKS
var group_buttons := {}   # a selected group: troop kind -> its button (portrait and count)
var group_shown := ""      # the group's make-up the buttons were laid out for
var champion_buttons := {}    # each champion -> their button, after the reinforcements: send them out, then their ability
var reinforce_buttons := {}   # each reinforcement -> its button, on a row under the ability bar (campaign)
var power_buttons := {}   # each ability -> its button on the bar in the top-left corner of the field
var hire_tab := "troops"
var last_placing := ""
var info_label: Label
var path_cards := []   # one dict of controls per upgrade path
var sell_btn: Button         # Sell (a troop), Sell all (a group), or Rebuy (a grave)
var count_btn: Button        # how many a click hires: x1, x3, x5 [N]
var sell_dim: ColorRect = null   # the "Sell all?" question, while it's up
var target_btn: Button
var song_btn: Button   # a Bard's switch for the eight-Bard song (only while all eight instruments are out)
var climb_btn: Button  # a Tower's crew: come down out of it
var back_btn: Button   # a touchscreen's way back from a troop to the hire tabs (in a wave a tap on the ground sends it there)
var message_label: Label
var message_tween: Tween
var foe_card: Panel = null   # a new kind of foe on the field (see show_foe), and the ones waiting their turn
var foe_queue: Array = []
var mode_screen: ColorRect
var title_scene: Control   # the castle scene behind the mode cards (changes as cards are hovered)
var hard_label: Label       # shows the difficulty, unless it's Normal (in the campaign: the mission)
var status_label: Label
var action_btn: Button
var contract_btn: Button   # the Free Cities: sign the contract on offer (contracts.gd)...
var merc_btn: Button       # ...and hire sellswords
var world_map: Control = null   # the campaign map, while it's up
var story: Control = null       # a story scene, while one is playing
var classic_map := ""      # the battlefield picked for Classic ("" = the open meadow)
var battlefields = null    # Classic's battlefield viewer, while it's up
var scene_music := ""       # while a cutscene is up, the music it wants (main plays it)
const VILLAINS := ["ogre", "marshal", "unbound"]   # speakers whose lines play as cutscenes of their own
var mode_title: Label
var mode_sub: Label
var mode_cards := []            # the title screen's cards now showing
var mode_banners := []          # ...and the wide buttons over the main menu's (Continue, the Daily Siege)
var daily_back := "challenges2" # where Back goes from the Daily Siege's page: where it was opened from
var hire_meta := {}         # kind -> [label, hotkey number, rows] to rebuild hire button text
var price_mult := 1.0
var price_step := 1         # prices are rounded to this many gold (5 on Hard)
var picking := false        # a difficulty card was clicked and its animation is playing
var freeplay_level_label: Label
var freeplay_spawn_buttons := {}
var boss_bar: Control       # the Ogre King's health, across the top of the field
var boss_fill: ColorRect
var boss_name: Label
var compact := false       # a phone (a tall, narrow screen): the HUD drawn larger (ui_scale), laid out narrower
var touch := false         # a touchscreen (a phone, even one laid out as a desktop): no mouse or keys, so the help speaks of taps (see touch_text)
var ui_scale := 1.0
var ui_h := HEIGHT          # the screen's height in HUD units
var panel_top := TOP        # where the bottom panel starts, in HUD units
var ui_w := WIDTH           # screen width the HUD is laid out for (wider on a wide screen; see layout)
var panel: Panel
var menu_btn: Button
var menu_dim: ColorRect = null   # the Menu's "Return to the menu?" box, while it's up
var tabs_box := {}          # hire tab -> its buttons are laid out by _layout_hire
var centered := []          # 640-wide overlays kept in the middle of the screen
var freeplay_bar: Panel
var freeplay_page := 0           # which page of the foe buttons is showing
var freeplay_prev: Button
var freeplay_next: Button
const FREEPLAY_BAR_H := 54.0      # Freeplay's bar along the top, one row (what sits under it moves down)
const FREEPLAY_TWO_ROWS_UNDER := 560.0   # narrower than this (a phone): the foes get a row of their own
const FREEPLAY_ICON := 46.0       # each foe button: square, the picture large enough to tell apart
var freeplay_clear: Button
var hover_card: PanelContainer   # description of the unit under the mouse
var hover_style: StyleBox
var hover_title: Label
var hover_sub: Label
var hover_body: Label
var hover_since := 0       # when the hover card last came up (a phone puts it away by itself)
var hover_kind := ""        # hire button the card is showing, or "" (field units are shown by main)
const CARD_W := 300.0
const HOVER_ON_PHONE_MS := 3500


func _ready() -> void:
	panel = Panel.new()
	panel.add_theme_stylebox_override("panel", Forge.box("bar"))
	panel.position = Vector2(0, TOP)
	panel.size = Vector2(WIDTH, _panel_h())
	add_child(panel)

	# What you have: a small caption ("GOLD") over the figure in big numerals.
	gold_label = _stat_label(Vector2(12, 8), 104.0, Color(1, 0.8, 0.32))
	lives_label = _stat_label(Vector2(122, 8), 108.0, Color(1, 0.5, 0.42))
	wave_label = _stat_label(Vector2(236, 8), 100.0, Color(0.72, 0.82, 1.0))
	menu_btn = _button(panel, Vector2(342, 8), Vector2(58, 34), "Menu")
	menu_btn.tooltip_text = "Leave this game and go back to mode select"
	menu_btn.pressed.connect(show_menu_confirm)
	speed_btn = _button(panel, Vector2(404, 8), Vector2(42, 34), "1x")
	_font_size(speed_btn, "font_size", 14)
	speed_btn.tooltip_text = "Change game speed [F]"
	speed_btn.pressed.connect(func(): speed_pressed.emit())
	auto_btn = _button(panel, Vector2(450, 8), Vector2(56, 34), "Auto")
	_font_size(auto_btn, "font_size", 14)
	auto_btn.toggle_mode = true
	auto_btn.tooltip_text = "Auto-play: start each wave by itself a few seconds after the last one is cleared [A]"
	auto_btn.pressed.connect(func(): auto_pressed.emit())
	start_btn = _button(panel, Vector2(510, 8), Vector2(118, 34), "Start Wave 1")
	_font_size(start_btn, "font_size", 14)
	start_btn.theme_type_variation = "ForgePrimary"
	start_btn.tooltip_text = "Send the next wave [Space]"
	start_btn.pressed.connect(func(): start_wave_pressed.emit())

	# The tabs down the left: hiring troops and emplacements, then the castle's own
	# upgrades, its abilities and repairs.
	for i in TABS.size():
		var t: Array = TABS[i]
		var tb := _button(panel, Vector2(12, CONTENT_Y + i * 42.0), Vector2(TAB_W, 38), "%s  [%s]" % [t[1], t[2]])
		_fit_text(tb, 14, TAB_W - 16.0)
		tb.tooltip_text = "Show %s [%s]  (Tab cycles through the tabs)" % [t[1].to_lower(), t[2]]
		tb.toggle_mode = true
		tb.pressed.connect(func(): show_tab(t[0]))
		tab_buttons[t[0]] = tb
	count_btn = _button(panel, Vector2(12, CONTENT_Y + TABS.size() * 42.0), Vector2(TAB_W, 34), "x1  [N]")
	count_btn.tooltip_text = "How many one click on the field hires: 1, 3 or 5, posted together round the click, as many as you can afford [N]"
	count_btn.pressed.connect(func(): count_pressed.emit())
	for t in ["troops", "emplacements"]:
		for kind in tab_kinds(t):
			var b := _button(panel, Vector2.ZERO, Vector2(10, 10), "")
			b.clip_text = true
			_setup_hire_button(b, kind, Data.WARRIORS[kind])

	for p in Data.CASTLE_PATHS.size():
		var card := _path_card(panel, p)
		card["button"].pressed.disconnect(card["button"].pressed.get_connections()[0]["callable"])
		card["button"].pressed.connect(func(): castle_pressed.emit(p))
		castle_cards.append(card)
	for key in Data.ABILITIES:
		var ab := _button(panel, Vector2.ZERO, Vector2(10, 10), "")
		var col: Color = Data.ABILITIES[key]["color"]
		ab.icon = _power_icon(key, 3)
		ab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ab.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		_font_color(ab, "font_color", col)
		_font_color(ab, "font_hover_color", col.lightened(0.3))
		_font_color(ab, "font_disabled_color", Color(col, 0.45))
		ab.pressed.connect(func(): ability_pressed.emit(key))
		ab.mouse_entered.connect(func(): _show_ability_card(key, ab))
		ab.mouse_exited.connect(func():
			if hover_kind == "ability:" + key:
				hide_hover())
		ability_buttons[key] = ab
	for i in Data.REPAIR_CHUNKS.size():
		var rb := _button(panel, Vector2.ZERO, Vector2(10, 10), "")
		_font_color(rb, "font_color", Color(0.55, 1.0, 0.55))
		_font_color(rb, "font_hover_color", Color(0.75, 1.0, 0.75))
		rb.pressed.connect(func(): repair_pressed.emit(i))
		repair_buttons.append(rb)
	for key in Data.ABILITIES:
		power_buttons[key] = _power_button(key)
	for key in AllianceData.REINFORCEMENTS:
		reinforce_buttons[key] = _reinforce_button(key)
	for id in AllianceData.CHAMPIONS:
		champion_buttons[id] = _champion_button(id)
	for kind in tab_kinds("troops"):
		var gb := _button(panel, Vector2.ZERO, Vector2(10, 10), "")
		gb.icon = Sprites.troop_icon(kind)
		gb.expand_icon = true
		gb.add_theme_constant_override("icon_max_width", 40)
		_font_color(gb, "font_color", Data.WARRIORS[kind]["color"])
		gb.tooltip_text = "Click: keep only these.  Shift+click: drop these from the selection."
		gb.visible = false
		gb.pressed.connect(func(): group_kind_pressed.emit(kind))
		group_buttons[kind] = gb

	for p in PATH_KEYS.size():
		path_cards.append(_path_card(panel, p))

	info_label = _label(panel, Vector2(CONTENT_X, 186), Vector2(500, 76), Color(0.9, 0.9, 0.85), 15)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sell_btn = _button(panel, Vector2(526, 212), Vector2(102, 48), "Sell")
	sell_btn.tooltip_text = "Sell for 60% of everything spent on this unit [S]"
	sell_btn.theme_type_variation = "ForgePrimary"
	sell_btn.pressed.connect(func(): sell_pressed.emit())
	target_btn = _button(panel, Vector2(414, 212), Vector2(106, 48), "")
	_font_size(target_btn, "font_size", 12)
	target_btn.tooltip_text = ("This unit's orders [O]: which enemy it picks, how firmly it sticks to it,\n"
			+ "and how far from its post it may go to fight.\n"
			+ "T: next target priority.  M: Hold / Guard area / Free.  D: draw a guard area.")
	target_btn.pressed.connect(func(): orders_pressed.emit())
	song_btn = _button(panel, Vector2(326, 212), Vector2(84, 48), "")
	_font_size(song_btn, "font_size", 12)
	song_btn.tooltip_text = "Every instrument is on the field: play the Bards' song between waves, or not [G]"
	song_btn.pressed.connect(func(): song_pressed.emit())
	climb_btn = _button(panel, Vector2(234, 212), Vector2(84, 48), "Climb\ndown [L]")
	_font_size(climb_btn, "font_size", 12)
	climb_btn.tooltip_text = "Come down out of the tower, to its foot [L]"
	climb_btn.visible = false
	back_btn = _button(panel, Vector2(142, 212), Vector2(84, 48), "Back")
	_font_size(back_btn, "font_size", 14)
	back_btn.tooltip_text = "Let it go: back to hiring"
	back_btn.visible = false
	back_btn.pressed.connect(func(): back_pressed.emit())
	climb_btn.pressed.connect(func(): climb_pressed.emit())

	message_label = _label(self, Vector2(0, 20), Vector2(WIDTH, 40), Color.WHITE, 28)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_font_color(message_label, "font_outline_color", Color.BLACK)
	message_label.add_theme_constant_override("outline_size", 6)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # long warnings take two lines
	message_label.size.y = 80
	message_label.modulate.a = 0.0

	boss_bar = Control.new()
	boss_bar.position = Vector2(120, 64)
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.visible = false
	add_child(boss_bar)
	boss_name = _label(boss_bar, Vector2(0, 0), Vector2(400, 22), Color(1, 0.8, 0.35), 16)
	boss_name.text = "THE OGRE KING"
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_font_color(boss_name, "font_outline_color", Color.BLACK)
	boss_name.add_theme_constant_override("outline_size", 4)
	var back := ColorRect.new()
	back.color = Color(0.1, 0.05, 0.05, 0.85)
	back.position = Vector2(0, 24)
	back.size = Vector2(400, 12)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.add_child(back)
	boss_fill = ColorRect.new()
	boss_fill.color = Color(0.85, 0.2, 0.15)
	boss_fill.position = Vector2(2, 26)
	boss_fill.size = Vector2(396, 8)
	boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.add_child(boss_fill)

	hard_label = _label(self, Vector2(WIDTH - 340, 6), Vector2(330, 24), Color(1, 0.4, 0.35), 16)
	hard_label.text = "HARD MODE"
	hard_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_font_color(hard_label, "font_outline_color", Color.BLACK)
	hard_label.add_theme_constant_override("outline_size", 4)
	hard_label.visible = false
	# How the battle stands, for rules that say (objectives left, enemies through).
	status_label = _label(self, Vector2(WIDTH - 340, 30), Vector2(330, 44), Color(1, 0.95, 0.8), 14)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # (a long one goes onto a second line)
	_font_color(status_label, "font_outline_color", Color.BLACK)
	status_label.add_theme_constant_override("outline_size", 4)
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label.visible = false
	# A battle's own order (Fighting Retreat: Fall back), over the field's top-left corner.
	action_btn = _button(self, Vector2(10, 44), Vector2(170, 40), "")
	_font_size(action_btn, "font_size", 15)
	action_btn.tooltip_text = "[Y]"
	action_btn.visible = false
	action_btn.pressed.connect(func(): action_pressed.emit())
	contract_btn = _button(self, Vector2(10, 44), Vector2(250, 32), "")
	_font_size(contract_btn, "font_size", 13)
	contract_btn.visible = false
	contract_btn.pressed.connect(func(): contract_pressed.emit())
	merc_btn = _button(self, Vector2(10, 80), Vector2(250, 32), "")
	_font_size(merc_btn, "font_size", 13)
	merc_btn.visible = false
	merc_btn.pressed.connect(func(): merc_pressed.emit())

	_make_hover_card()
	army = ArmyUI.new(self)
	layout(WIDTH)


## Lays the HUD out for a screen w wide (in game pixels; 640 in a normal window).
## The bottom panel spans the whole width: the counters on the left, the wave
## buttons on the right, and the hire buttons, upgrade cards and info spread
## across; overlays stay 640 wide in the middle.
func layout(w: float, h := HEIGHT, phone := false) -> void:
	compact = phone
	# On a phone the HUD is drawn half as large again, in a narrower space: the field keeps
	# the top of the screen (TOP game pixels), and the panel all the rest of it.
	# (Never so large that the panel gets less than its 410: on a phone only just tall enough
	# for this, many an Android in its browser, the text under the buttons was cut off.)
	ui_scale = clampf((h - TOP) / 410.0, 0.9, 1.6) if phone else 1.0
	scale = Vector2(ui_scale, ui_scale)
	ui_w = w / ui_scale if phone else maxf(w, WIDTH)
	ui_h = h / ui_scale if phone else HEIGHT
	panel_top = TOP / ui_scale if phone else TOP
	panel.position = Vector2(0, panel_top)
	panel.size = Vector2(ui_w, _panel_h())
	_layout_bar()
	for p in path_cards.size():
		_layout_card(path_cards[p], p)
	_layout_hire()
	if orders_box != null and orders_box.size.x != ui_w:
		_open_orders(orders_main, orders_units)   # laid out afresh for the new width
	message_label.size.x = ui_w
	boss_bar.position.x = (ui_w - 400.0) / 2.0
	hard_label.position.x = ui_w - 340
	status_label.position.x = ui_w - 340
	for c in centered:
		if is_instance_valid(c):
			_place_centered(c)
	_place_battlefields()
	if freeplay_bar:
		_layout_freeplay()


func _panel_h() -> float:
	return ui_h - panel_top


## The top of the panel (the figures and the battle's buttons), the tabs, and where the
## tabs' contents go. On a phone: the figures on a row of their own, the buttons under
## them, the tabs across, and everything under those.
func _layout_bar() -> void:
	if compact:
		var bw := (ui_w - 24.0 - 3 * 6.0) / 4.0
		for i in 4:
			var b: Button = [menu_btn, speed_btn, auto_btn, start_btn][i]
			b.position = Vector2(12 + i * (bw + 6), 46)
			b.size = Vector2(bw, 38)
		var sw := (ui_w - 24.0) / 3.0
		for i in 3:
			var l: Label = [gold_label, lives_label, wave_label][i]
			l.position = Vector2(12 + i * sw, 14)
			l.size.x = sw - 4
			(l.get_meta("cap") as Label).position = Vector2(12 + i * sw, 6)
		var count_w := 58.0
		TAB_W = (ui_w - 24.0 - 4 * 6.0 - count_w) / 4.0
		var tabs := TABS.map(func(t): return t[0])
		for i in tabs.size():
			var tb: Button = tab_buttons[tabs[i]]
			tb.text = (TABS[i][1] as String).replace("Emplacements", "Emplace")   # (before its size: see _row)
			_fit_text(tb, 15, TAB_W - 14.0)
			tb.position = Vector2(12 + i * (TAB_W + 6), 92)
			tb.size = Vector2(TAB_W, 34)
		count_btn.position = Vector2(12 + tabs.size() * (TAB_W + 6), 92)
		count_btn.size = Vector2(count_w, 34)
		_font_size(count_btn, "font_size", 15)
		CONTENT_X = 12.0
		CONTENT_Y = 134.0
		CONTENT_H = 156.0
		ORDERS_TOP = 90.0
		sell_btn.size = Vector2(130, 50)
		target_btn.size = Vector2(130, 50)
		song_btn.size = Vector2(110, 50)
		var y := _panel_h() - 60.0
		sell_btn.position = Vector2(ui_w - 142, y)
		target_btn.position = Vector2(ui_w - 280, y)
		song_btn.position = Vector2(12, y)
		climb_btn.size = Vector2(110, 50)
		climb_btn.position = Vector2(130, y)
		for b in [sell_btn, target_btn, song_btn, climb_btn]:
			_font_size(b, "font_size", 15)
	else:
		menu_btn.position = Vector2(ui_w - 298, 8)
		speed_btn.position = Vector2(ui_w - 236, 8)
		auto_btn.position = Vector2(ui_w - 190, 8)
		start_btn.position = Vector2(ui_w - 130, 8)
		for i in 3:
			var l: Label = [gold_label, lives_label, wave_label][i]
			var x: float = [12.0, 122.0, 236.0][i]
			l.position = Vector2(x, 16)
			(l.get_meta("cap") as Label).position = Vector2(x, 8)
		TAB_W = 108.0
		var tabs := TABS.map(func(t): return t[0])
		for i in tabs.size():
			var tb: Button = tab_buttons[tabs[i]]
			tb.text = _keys("%s  [%s]" % [TABS[i][1], TABS[i][2]])
			_fit_text(tb, 14, TAB_W - 16.0)
			tb.position = Vector2(12, 50 + i * 42.0)
			tb.size = Vector2(TAB_W, 38)
		count_btn.position = Vector2(12, 50 + tabs.size() * 42.0)
		count_btn.size = Vector2(TAB_W, 34)
		_font_size(count_btn, "font_size", 14)
		CONTENT_X = 126.0
		CONTENT_Y = 50.0
		CONTENT_H = 128.0
		ORDERS_TOP = 46.0
		sell_btn.size = Vector2(102, 48)
		target_btn.size = Vector2(106, 48)
		song_btn.size = Vector2(84, 48)
		sell_btn.position = Vector2(ui_w - 114, 212)
		target_btn.position = Vector2(ui_w - 226, 212)
		song_btn.position = Vector2(ui_w - 314, 212)
		climb_btn.size = Vector2(84, 48)
		climb_btn.position = Vector2(ui_w - (406 if song_btn.visible else 314), 212)
		_font_size(sell_btn, "font_size", 16)
		for b in [target_btn, song_btn]:
			_font_size(b, "font_size", 12)


## Shrinks a button's font from `size` until its text fits `room`.
## A button's margins either side of its text (its box's, and a little to spare).
func _inner_margin(b: Button) -> float:
	var style: StyleBox = b.get_theme_stylebox("normal")
	return style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT) + 4.0


func _fit_text(b: Button, size: int, room: float) -> void:
	while size > 9 and Forge.font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
		size -= 1
	_font_size(b, "font_size", size)


## Hire buttons: one row (name over price) for up to six, two rows of shorter
## buttons for more (the ten troops go five and five). Wide buttons show the
## unit's picture too.
func _layout_hire() -> void:
	var avail := ui_w - CONTENT_X - 12.0
	var font := ThemeDB.fallback_font
	for t in ["troops", "emplacements"]:
		var kinds := tab_kinds(t)
		var rows := 1 if kinds.size() <= 6 else 2   # (ten troops: two rows of five, roomier than ten thin boxes)
		var per_row := ceili(kinds.size() / float(rows))
		var w := (avail - 6.0 * (per_row - 1)) / per_row
		if rows == 1:
			w = minf(w, 82.0 if avail < 600.0 else 180.0)
		else:
			w = minf(w, 260.0)   # (on a wide screen, not stretched so far the name drifts off its picture)
		var h := CONTENT_H if rows == 1 else (CONTENT_H - 6.0) / 2.0
		var with_icon := w >= 110.0
		var icon_w := 48.0 if rows == 1 else 40.0
		for i in kinds.size():
			var kind: String = kinds[i]
			var d: Dictionary = Data.WARRIORS[kind]
			# The room the name really has: the button less its padding, and less the
			# picture and the gap after it when there is one.
			var style: StyleBox = hire_buttons[kind].get_theme_stylebox("normal")
			var room := w - style.get_margin(SIDE_LEFT) - style.get_margin(SIDE_RIGHT) - 4.0
			if with_icon:
				room -= icon_w + hire_buttons[kind].get_theme_constant("h_separation")
			var price := _price_text(d)
			var font_size := 15 if with_icon else (13 if w >= 80.0 else 12)
			var label: String = d["name"]
			var key := str((i + 1) % 10)   # (the tenth's key is 0)
			var text := "%s  %s [%s]" % [label, price, key]
			if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
				# Names too wide for the button go on two lines (e.g. "Martial / Artist").
				label = label.replace(" ", "\n")
			text = "%s\n%s  [%s]" % [label, price, key] if not (compact or touch) else "%s\n%s" % [label, price]
			# Then anything still too wide gets a smaller font until it fits.
			var widest := 0.0
			for line in (label + "\n%s  [%s]" % [price, key]).split("\n"):
				widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
			while widest > room and font_size > 9:
				widest *= (font_size - 1.0) / font_size
				font_size -= 1
			# And the lines (name, maybe on two, then the price) have to fit its height.
			var lines := label.count("\n") + 2
			var tall := h - style.get_margin(SIDE_TOP) - style.get_margin(SIDE_BOTTOM)
			while lines * font.get_height(font_size) > tall and font_size > 11:
				font_size -= 1
			var b: Button = hire_buttons[kind]
			b.position = Vector2(CONTENT_X + (i % per_row) * (w + 6), CONTENT_Y + (i / per_row) * (h + 6))
			b.size = Vector2(w, h)
			b.text = text
			_font_size(b, "font_size", font_size)
			var mounted := Sprites.MOUNT_CREW.has(kind)
			b.icon = (Sprites.mount_icon(kind) if mounted else Sprites.troop_icon(kind)) if with_icon else null
			# The mounted towers' pictures are drawn big and shrunk smoothly onto the button.
			b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if mounted else CanvasItem.TEXTURE_FILTER_PARENT_NODE
			b.expand_icon = with_icon
			b.add_theme_constant_override("icon_max_width", int(icon_w))
			hire_meta[kind] = [label, key, 1]
	# The castle's tabs share the same space: four path cards, a button per ability,
	# a button per repair size.
	for p in castle_cards.size():
		_layout_card(castle_cards[p], p)   # laid out like a unit's upgrade cards
	var slot := _row(ability_buttons.values(), avail, 1000.0)
	# Tall buttons (one row) show the icon over the name; short ones (two rows) beside it,
	# smaller on a phone so the names fit beside it. All the names one size: the largest
	# at which every one fits across (Thunderstrike the longest).
	var tall: bool = slot.y >= 100.0
	var size := 13 if slot.x >= 96.0 else 12
	for key in ability_buttons:
		var ab: Button = ability_buttons[key]
		ab.icon = _power_icon(key, 2 if compact and not tall else 3)
		ab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if tall else HORIZONTAL_ALIGNMENT_LEFT
		ab.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if tall else VERTICAL_ALIGNMENT_CENTER
		var room := slot.x - _inner_margin(ab)
		if not tall:
			room -= ab.icon.get_width() + ab.get_theme_constant("h_separation")
		while size > 9 and Forge.font.get_string_size(Data.ABILITIES[key]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
			size -= 1
	for ab in ability_buttons.values():
		_font_size(ab, "font_size", size)
	# (Laid out again now they show what they will: a button can't be made smaller than its
	# text and icon need, so sized while it still had its icon over its name, or a longer
	# text, it stayed that big, over its neighbour.)
	_row(ability_buttons.values(), avail, 1000.0)
	# The repairs: two by two on a phone (four across left their words too small), and their
	# words a size smaller where the longest wouldn't fit across a button.
	var repair_min := 150.0 if compact else 92.0
	slot = _row(repair_buttons, avail, 1000.0, repair_min)
	var rsize := 15
	var room := slot.x - _inner_margin(repair_buttons[0])
	while rsize > 10 and REPAIR_WORDS.any(func(t): return Forge.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, rsize).x > room):
		rsize -= 1
	for rb in repair_buttons:
		_font_size(rb, "font_size", rsize)
	_row(repair_buttons, avail, 1000.0, repair_min)
	for i in power_buttons.size():
		var pb: Button = power_buttons.values()[i]
		pb.position.y = 6.0


## The longest lines a repair button shows (see _refresh_castle), to size its words by.
const REPAIR_WORDS := ["Not enough gold", "Castle at full", "after the wave", "Use all gold", "Repairing...", "+9999 HP", "9999g  [4]"]


## Lays buttons out in the tab area: one row of up to `max_w` wide buttons when they
## fit at `min_w` (92) or more each, otherwise two rows. Returns the size each was given.
func _row(buttons: Array, avail: float, max_w: float, min_w := 92.0) -> Vector2:
	var n := buttons.size()
	var rows := 1 if avail >= n * min_w else 2
	var per := ceili(n / float(rows))
	var w := minf((avail - 6.0 * (per - 1)) / per, max_w)
	var h := CONTENT_H if rows == 1 else (CONTENT_H - 6.0) / 2.0
	for i in n:
		var b: Button = buttons[i]
		b.position = Vector2(CONTENT_X + (i % per) * (w + 6.0), CONTENT_Y + (i / per) * (h + 6.0))
		b.size = Vector2(w, h)
	return Vector2(w, h)


## Upgrade cards sit in a row across the top of the panel, sharing its width
## (up to 300 each, centred).
func _layout_card(card: Dictionary, p: int) -> void:
	var n := float(path_cards.size())
	var cw := minf((ui_w - 12.0 - 6.0 * n) / n, 300.0)
	var left := (ui_w - (cw * n + 6.0 * (n - 1.0))) / 2.0
	var b: Button = card["button"]
	b.position = Vector2(left + p * (cw + 6.0), CONTENT_Y)
	b.size = Vector2(cw, 104)
	if compact:
		cw = (ui_w - 24.0 - 6.0) / 2.0
		b.position = Vector2(12 + (p % 2) * (cw + 6.0), 92 + (p / 2) * 100.0)
		b.size = Vector2(cw, 94)
	card["title"].size.x = cw - 12.0
	card["cost"].position.x = cw - 76.0
	card["tier"].size.x = cw - 12.0
	card["desc"].size = Vector2(cw - 12.0, b.size.y - 58.0)   # (inside the card, under its name)
	var wide := cw >= 200.0
	_font_size(card["tier"], "font_size", 14 if wide else 13)
	_font_size(card["desc"], "font_size", 12)
	card["desc"].max_lines_visible = -1   # (all of it, shrunk to fit: see _fit_label)
	if compact:
		card["desc"].size = Vector2(cw - 12.0, b.size.y - 58.0)
	card["desc_h"] = card["desc"].size.y
	if card.has("glow"):
		card["glow"].size = b.size
		card["sigil"].position = Vector2(6, b.size.y - 18)
		card["sigil"].size.x = b.size.x - 12.0


## A price at this difficulty (see Data.scaled_price).
func _p(base: float) -> int:
	return Data.scaled_price(base, price_mult, price_step)


## Barricades are priced by length, so they show the cheapest.
func _price_text(d: Dictionary) -> String:
	var cost := _p(d["cost"])
	return "%dg+" % cost if d.has("cost_per_100") else "%dg" % cost


## Difficulty changes the prices on the hire buttons.
func set_prices(mult: float, step := 1) -> void:
	price_mult = mult
	price_step = step
	for kind in hire_meta:
		var m: Array = hire_meta[kind]
		var price := _price_text(Data.WARRIORS[kind])
		hire_buttons[kind].text = ("%s\n%s" % [m[0], price]) if compact or touch else (("%s\n%s  [%s]" if m[2] == 1 else "%s  %s [%s]") % [m[0], price, m[1]])


func _setup_hire_button(b: Button, kind: String, d: Dictionary) -> void:
	b.toggle_mode = true
	b.mouse_entered.connect(func(): _show_hire_card(kind, b))
	b.mouse_exited.connect(func():
		if hover_kind == kind:
			hide_hover())
	_font_color(b, "font_color", d["color"])
	_font_color(b, "font_hover_color", (d["color"] as Color).lightened(0.3))
	b.pressed.connect(func(): hire_pressed.emit(kind))
	hire_buttons[kind] = b

# --- Hover cards -----------------------------------------------------------

func _make_hover_card() -> void:
	hover_card = PanelContainer.new()
	hover_style = Forge.box("card")
	hover_card.add_theme_stylebox_override("panel", hover_style)
	hover_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_card.visible = false
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3)
	hover_card.add_child(box)
	hover_title = _label(box, Vector2.ZERO, Vector2.ZERO, Color.WHITE, 18)
	hover_sub = _label(box, Vector2.ZERO, Vector2.ZERO, Color(1, 0.85, 0.3), 13)
	hover_body = _label(box, Vector2.ZERO, Vector2.ZERO, Color(0.88, 0.88, 0.84), 13)
	for l in [hover_title, hover_sub, hover_body]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = CARD_W - 20.0
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hover_card)


func _fill_card(title: String, color: Color, sub: String, body: String) -> void:
	# No game information on the title screen or the menus before a game is picked (the
	# bar's buttons and the castle still sit under them, and would answer the mouse).
	if not menu_closed():
		hide_hover()
		return
	hover_title.text = title
	_font_color(hover_title, "font_color", color)
	hover_sub.text = touch_text(sub)
	hover_sub.visible = sub != ""
	hover_body.text = touch_text(body)
	hover_card.size = Vector2.ZERO   # shrink to the new text
	hover_card.visible = true
	hover_card.reset_size()
	hover_since = Time.get_ticks_msec()


## Hovering a hire button: what the unit is and does, above the button.
func _show_hire_card(kind: String, b: Button) -> void:
	var d: Dictionary = Data.WARRIORS[kind]
	var sort := "Emplacement" if d.get("emplacement", false) else "Troop"
	var price := "%dg + %dg per %s of wall" % [_p(d["cost_base"]), _p(d["cost_per_100"]), Data.ft(100)] if d.has("cost_per_100") else _price_text(d)
	var body := _plain_desc(d) + "\n\n" + _base_stats(d)
	if d.get("emplacement", false) and not d.has("cost_per_100"):
		body += "\nAn Engineer builds it in %ds; it starts working once it's built." % roundi(Data.BUILD_TIME)
	var names: Array = d["paths"].map(func(path): return path["name"])
	body += "\nUpgrades: " + ", ".join(names)
	hover_kind = kind
	var note: String = get_parent().missions.lock_note(kind) if get_parent().get("missions") != null else ""
	_fill_card(d["name"], d["color"], note if note != "" else "%s  -  %s" % [sort, price], body)
	# Just above the panel, lined up with the button.
	hover_card.position = Vector2(clampf(b.global_position.x, 4.0, ui_w - hover_card.size.x - 4.0), maxf(4.0, panel_top - hover_card.size.y - 6.0))


## Hovering a unit on the field (main calls this every frame with the unit under the
## mouse, or null): its description, upgrades and current stats, by the mouse.
func show_unit_card(w, at: Vector2) -> void:
	if w == null:
		if hover_kind == "":
			hover_card.visible = false
		return
	if hover_kind != "":
		return   # a hire button's card is up
	var taken := []
	for p in mini(w.tiers.size(), w.data["paths"].size()):
		if w.tiers[p] > 0:
			var path: Dictionary = w.data["paths"][p]
			taken.append("%s %d/4: %s" % [path["name"], w.tiers[p], path["tiers"][w.tiers[p] - 1]["name"]])
	var sub := "No upgrades yet" if taken.is_empty() else ", ".join(taken)
	var record := service_lines(w)
	_fill_card(unit_title(w), w.data["color"], sub, _plain_desc(w.data) + "\n\n" + w.stats_text() + ("\n\n" + "\n".join(record) if not record.is_empty() else ""))
	var pos := at + Vector2(22, -hover_card.size.y / 2.0)
	if pos.x + hover_card.size.x > ui_w - 4.0:
		pos.x = at.x - 22.0 - hover_card.size.x   # flip to the left of the mouse near the right edge
	if compact or pos.x < 4.0:
		# A phone (or a card too wide for either side): the card across the screen, above the
		# finger if it fits there, else below it, so neither the finger nor an edge hides it.
		pos.x = (ui_w - hover_card.size.x) / 2.0
		var above := at.y - 40.0 - hover_card.size.y
		pos.y = above if above >= 4.0 else at.y + 40.0
	pos.x = clampf(pos.x, 4.0, maxf(4.0, ui_w - hover_card.size.x - 4.0))
	pos.y = clampf(pos.y, 4.0, maxf(4.0, panel_top - hover_card.size.y - 4.0))
	hover_card.position = pos


## A troop's name for the panel and its card: "Alys Mercer, Veteran Knight" (a soldier), else
## its kind's name.
func unit_title(w) -> String:
	if w.soldier == null or not w.soldier.veteran:
		return w.data["name"]
	return "%s, %s%s" % [w.soldier.name, (w.soldier.rank_name() + " ") if w.soldier.rank > 0 else "", w.data["name"]]


## Its service record, and its Legendary passive, as lines (none for what isn't a soldier).
func service_lines(w) -> Array:
	if w.soldier == null:
		return []
	var out: Array = w.soldier.record_lines()
	if not w.legend.is_empty():
		out.append("Legendary: %s. %s" % [w.legend["name"], w.legend["desc"]])
	return out


## Hovering the castle: its state, and that clicking it opens its upgrades.
func show_castle_card(main, at: Vector2) -> void:
	if hover_kind != "":
		return
	var body := "HP %d/%d   Takes %d%% less damage\nClick to upgrade its walls, wall archers and mages, and ability power." % [
			ceili(main.castle_hp), roundi(main.castle_max), roundi(main.powers.armor() * 100)]
	_fill_card("Castle", Color(1.0, 0.85, 0.35), "Click to upgrade [C]", body)
	var pos := at + Vector2(22, -hover_card.size.y - 10)
	pos.x = clampf(pos.x, 4.0, ui_w - hover_card.size.x - 4.0)
	pos.y = maxf(pos.y, 4.0)
	hover_card.position = pos


## A card for something on the field (a conduit): [title, colour, sub, body], by `at`.
func show_card_at(card: Array, at: Vector2) -> void:
	if hover_kind != "":
		return
	_fill_card(card[0], card[1], card[2], card[3])
	var pos := at / ui_scale + Vector2(22, -hover_card.size.y - 10)
	pos.x = clampf(pos.x, 4.0, ui_w - hover_card.size.x - 4.0)
	pos.y = maxf(pos.y, 4.0)
	hover_card.position = pos


## True once a game is under way and no title screen is up: only then do the hover cards show.
func menu_closed() -> bool:
	return mode_screen == null and bool(get_parent().get("started"))


func hide_hover() -> void:
	hover_kind = ""
	hover_card.visible = false


## A unit's description without the "Troop." / "Emplacement." tag (the card says that).
static func _plain_desc(d: Dictionary) -> String:
	var desc: String = d["desc"]
	for tag in ["Troop. ", "Emplacement. "]:
		if desc.begins_with(tag):
			desc = desc.substr(tag.length())
	return desc


## Starting numbers, for the hire card.
static func _base_stats(d: Dictionary) -> String:
	var parts := ["HP %d" % roundi(d["hp"])]
	match d["attack"]:
		"wall":
			parts = ["HP %d, however long" % roundi(d["hp"])]
		"mine":
			parts.append("%dg every %.0fs during waves, %d hauls a wave" % [roundi(d["damage"]), d["cooldown"], d["hauls"]])
		"pulse":
			parts.append("Heals %d every %.0fs" % [roundi(d["damage"]), d["cooldown"]])
			parts.append("Radius %s" % Data.ft(d["range"]))
		"aura":
			parts.append("Radius %s" % Data.ft(d["range"]))
		"heal":
			parts.append("Heals %d every %.1fs" % [roundi(d["damage"]), d["cooldown"]])
			parts.append("Range %s" % Data.ft(d["range"]))
		_:
			parts.append("Damage %d every %.1fs" % [roundi(d["damage"]), d["cooldown"]])
			parts.append("Range %s" % Data.ft(d["range"]))
	if d.get("speed", 0.0) > 0.0:
		parts.append("Speed %s/s" % Data.ft(d["speed"]))
	return "   ".join(parts)


## On a touchscreen the help speaks of taps: no right-click, Shift or keys there.
const TOUCH_WORDS := [
	["right-click to send it somewhere", "tap the ground to send it somewhere"],
	["Right-click to move them together", "Tap the ground to move them together"],
	[" Shift+click or Shift+drag to add or remove; click a type above to keep only those, Shift+click to drop them.", " Tap a type above to keep only those."],
	[" (Q/W/E/R or 1-4)", ""], [" Right-click or Esc to close.", " Tap a troop or the field to close."],
	[" Hold Shift to hire several.", ""], [" Hold Shift to keep hiring.", ""], [" Right-click cancels.", ""], [" (1-6)", ""],
	["Click", "Tap"], ["click", "tap"],
]


## The panel's help in a touchscreen's words (see touch_text).
func touch_words() -> void:
	if not touch or info_label.get_meta("touched", "") == info_label.text:
		return
	var t := touch_text(info_label.text)
	info_label.text = t
	info_label.set_meta("touched", t)


## Text in a touchscreen's words: taps for clicks (TOUCH_WORDS), and no keys (_keys).
func touch_text(t: String) -> String:
	if not touch:
		return t
	for pair in TOUCH_WORDS:
		t = t.replace(pair[0], pair[1])
	return _keys(t)


static var _key_re: RegEx = null

## A label without its keyboard shortcuts ("Sell [S]", "Use  [3]", "(1-6)") on a
## touchscreen, where there are no keys to press.
func _keys(t: String) -> String:
	if not touch:
		return t
	if _key_re == null:
		_key_re = RegEx.create_from_string("[ \\t]*\\n?[ \\t]*\\[[A-Z0-9][^\\]\\n]{0,3}\\]|[ \\t]*\\((?:Q/W/E/R or )?[0-9]-[0-9]\\)")
	return _key_re.sub(t, "", true)


func refresh(main) -> void:
	_refresh(main)
	army.refresh(main)
	_fit_texts()


## A control's font size or colour override, set only when it changes: setting one, even
## to what it already is, has the control lay its text out afresh, and the HUD sets them
## every frame (that re-laying-out was a good part of what the HUD cost a frame).
func _font_size(c: Control, name: StringName, size: int) -> void:
	if not (c.has_theme_font_size_override(name) and c.get_theme_font_size(name) == size):
		c.add_theme_font_size_override(name, size)


func _font_color(c: Control, name: StringName, color: Color) -> void:
	if not (c.has_theme_color_override(name) and c.get_theme_color(name) == color):
		c.add_theme_color_override(name, color)


## Every box whose text could run long: shrunk to fit if it would spill out (see _fit_label).
func _fit_texts() -> void:
	for card in path_cards + castle_cards:
		if card.has("desc"):
			_fit_label(card["desc"], 9)
		if card.has("tier"):
			_fit_label(card["tier"], 10)
	_fit_label(info_label, 8)


## A button whose words are wider than it gets a smaller font, down to `smallest` (an
## order's name on a phone's narrow buttons: "Disengage", "Focus fire…").
func _fit_button(b: Button, smallest := 9, width := -1.0) -> void:
	var font: Font = b.get_theme_font("font")
	var size: int = b.get_theme_font_size("font_size")
	if width < 0.0:
		width = b.size.x
	var room := width - b.get_theme_stylebox("normal").get_minimum_size().x - 2.0   # (inside its padding; a button grows to its words, so the width it's meant to have)
	var widest := func(sz: int) -> float:
		var w := 0.0
		for line in b.text.split("\n"):
			w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x)
		return w
	var tall := b.size.y - b.get_theme_stylebox("normal").get_minimum_size().y
	var two := b.text.replace(" ", "\n") if b.text.count(" ") == 1 and not b.text.contains("\n") else ""
	while size > smallest and widest.call(size) > room:
		# Two words on two lines, where the button's tall enough for them, before a size
		# too small to read.
		if two != "" and size <= 12:
			var one := b.text
			b.text = two
			if widest.call(size) <= room and font.get_height(size) * 2.0 <= tall + 2.0:
				break
			b.text = one
		size -= 1
	_font_size(b, "font_size", size)
	b.size.x = maxf(width, b.get_combined_minimum_size().x)


## A label whose wrapped text would spill out of its box gets a smaller font, a point at a
## time, down to `smallest`, until it fits (and back up when the text gets shorter). Only
## measured when its text, box or asked-for size changes.
func _fit_label(l: Label, smallest := 9) -> void:
	if l == null or l.text == "" or not l.is_visible_in_tree():
		return
	# The box is the size it was given: a wrapping label otherwise grows to its text's height
	# at the size the HUD sets each frame (before this shrinks it again), this measured that
	# taller box, and on a phone a troop's info flickered every frame between two sizes, its
	# last line ("Orders: ...") there and gone.
	l.clip_text = true
	var asked: int = l.get_theme_font_size("font_size")
	if asked != int(l.get_meta("fit_size", -1)):
		l.set_meta("fit_base", asked)   # (the size the HUD set it to, not one this shrank it to)
	var base: int = l.get_meta("fit_base", asked)
	var key := "%s|%s|%d" % [l.text, l.size, base]
	if l.get_meta("fit_key", "") == key:
		if asked != int(l.get_meta("fit_size")):
			_font_size(l, "font_size", int(l.get_meta("fit_size")))
		return
	var font: Font = l.get_theme_font("font")
	var wraps: bool = l.autowrap_mode != TextServer.AUTOWRAP_OFF
	var size := base
	while size > smallest:
		if _text_height(l, size) <= l.size.y + 1.0 and (wraps or font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= l.size.x + 1.0):
			break
		size -= 1
	l.set_meta("fit_key", key)
	l.set_meta("fit_size", size)
	_font_size(l, "font_size", size)
	# Still too much even at the smallest (a phone's short box): only the lines that fit show.
	var line: float = font.get_height(size) + l.get_theme_constant("line_spacing")
	l.max_lines_visible = -1 if _text_height(l, size) <= l.size.y + 1.0 else maxi(1, int((l.size.y + 1.0) / line))


## How tall label l's text is at font size `size`, wrapped to its width, line by line as
## the label lays it out (each line the font's height and the label's spacing).
func _text_height(l: Label, size: int) -> float:
	var font: Font = l.get_theme_font("font")
	var para := TextParagraph.new()
	para.width = l.size.x
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	para.add_string(l.text, font, size)
	return para.get_line_count() * (font.get_height(size) + l.get_theme_constant("line_spacing"))


## The line under the wave counter: the battle's rules' and a challenge's.
func _status_text(main) -> String:
	var s: String = main.rules.status()
	if main.challenge != null and main.challenge.status() != "":
		s = main.challenge.status() if s == "" else s + "   " + main.challenge.status()
	return s


func _refresh(main) -> void:
	# On a phone a touch is a hover that never ends: the card it brings up is read, then
	# goes away by itself.
	if compact and hover_card.visible and Time.get_ticks_msec() - hover_since > HOVER_ON_PHONE_MS:
		hide_hover()
	hard_label.visible = main.started and not main.freeplay and (main.difficulty != "normal" or main.tutorial or main.missions.scripted())
	status_label.text = _status_text(main) if main.started else ""
	status_label.visible = status_label.text != ""
	if hard_label.visible and main.missions.scripted():
		var diff_name: String = Data.DIFFICULTIES[main.difficulty]["name"]
		hard_label.text = (main.mission["name"] as String).to_upper() + ("" if main.difficulty == "normal" else "  ·  " + diff_name.to_upper())
		_font_color(hard_label, "font_color", Color(1, 0.85, 0.3))
	elif hard_label.visible and main.tutorial:
		hard_label.text = "TUTORIAL"
		_font_color(hard_label, "font_color", Color(0.75, 1.0, 0.55))
	elif hard_label.visible:
		var diff: Dictionary = Data.DIFFICULTIES[main.difficulty]
		hard_label.text = (diff["name"] as String).to_upper()
		_font_color(hard_label, "font_color", diff["color"])
	var boss = null
	for e in main.battlefield.get_enemies():
		if e.boss:
			boss = e
	boss_bar.visible = boss != null
	if boss != null:
		boss_name.text = (Data.ENEMIES[boss.kind].get("name", boss.kind.capitalize()) as String).to_upper()
		boss_fill.size.x = 396.0 * clampf(boss.hp / boss.max_hp, 0.0, 1.0)
		boss_fill.color = Color(1.0, 0.35, 0.1) if boss.enraged else Color(0.85, 0.2, 0.15)
	speed_btn.text = "%dx" % int(Engine.time_scale)
	auto_btn.set_pressed_no_signal(main.auto_play)
	auto_btn.disabled = main.freeplay or main.forced_auto
	action_btn.text = main.rules.action_label() if main.started and not main.game_over else ""
	action_btn.visible = action_btn.text != ""
	var deals = main.contracts
	var top := 88.0 if action_btn.visible else 44.0
	contract_btn.text = deals.contract_label() if deals.active() else ""
	contract_btn.visible = contract_btn.text != "" and not main.game_over
	contract_btn.disabled = deals.state != "offered" or not deals.can_sign()
	contract_btn.tooltip_text = deals.contract_tip()
	contract_btn.position.y = top
	merc_btn.text = deals.merc_label() if deals.active() else ""
	merc_btn.visible = merc_btn.text != ""
	merc_btn.disabled = not deals.can_hire()
	merc_btn.tooltip_text = deals.merc_tip()
	merc_btn.position.y = top + (36.0 if contract_btn.visible else 0.0)
	if main.freeplay:
		_set_stat(gold_label, "Gold: free")
		_set_stat(lives_label, "Freeplay")   # the castle can't fall here
		_set_stat(wave_label, "Level %d" % main.modes.freeplay_level)
		start_btn.disabled = false
		start_btn.text = "Spawn Wave %d" % main.modes.freeplay_level
		freeplay_level_label.text = "Lv %d" % main.modes.freeplay_level
		for kind in freeplay_spawn_buttons:
			freeplay_spawn_buttons[kind].tooltip_text = "Spawn one %s at level %d" % [kind.capitalize(), main.modes.freeplay_level]
	else:
		_set_stat(gold_label, "Gold %d" % main.gold)
		_set_stat(lives_label, "Castle %d" % ceili(main.castle_hp) if main.rules.has_castle() else main.rules.panel_status())
		# A castle about to fall: its health pulses.
		var low: bool = main.rules.has_castle() and not main.game_over and main.castle_hp <= main.castle_max * 0.25
		lives_label.modulate = Color(1, 1, 1).lerp(Color(1.6, 0.6, 0.6), 0.5 + 0.5 * sin(Time.get_ticks_msec() / 130.0)) if low else Color.WHITE
		_set_stat(wave_label, main.rules.wave_text())
		start_btn.disabled = main.wave_active or main.game_over
		start_btn.text = "Wave in progress" if main.wave_active else "Start Wave %d" % (main.wave + 1)
		var next_in: float = main.waves.next_wave_in()
		if main.started and not main.game_over and not main.wave_active and main.rules.waves_done_here():
			start_btn.text = "No more waves here"   # (a field cleared: it's yours to move on from)
			start_btn.disabled = true
		elif next_in >= 0.0 and not main.game_over:
			if main.deploying:
				start_btn.text = "Deploy: %ds" % ceili(next_in)
			elif main.forced_auto and not main.wave_active:
				start_btn.text = "Rest: wave %d in %ds" % [main.wave + 1, ceili(next_in)]
			else:
				start_btn.text = "Wave %d in %ds" % [main.wave + 1, ceili(next_in)]
	for kind in hire_buttons:
		var b: Button = hire_buttons[kind]
		var cost: int = main.hiring.hire_cost(kind)
		var open: bool = main.missions.allowed(kind)
		b.set_pressed_no_signal(main.placing_type == kind)
		b.disabled = main.game_over or not open or (main.gold < cost and main.placing_type != kind)
		b.modulate = Color.WHITE if open else LOCKED_TINT

	# A selected unit swaps the hire row for its upgrade paths (a selected grave shows
	# the paths the fallen unit had, with nothing left to buy).
	var w = main.selected
	var grave = main.selected_grave if w == null and main.placing_type == "" else null
	var castle_sel: bool = main.castle_selected and w == null and grave == null
	var in_group: bool = not main.group.is_empty()
	if in_group:
		grave = null
		castle_sel = false
	# Picking a hire by hotkey jumps to its tab.
	if main.placing_type != last_placing:
		last_placing = main.placing_type
		if last_placing != "":
			hire_tab = tab_of(last_placing)
	for kind in hire_buttons:
		hire_buttons[kind].visible = w == null and grave == null and not castle_sel and not in_group and tab_of(kind) == hire_tab
	if hover_kind != "" and hire_buttons.has(hover_kind) and not hire_buttons[hover_kind].visible:
		hide_hover()
	_refresh_castle(main, w == null and grave == null and not castle_sel and not in_group, castle_sel)
	for t in tab_buttons:
		tab_buttons[t].visible = w == null and grave == null and not castle_sel and not in_group and (t != "repair" or main.rules.has_castle())
		tab_buttons[t].set_pressed_no_signal(t == hire_tab)
	count_btn.visible = w == null and grave == null and not castle_sel and not in_group and hire_tab in ["troops", "emplacements"]
	count_btn.text = ("x%d" if compact or touch else "x%d  [N]") % main.hiring.hire_count
	_refresh_group(main, in_group)
	for card in path_cards:
		card["button"].visible = w != null or grave != null
	sell_btn.visible = w != null or in_group or (grave != null and grave.rebuyable)
	target_btn.visible = _takes_orders(w) or (in_group and main.group.any(_takes_orders))
	_refresh_orders(main, w)
	song_btn.visible = w != null and w.kind == "bard" and main.effects.all_bards_present()
	climb_btn.visible = w != null and ((w.garrison != null and is_instance_valid(w.garrison)) or w.broken)
	# On a touchscreen, a way back to the hire tabs: in a wave a tap on the ground sends the
	# troop there (there's no right-click), so tapping away didn't let it go, and a troop on
	# the move is hard to tap again.
	back_btn.visible = touch and (w != null or in_group or grave != null)
	_place_left_buttons()
	if climb_btn.visible:
		climb_btn.text = _keys(("Rebuild\n%dg [L]" % w.rebuild_cost()) if w.broken else "Climb\ndown [L]")
		climb_btn.tooltip_text = "Have an Engineer rebuild it, upgrades and all [L]" if w.broken else "Come down out of the tower, to its foot [L]"
		climb_btn.disabled = w.broken and main.gold < w.rebuild_cost()
	if not compact:
		climb_btn.position.x = ui_w - (406 if song_btn.visible else 314)
	if grave != null:
		info_label.position = Vector2(14, 296 if compact else 162)
		info_label.size = Vector2(ui_w - 26, 100)
		_font_size(info_label, "font_size", 12 if ui_w < 900.0 else 14)
		info_label.text = grave.info_text()
		for p in path_cards.size():
			_grave_card(path_cards[p], grave, p)
		if grave.rebuyable:
			if not compact:
				info_label.size.x -= sell_btn.size.x + 8.0
			var price: int = main.hiring.rebuy_cost(grave)
			sell_btn.text = "Replaced" if grave.replaced else "Rebuy\n%dg" % price
			sell_btn.disabled = main.hiring.rebuy_problem(grave) != ""
			sell_btn.tooltip_text = "Hire a %s here again with every upgrade it had, all at once [S]" % grave.unit_name
		return
	if in_group:
		info_label.position = Vector2(14, CONTENT_Y + CONTENT_H + 8.0)
		info_label.size = Vector2(ui_w - (26 if not target_btn.visible else ui_w - target_btn.position.x + 8.0), _panel_h() - CONTENT_Y - CONTENT_H - 12.0)
		_font_size(info_label, "font_size", 13 if ui_w < 900.0 else 14)
		info_label.text = "%d troops selected. Right-click to move them together (they keep their formation)%s. Shift+click or Shift+drag to add or remove; click a type above to keep only those, Shift+click to drop them." % [
				main.group.size(), "" if main.hiring.fighting() else "; or drag one of them to move the group"]
		target_btn.text = _keys("Orders [O]\n%d troops" % main.group.filter(_takes_orders).size())
		var selling: Array = main.formation_ctl.sellable(main.group)
		sell_btn.text = "Sell all\n+%dg" % main.formation_ctl.sell_total(selling)
		sell_btn.disabled = selling.is_empty()
		sell_btn.tooltip_text = "Sell the %d troops selected that can be sold, each for 60%% of what was spent on it (asks first) [S]" % selling.size()
		if not compact and not target_btn.visible:
			info_label.size.x -= sell_btn.size.x + 8.0   # (with Orders showing, the text already stops short of both)
		return
	if castle_sel:
		info_label.position = Vector2(14, 296 if compact else 162)
		info_label.size = Vector2(ui_w - 26, 100)
		_font_size(info_label, "font_size", 13 if ui_w < 900.0 else 14)
		var guards := {}
		for g in main.powers.guards:
			guards[g.data["name"]] = guards.get(g.data["name"], 0) + 1
		var on_wall := ", ".join(guards.keys().map(func(k): return "%d %s%s" % [guards[k], k, "s" if guards[k] > 1 else ""]))
		info_label.text = "Castle - every tier of every path can be bought (Q/W/E/R or 1-4). Right-click or Esc to close.\nHP %d/%d   Takes %d%% less damage   On the wall: %s" % [
				ceili(main.castle_hp), roundi(main.castle_max), roundi(main.powers.armor() * 100), on_wall if on_wall != "" else "nobody yet"]
		return
	if w == null:
		info_label.position = Vector2(CONTENT_X, CONTENT_Y + CONTENT_H + 8.0)
		info_label.size = Vector2(ui_w - CONTENT_X - 12.0, _panel_h() - CONTENT_Y - CONTENT_H - 12.0)
		_font_size(info_label, "font_size", 14)
		if main.placing_type == "barricade":
			var d: Dictionary = Data.WARRIORS["barricade"]
			info_label.text = ("Click where the wall starts, then where it ends (%dg + %dg per %s, as long as you can afford). Enemies go around walls if they can. Right-click cancels."
					% [_p(d["cost_base"]), _p(d["cost_per_100"]), Data.ft(100)])
		elif main.placing_type != "":
			var n: int = main.hiring.hire_count
			info_label.text = ("Click the field to post your hire there. Hold Shift to hire several. Right-click cancels." if n == 1
					else "Click the field to post %d there together (as many as you can afford). Hold Shift to keep hiring. Right-click cancels." % n)
		elif main.alliance.aiming.begins_with("champion:"):
			info_label.text = "Click the field to send %s out there. Right-click cancels." % main.alliance.champion_name(main.alliance.aiming.trim_prefix("champion:"))
		elif main.alliance.aiming != "":
			info_label.text = "Click the field to call %s there. Right-click cancels." % AllianceData.REINFORCEMENTS[main.alliance.aiming]["name"]
		elif main.powers.aiming != "":
			info_label.text = "Click the field to cast %s. Right-click cancels." % Data.ABILITIES[main.powers.aiming]["name"]
		elif hire_tab == "abilities":
			info_label.text = "Buy an ability once, then use it from here or the bar in the top-left corner (1-6). It recharges after each use."
		elif hire_tab == "repair" and not main.missions.allowed("repair"):
			info_label.text = main.missions.lock_note("repair") + ". Until then, the castle can't be repaired."
		elif hire_tab == "repair":
			info_label.text = "Castle %d/%d. Masons mend the castle between waves: a full repair from nothing costs %dg, smaller ones their share of that." % [
					ceili(main.castle_hp), roundi(main.castle_max), main.hiring.price(Data.REPAIR_FULL_COST)]
		else:
			info_label.text = "Hire warriors to stop enemies reaching the bottom. Click a warrior to select it, or the castle to upgrade it." if main.rules.has_castle() \
					else ("Hire warriors to protect the objectives: the enemy is after them. Click a warrior to select it." if main.rules.guards() \
					else "Hire warriors to stop enemies getting past your camp at the bottom. Click a warrior to select it.")
		return
	info_label.position = Vector2(14, 162)
	info_label.size = Vector2(ui_w - (332 if song_btn.visible else 244) - (92 if climb_btn.visible else 0) - (92 if back_btn.visible else 0), 100)
	if compact:
		info_label.position = Vector2(14, 296)
		info_label.size = Vector2(ui_w - 28, _panel_h() - 296 - 66)
	_font_size(info_label, "font_size", 12 if ui_w < 900.0 else 14)
	var how := "right-click to send it somewhere" if main.hiring.fighting() else "drag to reposition"
	if w.is_emplacement():
		how = "holds its ground" if main.hiring.fighting() else "drag to reposition"
	if not w.uses_targeting():
		how += "  (no targeting)"
	info_label.text = "%s - %s   Upgrades %d/%d\n%s" % [unit_title(w), how, w.total_upgrades(), Warrior.MAX_UPGRADES, w.stats_text()]
	info_label.tooltip_text = "\n".join(service_lines(w))
	if not w.synergy.is_empty():
		info_label.tooltip_text = "Crosspath synergy: %s - %s\n%s" % [w.synergy["name"], w.synergy["desc"], info_label.tooltip_text]
	sell_btn.text = "Downed" if w.down_timer > 0.0 else "Sell +%dg" % w.sell_value()
	sell_btn.disabled = w.down_timer > 0.0   # (no selling a downed troop)
	sell_btn.tooltip_text = "Sell for 60% of everything spent on this unit [S]"
	target_btn.text = _keys("Orders [O]\n%s" % _orders_short(w))
	info_label.text += "\nOrders: " + orders_summary(w)
	song_btn.text = _keys("Song [G]\n%s" % ("On" if main.song_on else "Off"))
	for p in path_cards.size():
		_refresh_card(path_cards[p], w, p, main.gold)


## Back, Climb and Song (whichever show) in the bottom row, left of Orders (or Sell): on a
## phone spread across the room there, otherwise 84 wide each, leftward from Orders.
func _place_left_buttons() -> void:
	var shown := [back_btn, climb_btn, song_btn].filter(func(b): return b.visible)
	if shown.is_empty() or not (compact or back_btn.visible):
		return   # (a desktop's Climb and Song keep their own places: see _layout_bar)
	var right: Button = target_btn if target_btn.visible else sell_btn
	var edge := right.position.x - 8.0
	var y := right.position.y
	if compact:
		var w := minf(110.0, (edge - 12.0 - 6.0 * (shown.size() - 1)) / shown.size())
		for i in shown.size():
			shown[i].position = Vector2(12.0 + i * (w + 6.0), y)
			shown[i].size = Vector2(w, right.size.y)
	else:
		for i in shown.size():
			var b: Button = shown[shown.size() - 1 - i]
			b.size = Vector2(84, right.size.y)
			b.position = Vector2(edge - 84.0 - i * 90.0, y)


## The group's make-up: a button per kind of troop in it, with a count.
func _refresh_group(main, show: bool) -> void:
	var counts := {}
	if show:
		for g in main.group:
			counts[g.kind] = counts.get(g.kind, 0) + 1
	var key := str(counts)
	for kind in group_buttons:
		var b: Button = group_buttons[kind]
		b.visible = counts.has(kind)
		if b.visible:
			b.text = "%s\nx%d" % [Data.WARRIORS[kind]["name"], counts[kind]]
	if key != group_shown:
		group_shown = key
		var shown := group_buttons.keys().filter(func(k): return counts.has(k)).map(func(k): return group_buttons[k])
		if not shown.is_empty():
			_row(shown, ui_w - CONTENT_X - 12.0 + (CONTENT_X - 12.0), 200.0)
			for b in shown:
				b.position.x -= CONTENT_X - 12.0   # no tabs showing: use the full width
				_font_size(b, "font_size", 13)


func _refresh_castle(main, show: bool, castle_sel := false) -> void:
	var powers = main.powers
	if (hover_kind.begins_with("ability:") and hire_tab != "abilities") or not show:
		if hover_kind.begins_with("ability:"):
			hide_hover()
	# Castle paths: like a unit's cards, but every tier can be bought.
	for p in castle_cards.size():
		var card: Dictionary = castle_cards[p]
		var b: Button = card["button"]
		b.visible = castle_sel
		var path: Dictionary = Data.CASTLE_PATHS[p]
		card["title"].text = path["name"]
		for j in Warrior.MAX_TIER:
			card["pips"][j].color = Warrior.PATH_COLORS[p] if j < powers.tiers[p] else Color(1, 1, 1, 0.15)
		# (Its tip, every tier and its price, is only written out again when a price changes.)
		var costs := []
		for i in path["tiers"].size():
			costs.append(powers.tier_cost(p, i))
		if card.get("tip_costs") != costs:
			card["tip_costs"] = costs
			var tips := []
			for i in path["tiers"].size():
				var t: Dictionary = path["tiers"][i]
				tips.append("%s (%dg): %s" % [t["name"], costs[i], t["desc"]])
			b.tooltip_text = "\n".join(tips)
		var nxt: Dictionary = powers.next_tier(p)
		var path_open: bool = main.missions.allowed("path:%d" % p)
		if not path_open:
			card["tier"].text = path["tiers"][0]["name"]
			card["desc"].text = main.missions.lock_note("path:%d" % p)
			card["cost"].text = "LOCKED"
			_font_color(card["cost"], "font_color", Color(0.7, 0.7, 0.7))
			b.disabled = true
		elif nxt.is_empty():
			var last: Dictionary = path["tiers"][-1]
			card["tier"].text = last["name"]
			card["desc"].text = last["desc"]
			card["cost"].text = "MAX"
			_font_color(card["cost"], "font_color", Color(0.6, 1.0, 0.6))
			b.disabled = true
		else:
			var cost: int = powers.tier_cost(p, powers.tiers[p])
			var ok: bool = main.gold >= cost and not main.game_over
			card["tier"].text = nxt["name"]
			card["desc"].text = nxt["desc"]
			card["cost"].text = "%dg" % cost if compact or touch else "%dg [%d]" % [cost, p + 1]
			_font_color(card["cost"], "font_color", Color(1, 0.85, 0.3) if ok else Color(1, 0.4, 0.35))
			b.disabled = not ok
		b.modulate = Color.WHITE if path_open else LOCKED_TINT
	# Abilities: buy, then use (with the time left to recharge).
	var n := 0
	for key in ability_buttons:
		n += 1
		var b: Button = ability_buttons[key]
		b.visible = show and hire_tab == "abilities"
		var d: Dictionary = Data.ABILITIES[key]
		var ab_open: bool = main.missions.allowed("ability:" + key)
		b.modulate = Color.WHITE if ab_open else LOCKED_TINT
		if not ab_open:
			b.text = "%s\nLocked" % d["name"] if compact or touch else "%s\nLocked  [%d]" % [d["name"], n]
			b.disabled = true
		elif not powers.owned.has(key):
			b.text = "%s\n%dg" % [d["name"], powers.cost(key)] if compact or touch else "%s\n%dg  [%d]" % [d["name"], powers.cost(key), n]
			b.disabled = main.gold < powers.cost(key) or main.game_over
		else:
			var left: float = powers.ready_in(key)
			b.text = _keys("%s\n%s  [%d]" % [d["name"], "%ds" % ceili(left) if left > 0.0 else ("Aiming..." if powers.aiming == key else "Use"), n])
			b.disabled = left > 0.0 or main.game_over
	# Repairs: how much each size mends, and what it costs right now.
	for i in repair_buttons.size():
		var b: Button = repair_buttons[i]
		b.visible = show and hire_tab == "repair"
		var share: float = Data.REPAIR_CHUNKS[i]
		var amount: float = main.castle_ctl.repair_amount(i)
		var label := "Full repair" if share >= 1.0 else "Repair %d%%" % roundi(share * 100)
		if share >= 1.0 and main.castle_ctl.repair_all_gold():
			label = "Use all gold"
		b.modulate = Color.WHITE if main.missions.allowed("repair") else LOCKED_TINT
		if not main.missions.allowed("repair"):
			b.text = _keys("%s\nLocked\n[%d]" % [label, i + 1])
		elif not main.castle_ctl.repair_job.is_empty():
			b.text = "%s\nRepairing...\n%d%% done" % [label, roundi(100.0 * (1.0 - main.castle_ctl.repair_job["left"] / main.castle_ctl.repair_job["total"]))]
		elif amount < 1.0:
			b.text = _keys("%s\n%s\n[%d]" % [label, "Castle at full" if main.castle_hp >= main.castle_max - 0.5 else "Not enough gold", i + 1])
		elif main.wave_active:
			b.text = "%s\n+%d HP\nafter the wave" % [label, roundi(amount)]
		else:
			b.text = _keys("%s\n+%d HP\n%dg  [%d]" % [label, roundi(amount), main.castle_ctl.repair_cost(amount), i + 1])
		b.disabled = not main.castle_ctl.can_repair(i)
	# The ability bar, in the top-left corner of the field (above the enemy camp).
	var shown := 0
	for key in power_buttons:
		var pb: Button = power_buttons[key]
		pb.visible = main.started and not main.game_over and powers.owned.has(key)
		if not pb.visible:
			continue
		pb.position.x = 8.0 + shown * 38.0
		shown += 1
		var left: float = powers.ready_in(key)
		var cd: float = powers.recharge(key)
		var shade: ColorRect = pb.get_node("Shade")
		shade.size = Vector2(pb.size.x, pb.size.y * left / cd)
		shade.position.y = pb.size.y - shade.size.y
		var lbl: Label = pb.get_node("Time")
		lbl.text = "%d" % ceili(left) if left > 0.0 else ""
		pb.disabled = left > 0.0
		pb.set_pressed_no_signal(powers.aiming == key)
	_refresh_reinforcements(main, shown > 0)


## The reinforcement row: under the ability bar (or in its place when no ability's bought),
## each faction's call with its uses left and a shade that drains as it recharges.
func _refresh_reinforcements(main, under: bool) -> void:
	var al = main.alliance
	var open: Array = al.available() if main.started and not main.game_over else []
	var shown := 0
	for key in reinforce_buttons:
		var rb: Button = reinforce_buttons[key]
		rb.visible = open.has(key)
		if not rb.visible:
			continue
		rb.position = Vector2(8.0 + shown * 38.0, 36.0 if under else 6.0)
		shown += 1
		var d: Dictionary = AllianceData.REINFORCEMENTS[key]
		var left: float = al.ready_in(key)
		var shade: ColorRect = rb.get_node("Shade")
		var share := 1.0 if al.uses_left(key) <= 0 else left / float(d["cooldown"])
		shade.size = Vector2(rb.size.x, rb.size.y * share)
		shade.position.y = rb.size.y - shade.size.y
		var lbl: Label = rb.get_node("Time")
		lbl.text = "%d" % ceili(left) if left > 0.0 and al.uses_left(key) > 0 else ""
		var uses: Label = rb.get_node("Uses")
		uses.text = "x%d" % al.uses_left(key)
		var why: String = al.problem(key)
		rb.disabled = why != "" and why != "Only during a wave"
		rb.modulate = Color.WHITE if why == "" else Color(0.75, 0.75, 0.75)
		rb.set_pressed_no_signal(al.aiming == key)
		rb.tooltip_text = "%s (%s)\n%s\n%d of %d uses left this battle  ·  %ds between calls%s" % [d["name"],
				CD.FACTIONS[d["faction"]]["name"], d["desc"], al.uses_left(key), int(d["uses"]), int(d["cooldown"]),
				"" if why == "" else "\n" + why]
	# The champions, after a gap: send one out (one a battle), then use their ability.
	var heroes: Array = al.champions_open() if main.started and not main.game_over else []
	var x := 8.0 + shown * 38.0 + (10.0 if shown > 0 else 0.0)
	for id in champion_buttons:
		var cb: Button = champion_buttons[id]
		cb.visible = heroes.has(id)
		if not cb.visible:
			continue
		var c: Dictionary = AllianceData.CHAMPIONS[id]
		var sp: Dictionary = CD.SPEAKERS[c["speaker"]]
		if cb.icon == null:
			cb.icon = Portraits.texture(c["speaker"], sp["look"])   # (drawn the first time it's shown)
		cb.position = Vector2(x, 36.0 if under else 6.0)
		x += 38.0
		var out: bool = al.champion_on_field() and al.champ.champion == id
		var wait: float = al.champ_cd if out else al.back_in
		var full: float = float(c["cooldown"]) if out else al.CHAMPION_BACK
		var shade: ColorRect = cb.get_node("Shade")
		shade.size = Vector2(cb.size.x, cb.size.y * clampf(wait / full, 0.0, 1.0))
		shade.position.y = cb.size.y - shade.size.y
		var lbl: Label = cb.get_node("Time")
		lbl.text = "%d" % ceili(wait) if wait > 0.0 else ""
		var why: String = al.champion_problem(id)
		cb.disabled = why != "" and why != "Only during a wave"
		cb.modulate = Color.WHITE if why == "" else Color(0.75, 0.75, 0.75)
		cb.set_pressed_no_signal(al.aiming == "champion:" + id)
		var state := ("On the field. Press: %s" % c["ability"]) if out else ("Carried back to the castle: can go out again in %ds" % ceili(al.back_in) if al.back_in > 0.0 else "Press, then click the field to send them out")
		cb.tooltip_text = "%s, champion (%s)\n%s\n%s\nOne champion a battle. Downed, they're carried back to the castle, never lost.%s" % [sp["name"],
				"the Line" if c["needs"] == "" else CD.FACTIONS[c["needs"]]["name"], c["desc"], state, "" if why == "" else "\n" + why]


## A champion's button: their portrait in a ring of their colour.
func _champion_button(id: String) -> Button:
	var b := Button.new()
	b.size = Vector2(34, 26)
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.visible = false
	b.self_modulate = CD.SPEAKERS[AllianceData.CHAMPIONS[id]["speaker"]]["color"]
	b.pressed.connect(func(): reinforce_pressed.emit("champion:" + id))
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0, 0, 0, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(shade)
	var lbl := _label(b, Vector2(0, 4), Vector2(34, 18), Color.WHITE, 13)
	lbl.name = "Time"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_font_color(lbl, "font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(b)
	return b


## A reinforcement's button: the face of who answers, uses left in the corner.
func _reinforce_button(key: String) -> Button:
	var d: Dictionary = AllianceData.REINFORCEMENTS[key]
	var b := Button.new()
	b.size = Vector2(34, 26)
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.icon = Sprites.frames(d["icon"])[0]
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.visible = false
	b.self_modulate = CD.FACTIONS[d["faction"]]["color"].lerp(Color.WHITE, 0.5)
	b.pressed.connect(func(): reinforce_pressed.emit(key))
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0, 0, 0, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(shade)
	var lbl := _label(b, Vector2(0, 4), Vector2(34, 18), Color.WHITE, 13)
	lbl.name = "Time"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_font_color(lbl, "font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	var uses := _label(b, Vector2(14, 14), Vector2(20, 12), Color(1, 0.95, 0.7), 10)
	uses.name = "Uses"
	uses.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_font_color(uses, "font_outline_color", Color.BLACK)
	uses.add_theme_constant_override("outline_size", 3)
	add_child(b)
	return b


## A button on the ability bar (top-left of the field), with its icon, a shade that drains as
## it recharges and the seconds left.
func _power_button(key: String) -> Button:
	var d: Dictionary = Data.ABILITIES[key]
	var b := Button.new()
	b.size = Vector2(34, 26)
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.icon = _power_icon(key)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = "%s: %s" % [d["name"], d["desc"]]
	b.visible = false
	b.pressed.connect(func(): power_pressed.emit(key))
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0, 0, 0, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(shade)
	var lbl := _label(b, Vector2(0, 4), Vector2(34, 18), Color.WHITE, 13)
	lbl.name = "Time"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_font_color(lbl, "font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(b)
	return b


## 12x12 pixel icons for the abilities.
const POWER_ICONS := {
	"arrows": ["..........w.", ".........ww.", "...w....b...", "..ww...b....", ".b....b.....", "b....b......",
		"...bb.......", "..bb....w...", ".b.....ww...", "b.....b.....", "....b.......", "...b........"],
	"fireball": ["........y...", "......yo.y..", ".....oyyo...", "...ooyyyyo..", "..orryyyyo..", ".orrrryyo...",
		".orrroooo...", "rrrrro......", "rrrr........", ".rr.........", "............", "............"],
	"frost": [".....w......", "...w.w.w....", "....www.....", ".w..lwl..w..", "..w.lwl.w...", "wwwwwwwwwww.",
		"..w.lwl.w...", ".w..lwl..w..", "....www.....", "...w.w.w....", ".....w......", "............"],
	"lightning": [".......yy...", "......yy....", ".....yy.....", "....yy......", "...yyyyyy...", "......yy....",
		".....yy.....", "....yy......", "...yy.......", "..y.........", ".y..........", "............"],
	"heal": ["....wwww....", "...wGGGGw...", "...wGLGGw...", "wwwwGLGGwwww", "wGGGGLLGGGGw", "wGLLLLLLLLLw",
		"wGLLLLLLLLLw", "wGGGGLLGGGGw", "wwwwGLGGwwww", "...wGLGGw...", "...wGGGGw...", "....wwww...."],
	"horn": ["............", "..........y.", ".........yy.", "........yyy.", ".......yyyy.", "yy...yyyyyy.",
		"yyyyyyyyyyy.", "yy..yyyyyyy.", ".......yyyy.", "........yyy.", ".........yy.", "..........y."],
}
const ICON_COLORS := {"G": Color(0.45, 0.9, 0.4), "L": Color(0.9, 1.0, 0.75), "w": Color(0.95, 0.95, 1.0), "b": Color(0.6, 0.42, 0.22), "y": Color(1.0, 0.88, 0.3), "o": Color(1.0, 0.55, 0.15),
	"r": Color(0.85, 0.2, 0.1), "l": Color(0.55, 0.85, 1.0), "k": Color(0.35, 0.33, 0.36)}


static func _power_icon(key: String, scale := 2) -> ImageTexture:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: Array = POWER_ICONS.get(key, [])
	for y in rows.size():
		for x in (rows[y] as String).length():
			var c: String = rows[y][x]
			if ICON_COLORS.has(c):
				img.set_pixel(x, y, ICON_COLORS[c])
	img.resize(12 * scale, 12 * scale, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


## Hovering an ability's button: what it does, with this wave's numbers.
func _show_ability_card(key: String, b: Button) -> void:
	var powers = get_parent().powers
	var d: Dictionary = Data.ABILITIES[key]
	hover_kind = "ability:" + key
	var sub := "Ability  -  %s" % ("Owned" if powers.owned.has(key) else "%dg" % powers.cost(key))
	var note: String = get_parent().missions.lock_note("ability:" + key)
	if note != "":
		sub = note
	var nums := []
	if d.has("damage"):
		nums.append("Damage %d this wave" % roundi(powers.dmg(key)))
	if d.has("radius"):
		nums.append("Radius %s" % Data.ft(powers.radius(key)))
	if d.has("freeze"):
		nums.append("Freeze %.1fs, then %d%% slow for %.0fs" % [d["freeze"], roundi(d["slow"][0] * 100), d["slow"][1]])
	if d.has("chain"):
		nums.append("Up to %d enemies, stun %.1fs" % [d["chain"], d["stun"]])
	if d.has("burn"):
		nums.append("Burns %d/s for %.0fs" % [roundi(d["burn"][0] * powers.power()), d["burn"][1]])
	if key == "heal":
		nums.append("Heals %d%%, revives at %d%%" % [roundi(powers.heal_share() * 100), roundi(powers.revive_share() * 100)])
	if key == "horn":
		var buff: Dictionary = d["buff"]
		nums.append("Now +%d%% damage, %d%% faster attacks, %d%% faster moves" % [roundi(buff["damage"] * powers.boost() * 100),
				roundi(buff["rate"] * powers.boost() * 100), roundi(buff["speed"] * powers.boost() * 100)])
	nums.append("Recharge %ds" % roundi(powers.recharge(key)))
	_fill_card(d["name"], d["color"], sub, d["desc"] + "\n\n" + "   ".join(nums))
	hover_card.position = Vector2(clampf(b.global_position.x, 4.0, ui_w - hover_card.size.x - 4.0), maxf(4.0, panel_top - hover_card.size.y - 6.0))


## The hire tab a unit kind is on.
static func tab_of(kind: String) -> String:
	return "emplacements" if Data.WARRIORS[kind].get("emplacement", false) else "troops"


## Unit kinds in a hire tab, in data order (number keys follow this order).
static func tab_kinds(tab: String) -> Array:
	return Data.WARRIORS.keys().filter(func(k): return tab_of(k) == tab)


func show_tab(tab: String) -> void:
	hire_tab = tab


func _path_card(parent: Node, p: int) -> Dictionary:
	var b := _button(parent, Vector2(12 + p * 156, 48), Vector2(150, 84), "")
	b.pressed.connect(func(): upgrade_pressed.emit(p))
	var card := {"button": b, "pips": []}
	card["title"] = _label(b, Vector2(6, 3), Vector2(138, 20), Warrior.PATH_COLORS[p], 14)
	card["title"].clip_text = true
	card["cost"] = _label(b, Vector2(74, 22), Vector2(70, 16), Color(1, 0.85, 0.3), 13)
	card["cost"].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for j in Warrior.MAX_TIER:
		var pip := ColorRect.new()
		pip.position = Vector2(6 + j * 14, 28)
		pip.size = Vector2(11, 5)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pip)
		card["pips"].append(pip)
	card["tier"] = _label(b, Vector2(6, 38), Vector2(138, 18), Color.WHITE, 13)
	card["tier"].clip_text = true
	card["desc"] = _label(b, Vector2(6, 56), Vector2(138, 44), Color(0.8, 0.8, 0.78), 12)
	card["desc"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card["desc"].max_lines_visible = 2
	card["desc"].text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card["desc"].clip_text = true
	# A Mage on one of the Spires' sigils: the card of the path that sigil feeds glows in its
	# colour, and says under the description what the sigil gives.
	var glow := Panel.new()
	glow.add_theme_stylebox_override("panel", Forge.box("ring"))
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.visible = false
	b.add_child(glow)
	card["glow"] = glow
	card["sigil"] = _label(b, Vector2(6, 84), Vector2(138, 16), Color.WHITE, 11)
	card["sigil"].clip_text = true
	card["sigil"].visible = false
	return card


func _refresh_card(card: Dictionary, w, p: int, gold: int) -> void:
	var path: Dictionary = w.data["paths"][p]
	var state: String = w.path_state(p)
	var b: Button = card["button"]
	card["title"].text = path["name"]
	for j in Warrior.MAX_TIER:
		card["pips"][j].color = Warrior.PATH_COLORS[p] if j < w.tiers[p] else Color(1, 1, 1, 0.15)
	var tips := []
	for i in path["tiers"].size():
		var t: Dictionary = path["tiers"][i]
		tips.append("%s (%dg): %s" % [t["name"], w.tier_cost(p, i), t["desc"]])
	if path.has("note"):
		tips.append(path["note"])
	for q in w.data["paths"].size():
		var s: Dictionary = SynergyData.for_pair(w.kind, p, q) if q != p else {}
		if not s.is_empty():
			tips.append("Crosspath with %s III: %s - %s%s" % [w.data["paths"][q]["name"], s["name"], s["desc"],
					" (active)" if w.synergy.get("id", "") == s["id"] else ""])
	if state == "ok":
		tips.append(army.upgrade_preview(w, p))
	b.tooltip_text = "\n".join(tips)
	var affordable := true
	match state:
		"ok":
			var t: Dictionary = w.next_tier(p)
			var cost: int = w.upgrade_cost(p)
			affordable = gold >= cost
			card["tier"].text = t["name"]
			card["desc"].text = t["desc"]
			card["cost"].text = "%dg" % cost if compact or touch else "%dg [%s]" % [cost, PATH_KEYS[p]]
			_font_color(card["cost"], "font_color", Color(1, 0.85, 0.3) if affordable else Color(1, 0.4, 0.35))
		"max":
			card["tier"].text = "Fully upgraded"
			card["desc"].text = ""
			card["cost"].text = ""
		"full":
			card["tier"].text = "Upgrade limit"
			card["desc"].text = "All %d upgrades are in use." % Warrior.MAX_UPGRADES
			card["cost"].text = ""
		"untrained":
			var t: Dictionary = w.next_tier(p)
			card["tier"].text = t["name"]
			card["desc"].text = "Open tier %s of %s for %s at the Training Grounds" % [["I", "II", "III", "IV"][w.tiers[p]], t_path_name(w, p), _trainee_name(w.kind)]
			card["cost"].text = "TRAINING"
			_font_color(card["cost"], "font_color", Color(0.7, 0.7, 0.7))
	b.disabled = state != "ok" or not affordable
	b.modulate.a = 0.45 if state == "full" or state == "untrained" else 1.0
	_refresh_sigil(card, w, p)


## The path card's sigil marking: glowing in the sigil's colour, with what it gives, when
## the Mage stands on the sigil of this path's art (brightly if it's the Mage's own art,
## its furthest path: the full boost; faintly if not: the little one, and what it'd get).
func _refresh_sigil(card: Dictionary, w, p: int) -> void:
	if not card.has("glow"):
		return
	var src: Dictionary = w.main.conduits.source(w)
	var on: bool = not src.is_empty() and int(src["path"]) == p
	card["glow"].visible = on
	card["sigil"].visible = on
	card["desc"].size.y = float(card.get("desc_h", card["desc"].size.y)) - (18.0 if on else 0.0)   # (room for the sigil's line under it)
	if not on:
		return
	var C = w.main.conduits
	var full: bool = C.art_of(w) == p
	var col: Color = C.COLORS[p]
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 220.0)
	card["glow"].modulate = Color(col.lightened(0.2), pulse if full else 0.35 + 0.15 * pulse)
	_font_color(card["sigil"], "font_color", col.lightened(0.35))
	card["sigil"].text = ("Sigil: " + C.words(C.MATCH, true)) if full \
			else "Sigil: %s (more as its main path)" % C.words(C.OTHER, true)


## A unit kind's name in the plural ("Archers", "Archer Towers").
func _trainee_name(kind: String) -> String:
	var name: String = Data.WARRIORS[kind]["name"]
	return name + ("es" if name.ends_with("ch") else "s")


func t_path_name(w, p: int) -> String:
	return w.data["paths"][p]["name"]


## A fallen unit's path, as it was when it fell: no price, nothing to buy.
func _grave_card(card: Dictionary, grave, p: int) -> void:
	var b: Button = card["button"]
	b.visible = p < grave.path_names.size()
	if not b.visible:
		return
	var bought: Array = grave.tier_names[p]
	card["title"].text = grave.path_names[p]
	for j in Warrior.MAX_TIER:
		card["pips"][j].color = Warrior.PATH_COLORS[p] if j < bought.size() else Color(1, 1, 1, 0.15)
	card["tier"].text = bought[-1] if not bought.is_empty() else "Not taken"
	card["desc"].text = "Fallen - no more upgrades"
	card["cost"].text = ""
	b.tooltip_text = "\n".join(bought) if not bought.is_empty() else ""
	b.disabled = true
	b.modulate.a = 1.0 if not bought.is_empty() else 0.45


func show_message(text: String) -> void:
	message_label.text = Controls.say(text)
	# (Under the battle's status line in the corner, where there is one, not over it.)
	var m = get_parent()
	message_label.position.y = 78.0 if m != null and m.get("missions") != null and m.started and m.missions.scripted() and m.rules != null and _status_text(m) != "" else 20.0
	if message_tween:
		message_tween.kill()
	message_label.modulate.a = 1.0
	message_tween = create_tween()
	message_tween.tween_interval(1.5)
	message_tween.tween_property(message_label, "modulate:a", 0.0, 0.6)


## Introduces a kind of foe the first time it comes on: a small card in the field's
## top corner with its picture, its name and a tip. Several at once take turns.
func show_foe(kind: String, title: String, tip: String) -> void:
	if foe_card != null:
		foe_queue.append([kind, title, tip])
		return
	foe_card = Panel.new()
	foe_card.add_theme_stylebox_override("panel", Forge.box("card"))
	foe_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foe_card.size = Vector2(262, 60)
	var below := 100.0   # (under the Free Cities' deal buttons, when they're up)
	for b in [contract_btn, merc_btn]:
		if b != null and b.visible:
			below = maxf(below, b.position.y + b.size.y + 8.0)
	if army != null and army.scout_card != null and army.scout_card.visible:
		below = maxf(below, army.scout_card.position.y + army.scout_card.size.y + 8.0)   # (under the scouts' report, not over it)
	foe_card.position = Vector2(-270, below)
	add_child(foe_card)
	var icon := TextureRect.new()
	icon.texture = Sprites.frames(str(Data.ENEMIES.get(kind, {}).get("look", kind)))[0]
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.position = Vector2(4, 6)
	icon.size = Vector2(48, 48)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foe_card.add_child(icon)
	var head := _label(foe_card, Vector2(56, 2), Vector2(190, 18), Color(1, 0.55, 0.45), 13)
	head.text = "New foe: " + title
	var body := _label(foe_card, Vector2(56, 19), Vector2(200, 40), Color(0.95, 0.92, 0.85), 11)
	body.text = tip
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# As tall as its tip needs (a long one takes three lines).
	var need: float = _text_height(body, 11)
	body.size.y = need + 2.0
	foe_card.size.y = maxf(60.0, 19.0 + need + 8.0)
	for l in [head, body]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := foe_card
	var tw := create_tween()
	tw.tween_property(card, "position:x", 8.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(4.5)
	tw.tween_property(card, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func():
		if is_instance_valid(card):
			card.queue_free()
		foe_card = null
		if not foe_queue.is_empty():
			var next: Array = foe_queue.pop_front()
			show_foe(next[0], next[1], next[2]))


## The title screen. Cards fly in one after another; hovering lifts a card, and
## picking a mode makes it pulse and burst while the others fall away, then the screen
## fades into the game (Classic and the Campaign open a second set of cards first).
var splash: Control = null   # the start screen, while it's up


## The start screen: the splash picture, and a Start Game button (Enter or Space too)
## that leads to the title screen. `then` is called once it's pressed.
func show_splash(then: Callable) -> void:
	splash = Control.new()
	splash.size = Vector2(WIDTH, HEIGHT)
	add_child(splash)
	_center(splash)
	var dark := ColorRect.new()
	dark.color = Color(0.04, 0.03, 0.06)
	dark.size = Vector2(WIDTH, HEIGHT)
	splash.add_child(dark)
	_bleed(dark)   # (the night sky's colour all round, on a wide or tall window)
	splash.add_child(preload("res://scripts/art/splash_art.gd").new())   # (the splash, drawn in code and animated)
	var go := _button(splash, Vector2(WIDTH / 2.0 - 130, 88), Vector2(260, 66), "Start Game")
	_font_size(go, "font_size", 28)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		_font_color(go, state, Color(1, 0.85, 0.35) if state != "font_hover_color" else Color(1, 0.93, 0.6))
	go.focus_mode = Control.FOCUS_ALL
	go.grab_focus.call_deferred()   # (so Enter or Space press it)
	go.pressed.connect(func():
		go.disabled = true
		var leaving := splash
		splash = null   # (the title music may start)
		then.call()   # the title screen, built underneath...
		move_child(leaving, -1)   # ...while this stays on top until it's fully in, then fades away (nothing behind shows through)
		var tw := create_tween()
		tw.tween_interval(0.45)
		tw.tween_property(leaving, "modulate:a", 0.0, 0.35)
		tw.tween_callback(leaving.queue_free))
	splash.modulate.a = 0.0
	create_tween().tween_property(splash, "modulate:a", 1.0, 0.4)


func show_mode_select() -> void:
	picking = false
	mode_screen = ColorRect.new()
	mode_screen.color = Color(0, 0, 0, 0.0)
	mode_screen.size = Vector2(WIDTH, HEIGHT)
	add_child(mode_screen)
	# On a phone the title lays itself out: the castle scene across the top (as wide as
	# the screen), the cards two to a row under it, on the dark ground.
	if compact:
		mode_screen.set_meta("phone", true)
		mode_screen.color = Color(0.11, 0.08, 0.06)
	_center(mode_screen)
	# The mouse stops at the title screen right across a wide window, so the game's bar
	# and buttons under it (past the middle 640) neither answer it nor show their tips.
	var blocker := Control.new()
	blocker.position = Vector2(-2000, -2000)
	blocker.size = Vector2(WIDTH + 4000, HEIGHT + 4000)
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.show_behind_parent = true
	mode_screen.add_child(blocker)
	# The castle scene, with the title banner drawn on it, fills the screen.
	title_scene = TitleScene.new()
	title_scene.size = Vector2(WIDTH, HEIGHT)
	if compact:
		title_scene.scale = Vector2.ONE * (ui_w / WIDTH)
	mode_screen.add_child(title_scene)
	mode_screen.modulate.a = 0.0
	create_tween().tween_property(mode_screen, "modulate:a", 1.0, 0.4)

	var title := _label(mode_screen, Vector2(0, 130), Vector2(WIDTH, 70), Color(1, 0.85, 0.3), 54)
	title.visible = false   # the scene draws the title as pixel art
	title.text = "Hold the Line"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_font_color(title, "font_outline_color", Color(0.25, 0.12, 0.05))
	title.add_theme_constant_override("outline_size", 8)
	title.pivot_offset = title.size / 2
	title.scale = Vector2(0.4, 0.4)
	title.modulate.a = 0.0
	var tt := create_tween().set_parallel()
	tt.tween_property(title, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tt.tween_property(title, "modulate:a", 1.0, 0.3)
	var sub := _label(mode_screen, Vector2(0, 132), Vector2(WIDTH, 30), Color(1, 1, 1), 18)
	sub.text = "Choose your difficulty"
	_font_color(sub, "font_outline_color", Color(0.1, 0.07, 0.1))
	sub.add_theme_constant_override("outline_size", 6)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if compact:
		sub.position = Vector2(0, 62)
		sub.size.x = ui_w
	sub.modulate.a = 0.0
	create_tween().tween_property(sub, "modulate:a", 1.0, 0.4).set_delay(0.35)

	mode_title = title
	mode_sub = sub
	# Which build this is (to tell an itch.io build from another), and on the web, why
	# it's silent at first (browsers hold sound back until the page is clicked).
	var ver := _label(mode_screen, Vector2(WIDTH - 210, HEIGHT - 26), Vector2(200, 20), Color(1, 1, 1, 0.55), 12)
	ver.text = "v%s" % ProjectSettings.get_setting("application/config/version", "")
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if compact:
		ver.position = Vector2(ui_w - 210, ui_h - 22)
	_show_cards("top")


## The cards on the title screen. "top": Campaign, Classic, Freeplay, Tutorial,
## Settings; "classic": the battlefields (the meadow, and the campaign's maps: open once
## the campaign reaches them, shown locked till then); "classic_diff": the three
## difficulties on the battlefield picked; "campaign": continue or start one;
## "new": a new campaign's difficulty. Each card is [key, name, text, colour, icon,
## the title scene's look]; a "goto:<set>" key opens another set of cards.
func _show_cards(set_name: String) -> void:
	if set_name.begins_with("bm:"):
		show_battle_maps(set_name.substr(3))   # (a kind of battle: through its battlefields, in the viewer)
		return
	for c in mode_cards:
		if not is_instance_valid(c):
			continue
		var away := create_tween()
		away.tween_property(c, "modulate:a", 0.0, 0.15)
		away.tween_callback(c.queue_free)
	mode_cards = []
	for b in mode_banners:
		if is_instance_valid(b):
			b.queue_free()
	mode_banners = []
	picking = false
	mode_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if set_name.begins_with("chd:") else TextServer.AUTOWRAP_OFF   # (a challenge's rules run long)
	var modes := []
	var narrow := false   # four cards to a row
	var top := [Vector2(20, 636), Vector2(225, 636), Vector2(430, 636)]
	var spots := []
	var back := ["goto:top", "Back", "Back to the\nmain menu", Color(0.8, 0.8, 0.8), "goblin", ""]
	match set_name:
		"top":
			mode_sub.text = "Choose a mode"
			var save_note := "Alliances %d/8 so far" % Campaign.alliance_count() if Campaign.has_save() else "against the\nOgre King"
			modes = [["goto:campaign", "Campaign", "Unite the peoples\nof the continent\n" + save_note, Color(1.0, 0.72, 0.45), "swordsman", "campaign"],
				["goto:classic", "Classic", "Hold the castle\nwith every unit\nfor as many waves\nas you can", Color(0.95, 0.85, 0.45), "archer", "normal"],
				["goto:expedition", "Expedition", "One army down\na long road of\nbattles\n" + ("A road begun" if Expedition.has_run() else "and relics"), Color(1.0, 0.6, 0.45), "pikeman", "expedition"],
				["goto:battle", "Battle Modes", "Kinds of battle,\nChallenges\nand Freeplay", Color(0.85, 0.7, 1.0), "alchemist", "normal"],
				["tutorial", "Tutorial", "Learn the basics\nstep by step\nThe castle\ncan't fall", Color(0.75, 1.0, 0.55), "bard", "tutorial"],
				["settings", "Settings", "Volume, effects,\nthe Codex and\nthe Wardrobe", Color(0.82, 0.84, 0.9), "engineer", "settings"]]
			narrow = true
			spots = _narrow_spots(modes.size(), 3)   # (two rows of three)
			_top_banners(modes.size())   # (the cards three to a row)
		"saves":
			# The battles kept to come back to (saves.gd), the latest first.
			mode_sub.text = "Continue: choose a battle"
			for h in Saves.list():
				modes.append(_battle_card(h, "goto:save:" + h["id"]))
			modes.append(back)
			narrow = true
			spots = _narrow_spots(modes.size())
		"classic":
			mode_sub.text = "Classic Survival: choose your difficulty"
			for key in Data.DIFFICULTIES:
				modes.append(_difficulty_card(key, "classic:" + key))
			modes.append(back)
			spots = top + [Vector2(225, 834)]
		"campaign":
			# The save slots, each with what's in it.
			mode_sub.text = "Campaign: The Line\nChoose a save"
			for n in range(1, Campaign.SLOTS + 1):
				modes.append(_slot_card(n))
			modes.append(back)
			spots = top + [Vector2(225, 834)]
		"battle", "battle2", "battle3":
			# Three pages of the kinds of battle (Castle Defense is Classic, on its own card on
			# the main menu): Challenge mode and Freeplay first, then the rest, MORE between the pages.
			var page := 1 if set_name == "battle" else int(set_name.substr(6))
			mode_sub.text = "Battle Modes: choose a kind of battle (%d/%d)" % [page, BATTLE_PAGES.size()]
			if page == 1:
				var cfg := ConfigFile.new()
				cfg.load(get_parent().records_path if get_parent().records_path != "" else "user://none.cfg")
				modes.append(["goto:challenges", "Challenges", "Ten trials of\ncommand, each\nwith its own rules\nWon: %d/10" % Challenges.won_count(cfg),
						Color(1.0, 0.85, 0.35), "assassin", "challenge"])
				modes.append(["freeplay", "Freeplay", "Unlimited gold\nAny wave or foe\nThe castle\ncan't fall", Color(0.55, 0.8, 1.0), "swordsman", "freeplay"])
			var kinds: Array = Scenarios.TYPES.keys().filter(func(t): return t != "castle")
			var from := 0
			for p in page - 1:
				from += BATTLE_PAGES[p]
			for t in kinds.slice(from, from + BATTLE_PAGES[page - 1]):
				var ty: Dictionary = Scenarios.TYPES[t]
				modes.append(["goto:bm:" + t, ty["name"], ty["blurb"], ty["color"], ty["look"], t])   # its own scene behind
			if page < BATTLE_PAGES.size():
				modes.append(["goto:battle%d" % (page + 1), "More", "More kinds\nof battle", Color(0.85, 0.7, 1.0), "alchemist", ""])
			modes.append(back if page == 1 else ["goto:" + ("battle" if page == 2 else "battle%d" % (page - 1)), "Back", "Back to the\npage before", Color(0.8, 0.8, 0.8), "goblin", ""])
			narrow = true
			spots = _narrow_spots(modes.size())
		"expedition":
			# An Expedition: carry on with the one on the road, or set out on a new one.
			if Expedition.has_run():
				var trip = Expedition.load_run()
				mode_sub.text = "Expedition: %s, %d places along the road" % [trip.run["difficulty"].capitalize(), (trip.run["done"] as Array).size()]
				modes.append(["expedition:continue", "Continue", "Back to the road\nGold %d\nArmy %d" % [int(trip.run["gold"]), (trip.run["army"] as Array).size()],
						Color(1.0, 0.6, 0.45), "pikeman", "expedition"])
				modes.append(["goto:exp_abandon", "Abandon", "Give up this\nexpedition and\nstart again", Color(1.0, 0.5, 0.45), "goblin", ""])
			else:
				mode_sub.text = "Expedition: choose your company"
				for c in ExpData.COMPANIES:
					var co: Dictionary = ExpData.COMPANIES[c]
					modes.append(["goto:exp_diff:" + c, co["name"], co["text"].replace(": ", ":\n").replace(", ", ",\n"), Color(1.0, 0.6, 0.45), co["look"], "expedition"])
			modes.append(back)
			spots = top + [Vector2(225, 834)] if modes.size() == 4 else _row_spots(modes.size())
		"exp_abandon":
			mode_sub.text = "Abandon this expedition? It can't be taken up again."
			modes.append(["expedition:abandon", "Abandon", "Give it up\nfor good", Color(1.0, 0.5, 0.45), "ogre_king", ""])
			modes.append(["goto:expedition", "Keep It", "Back to the\nexpedition", Color(0.8, 0.8, 0.8), "pikeman", "expedition"])
			spots = _row_spots(2)
		"challenges", "challenges2":
			# Challenge mode: the ten challenges over two pages, each with its medal.
			daily_back = "challenges2"
			var page2 := set_name == "challenges2"
			mode_sub.text = "Challenges: choose your trial" + (" (2/2)" if page2 else " (1/2)")
			var cfg := ConfigFile.new()
			cfg.load(get_parent().records_path if get_parent().records_path != "" else "user://none.cfg")
			var ids: Array = Challenges.CHALLENGES.keys()
			for id in (ids.slice(CHALLENGE_PAGE) if page2 else ids.slice(0, CHALLENGE_PAGE)):
				var c: Dictionary = Challenges.CHALLENGES[id]
				var medal := int(Challenges.record(cfg, id).get("medal", 0))
				modes.append(["goto:chd:" + id, c["name"], "%s\n%d waves\n%s" % [Challenges.grade(id), c["waves"],
						Challenges.MEDALS[medal] + " medal" if medal > 0 else "Not won yet"],
						MEDAL_COLORS[medal], c["look"], "challenge"])
			if page2:
				# The generated trials (challenges.gd): Boss Rush, the day's siege, a draft.
				var br: Dictionary = Challenges.record(cfg, "boss_rush")
				modes.append(["goto:chd:boss_rush", "Boss Rush", "A boss every\nwave, the King\nlast\n" + (Challenges.MEDALS[int(br.get("medal", 0))] + " medal" if int(br.get("medal", 0)) > 0 else "Not won yet"),
						MEDAL_COLORS[int(br.get("medal", 0))], "ogre_king", "challenge"])
				var day: Dictionary = Challenges.record(cfg, Challenges.daily_id())
				modes.append(["goto:chd:" + Challenges.daily_id(), "Daily Siege", "Today's siege,\nthe same for\neveryone\n" + ("Best score %d" % int(day["best_score"]) if day.has("best_score") else "Not tried today"),
						Color(1.0, 0.75, 0.5), "drummer", "challenge"])
				modes.append(["goto:draft:new", "Draft", "Pick your army\none of three\nat a time, then\nhold with it", Color(0.9, 0.75, 1.0), "bard", "challenge"])
			if not page2:
				modes.append(["goto:challenges2", "More", "More\nchallenges", Color(1.0, 0.85, 0.35), "assassin", "challenge"])
			modes.append(["goto:challenges", "Back", "Back to the\nfirst page", Color(0.8, 0.8, 0.8), "goblin", ""] if page2 else \
					["goto:battle", "Back", "Back to the\nBattle Modes", Color(0.8, 0.8, 0.8), "goblin", ""])
			narrow = true
			spots = _narrow_spots(modes.size())
	if set_name.begins_with("save:"):
		# A battle kept: carry on with it, or let it go.
		var h := _saved_battle(set_name.substr(5))
		if h.is_empty():
			_show_cards("top")
			return
		mode_sub.text = "%s, %s" % [h["name"], h["grade"]]
		modes.append(_battle_card(h, "resume:" + h["id"]))
		modes[0][1] = "Continue"
		modes.append(["goto:savedel:" + h["id"], "Delete", "Give up this\nbattle for good", Color(1.0, 0.5, 0.45), "ogre_king", ""])
		modes.append(["goto:saves", "Back", "Back to the\nbattles", Color(0.8, 0.8, 0.8), "goblin", ""])
		spots = _row_spots(3)
	elif set_name.begins_with("savedel:"):
		var id := set_name.substr(8)
		mode_sub.text = "Delete this battle? This can't be undone."
		modes.append(["savedelete:" + id, "Delete", "Give it up\nfor good", Color(1.0, 0.5, 0.45), "ogre_king", ""])
		modes.append(["goto:save:" + id, "Keep It", "Back to the\nbattle", Color(0.8, 0.8, 0.8), "swordsman", "normal"])
		spots = _row_spots(2)
	if set_name.begins_with("slot:"):
		# A save: carry on with it, start it over, or delete it.
		var n := int(set_name.substr(5))
		var info: Dictionary = Campaign.slot_info(n)
		mode_sub.text = "Save %d" % n + ("\n" + info["error"] if info.has("error") else "")
		if not info.is_empty() and not info.has("error"):
			modes.append(["campaign:continue:%d" % n, "Continue", "%s\nAlliances %d/8\nBeacons lit %d\nBack to the map" % [Data.DIFFICULTIES[info["difficulty"]]["name"],
					info["alliances"], info["beacons"]], Color(1.0, 0.72, 0.45), "swordsman", "campaign"])
		modes.append(["goto:new:%d" % n, "Start Over", "A new campaign\nin this save\n(replaces it)", Color(0.95, 0.85, 0.45), "engineer", "campaign"])
		modes.append(["goto:del:%d" % n, "Delete", "Erase this\nsave for good", Color(1.0, 0.5, 0.45), "ogre_king", ""])
		modes.append(["goto:campaign", "Back", "Back to the\nsaves", Color(0.8, 0.8, 0.8), "goblin", ""])
		spots = _row_spots(modes.size() - 1) + [Vector2(225, 834)]
	elif set_name.begins_with("new"):
		# A new campaign's difficulty, in save n.
		var n := int(set_name.substr(4)) if set_name.begins_with("new:") else Campaign.slot
		var filled := not Campaign.slot_info(n).is_empty()
		mode_sub.text = "New campaign in Save %d: choose your difficulty" % n + ("\n(this replaces what's in it)" if filled else "")
		for key in Data.DIFFICULTIES:
			modes.append(_difficulty_card(key, "campaign:new:%s:%d" % [key, n]))
		modes.append(["goto:slot:%d" % n if filled else "goto:campaign", "Back", "Back to the\nsave" if filled else "Back to the\nsaves", Color(0.8, 0.8, 0.8), "goblin", ""])
		spots = top + [Vector2(225, 834)]
	elif set_name.begins_with("del:"):
		var n := int(set_name.substr(4))
		mode_sub.text = "Delete Save %d? This can't be undone." % n
		modes.append(["delete:%d" % n, "Delete", "Erase Save %d\nfor good" % n, Color(1.0, 0.5, 0.45), "ogre_king", ""])
		modes.append(["goto:slot:%d" % n, "Keep It", "Back to the\nsave", Color(0.8, 0.8, 0.8), "swordsman", "campaign"])
		spots = _row_spots(2)
	elif set_name.begins_with("exp_diff:"):
		# A new expedition's difficulty, for the company chosen.
		var c := set_name.substr(9)
		mode_sub.text = "%s: choose your difficulty" % ExpData.COMPANIES[c]["name"]
		var cfg := ConfigFile.new()
		cfg.load(get_parent().records_path if get_parent().records_path != "" else "user://none.cfg")
		for key in Data.DIFFICULTIES:
			var card := _difficulty_card(key, "expedition:new:%s:%s" % [c, key])
			card[2] = (card[2] as String).replace("Castle %d HP" % roundi(Data.CASTLE_HP * Data.DIFFICULTIES[key]["castle"]),
					"Won %d" % int(cfg.get_value("expedition", "wins_" + key, 0)))
			modes.append(card)
		modes.append(["goto:expedition", "Back", "Back to the\ncompanies", Color(0.8, 0.8, 0.8), "goblin", ""])
		spots = top + [Vector2(225, 834)]
	elif set_name.begins_with("chd:"):
		# A challenge: its rules and its record, and the way in.
		var id := set_name.substr(4)
		var c: Dictionary = Challenges.get_def(id)
		var cfg := ConfigFile.new()
		cfg.load(get_parent().records_path if get_parent().records_path != "" else "user://none.cfg")
		var rec: Dictionary = Challenges.record(cfg, id)
		mode_sub.text = "%s (%s): %s\n%s" % [c["name"], Challenges.grade(id), c["desc"], Challenges.rules_text(id).replace("\n", "; ")]
		var medal := int(rec.get("medal", 0))
		var best := "Tried %d, won %d" % [int(rec.get("tries", 0)), int(rec.get("wins", 0))] if not rec.is_empty() else "Not tried yet"
		if rec.has("best_score"):
			best += "\nBest score %d" % int(rec["best_score"])
		elif rec.has("best_time"):
			best += "\nBest %d:%02d\nFewest lost: %d" % [int(rec["best_time"]) / 60, int(rec["best_time"]) % 60, int(rec["fewest_lost"])]
		modes.append(["battle:ch:%s:%s" % [id, c["difficulty"]], "Begin", (Challenges.MEDALS[medal] + " medal\n" if medal > 0 else "") + best,
				MEDAL_COLORS[medal], c["look"], "challenge"])
		var page := "challenges" if Challenges.CHALLENGES.has(id) and Challenges.CHALLENGES.keys().find(id) < CHALLENGE_PAGE else "challenges2"
		if id.begins_with("draft-"):
			modes.append(["goto:draft:new", "Redraft", "Draft a new\narmy", Color(0.9, 0.75, 1.0), "bard", "challenge"])
		if c.has("daily") and daily_back == "top":
			modes.append(back)   # (opened from the main menu)
		else:
			modes.append(["goto:" + page, "Back", "Back to the\nchallenges", Color(0.8, 0.8, 0.8), "goblin", ""])
		spots = _row_spots(modes.size())
	elif set_name.begins_with("draft:"):
		# Draft: round by round, one of three; when the army's whole, on to the battle's page.
		var parts := set_name.split(":")
		var seed_n := randi() % 1000000 if parts[1] == "new" else int(parts[1])
		var picked: Array = Array(parts[2].split(".", false)) if parts.size() > 2 else []
		var r := picked.size() + 1
		if r > Challenges.DRAFT_ROUNDS:
			_show_cards("chd:draft-%d-%s" % [seed_n, ".".join(picked)])
			return
		mode_sub.text = "Draft, round %d of %d: choose %s\n%s" % [r, Challenges.DRAFT_ROUNDS, "a work to build" if r == Challenges.DRAFT_WORK_ROUND else "a troop",
				"So far: " + ", ".join(picked.map(func(k): return str(Data.WARRIORS[k]["name"]))) if not picked.is_empty() else "Only what you draft can be hired or built"]
		for k in Challenges.draft_offers(seed_n, r, picked):
			var w: Dictionary = Data.WARRIORS[k]
			modes.append(["goto:draft:%d:%s" % [seed_n, ".".join(picked + [k])], str(w["name"]), "%dg\n%s" % [int(w["cost"]), _short(_plain_desc(w))],
					w.get("color", Color(0.9, 0.9, 0.9)), k, "challenge"])
		modes.append(["goto:challenges2", "Back", "Back to the\nchallenges", Color(0.8, 0.8, 0.8), "goblin", ""])
		spots = top + [Vector2(225, 834)]
	elif set_name.begins_with("bmd:"):
		# A scenario: its difficulty.
		var id := set_name.substr(4)
		mode_sub.text = "%s: choose your difficulty" % Scenarios.get_scenario(id)["name"]
		var cfg := ConfigFile.new()
		cfg.load(get_parent().records_path if get_parent().records_path != "" else "user://none.cfg")
		for key in Data.DIFFICULTIES:
			var card := _difficulty_card(key, "battle:%s:%s" % [id, key])
			# (No castle in these: its health would mean nothing. The best run instead.)
			var best: int = cfg.get_value("survive", "%s@%s" % [id, key], 0)
			card[2] = (card[2] as String).replace("Castle %d HP" % roundi(Data.CASTLE_HP * Data.DIFFICULTIES[key]["castle"]),
					"Best: %d waves" % best if best > 0 else "No run yet")
			modes.append(card)
		modes.append(["goto:bm:%s|%s" % [Scenarios.get_scenario(id)["type"], id], "Back", "Back to the\nbattlefields", Color(0.8, 0.8, 0.8), "goblin", ""])
		spots = top + [Vector2(225, 834)]
	var cards := []
	for i in modes.size():
		var cw := NARROW_W if narrow else 190.0
		var at: Vector2 = spots[i]
		if compact:
			# A phone: two cards to a row (three for the narrow ones), the rows filling the
			# ground under the castle scene.
			var per := 3 if narrow else 2
			cw = (ui_w - 24.0 - 8.0 * (per - 1)) / per if narrow else 190.0
			var rows := ceili(modes.size() / float(per))
			var x0 := (ui_w - (per * cw + 8.0 * (per - 1))) / 2.0
			at = Vector2(x0 + (i % per) * (cw + 8.0), ui_h - rows * 192.0 - 14.0 + (i / per) * 192.0)
		cards.append(_mode_card(modes[i], at, 0.1 + i * 0.07, cw))
	mode_cards = cards.duplicate()
	for i in cards.size():
		var key: String = modes[i][0]
		var card: Button = cards[i]
		if key == "settings":
			card.pressed.connect(func():
				if not picking:
					show_settings())
		elif key == "wardrobe":
			card.pressed.connect(func():
				if not picking:
					show_wardrobe())
		elif key.begins_with("classic:"):
			card.pressed.connect(func():
				if not picking:
					show_battlefields(key.substr(8)))
		elif key.begins_with("savedelete:"):
			card.pressed.connect(func():
				if not picking:
					Saves.remove(key.substr(11))
					title_scene.set_look("")
					_show_cards("top" if Saves.list().is_empty() else "saves")
					show_message("Battle deleted"))
		elif key.begins_with("delete:"):
			card.pressed.connect(func():
				if not picking:
					var n := int(key.substr(7))
					Campaign.delete_slot(n)
					if n == Campaign.slot:
						Campaign.use_slot(Campaign.latest_slot())
						Campaign.load_game()
					title_scene.set_look("")
					_show_cards("campaign")
					show_message("Save %d deleted" % n))
		elif key.begins_with("goto:bm:"):
			# A kind of battle: through its battlefields, in the viewer.
			card.pressed.connect(func():
				if not picking:
					var rest := key.substr(8)
					show_battle_maps(rest.get_slice("|", 0), rest.get_slice("|", 1) if "|" in rest else ""))
		elif key.begins_with("goto:"):
			card.pressed.connect(func():
				if not picking:
					title_scene.set_look("")
					_show_cards(key.substr(5)))
		else:
			card.pressed.connect(func():
				_pick_mode(key, card, cards, mode_title, mode_sub))


## Over the main menu's cards: Continue, when there's a battle to come back to, and today's
## Daily Siege, side by side (or the one, right across).
func _top_banners(cards: int) -> void:
	var rows := ceili(cards / 3.0)
	var h := 62.0 if compact else 60.0
	var wide := ui_w - 24.0 if compact else 3.0 * NARROW_W + 16.0   # (as wide as the rows of cards under it)
	var left := 12.0 if compact else (WIDTH - wide) / 2.0
	var y := ui_h - rows * 192.0 - 14.0 - h - 10.0 if compact else 834.0 - (rows - 1) * 198.0 - h - 10.0
	var rows_of := []
	var kept: Array = Saves.list()
	if not kept.is_empty():
		var last: Dictionary = kept[0]
		rows_of.append(["Continue", "%s, wave %d" % [last["name"], maxi(1, int(last["wave"]))] if kept.size() == 1 else "%d battles to come back to" % kept.size(),
				Color(0.6, 1.0, 0.6), "save:" + last["id"] if kept.size() == 1 else "saves"])
	var id := Challenges.daily_id()
	var cfg := ConfigFile.new()
	cfg.load(get_parent().records_path if get_parent().records_path != "" else "user://none.cfg")
	var day: Dictionary = Challenges.record(cfg, id)
	rows_of.append(["Daily Siege", "Today: %s%s" % [Challenges.get_def(id)["rule"], ", best %d" % int(day["best_score"]) if day.has("best_score") else ""],
			Color(1.0, 0.75, 0.5), "chd:" + id])
	var w: float = (wide - 8.0 * (rows_of.size() - 1)) / rows_of.size()
	for i in rows_of.size():
		var row: Array = rows_of[i]
		var b := _button(mode_screen, Vector2(left + i * (w + 8.0), y), Vector2(w, h), "")
		for line in [[row[0], 5.0, 24, row[2]], [row[1], h - 21.0, 13, Color(0.88, 0.88, 0.88)]]:
			var l := _label(b, Vector2(6, line[1]), Vector2(w - 12.0, 20), line[3], line[2])
			l.text = line[0]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var size: int = line[2]
			while size > 9 and l.get_theme_font("font").get_string_size(line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w - 14.0:
				size -= 1
			_font_size(l, "font_size", size)
		b.modulate.a = 0.0
		create_tween().tween_property(b, "modulate:a", 1.0, 0.35).set_delay(0.35)
		b.pressed.connect(func():
			if not picking:
				title_scene.set_look("")
				daily_back = "top"
				_show_cards(row[3]))
		mode_banners.append(b)


## A kept battle's card: what it is, how far it's got and when it was last played.
func _battle_card(h: Dictionary, key: String) -> Array:
	return [key, h["name"], "%s\n%s\n%d troops\n%s" % [h["grade"], "Wave %d" % int(h["wave"]) if int(h["wave"]) > 0 else "Setting up", int(h["troops"]), _when(int(h["at"]))],
			Color(0.6, 1.0, 0.6), "archer" if not str(h["key"]).begins_with("battle:") else "swordsman", "normal"]


func _saved_battle(id: String) -> Dictionary:
	for h in Saves.list():
		if h["id"] == id:
			return h
	return {}


## A save slot's card on the campaign menu: what's in it and when it was last played,
## or an empty one to start a campaign in.
func _slot_card(n: int) -> Array:
	var info: Dictionary = Campaign.slot_info(n)
	if info.is_empty():
		return ["goto:new:%d" % n, "Save %d" % n, "Empty\n\nStart a new\ncampaign here", Color(0.75, 0.78, 0.85), "swordsman", "campaign"]
	if info.has("error"):
		return ["goto:slot:%d" % n, "Save %d" % n, info["error"].replace(": ", ":\n"), Color(1.0, 0.5, 0.45), "goblin", ""]
	return ["goto:slot:%d" % n, "Save %d" % n, "%s\nAlliances %d/8\nBeacons lit %d\n%s" % [Data.DIFFICULTIES[info["difficulty"]]["name"], info["alliances"],
			info["beacons"], _when(info["saved_at"])], Color(1.0, 0.72, 0.45), "swordsman", "campaign"]


## A save's time, in the player's own time zone: "Today 14:05", "Nov 9" or "Nov 9 2025".
func _when(unix: int) -> String:
	if unix <= 0:
		return ""
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	var now := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) + bias)
	if d["year"] == now["year"] and d["month"] == now["month"] and d["day"] == now["day"]:
		return "Today %02d:%02d" % [d["hour"], d["minute"]]
	var mon: String = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d["month"] - 1]
	return "%s %d" % [mon, d["day"]] + ("" if d["year"] == now["year"] else " %d" % d["year"])


## Where n narrow cards sit: rows of four along the bottom, clear of the castle (a third row
## above them when there are more than eight).
## A troop's description cut to a card's few short lines.
static func _short(text: String) -> String:
	var first := text.split(". ")[0].trim_suffix(".")
	var words := first.split(" ")
	var lines := []
	var line := ""
	for wd in words:
		if line != "" and (line + " " + wd).length() > 17:
			lines.append(line)
			line = wd
		else:
			line = wd if line == "" else line + " " + wd
	if line != "":
		lines.append(line)
	if lines.size() > 3:
		lines = lines.slice(0, 3)
		lines[2] = (lines[2] as String).trim_suffix(",") + "…"   # (cut short: said so)
	return "\n".join(lines)


func _narrow_spots(n: int, per := 4) -> Array:
	var out := []
	var rows := ceili(n / float(per))
	var x0 := (WIDTH - per * NARROW_W - (per - 1) * 8.0) / 2.0
	for i in n:
		out.append(Vector2(x0 + (i % per) * (NARROW_W + 8), 834 - (rows - 1 - i / per) * 198))
	return out


## The Battle Modes page kind of battle `t` is on ("battle", "battle2"...).
func _battle_page_of(t: String) -> String:
	var i: int = Scenarios.TYPES.keys().filter(func(k): return k != "castle").find(t)
	for p in BATTLE_PAGES.size():
		i -= BATTLE_PAGES[p]
		if i < 0:
			return "battle" if p == 0 else "battle%d" % (p + 1)
	return "battle"


## Where n cards (up to three) sit in the top row, centred.
func _row_spots(n: int) -> Array:
	match n:
		1:
			return [Vector2(225, 636)]
		2:
			return [Vector2(122, 636), Vector2(327, 636)]
	return [Vector2(20, 636), Vector2(225, 636), Vector2(430, 636)]


## Classic, after the difficulty: the battlefield viewer. Start goes into the game on the
## battlefield showing ("<difficulty>|<map>", or just the difficulty on the meadow).
func show_battlefields(diff: String) -> void:
	if battlefields != null:
		return
	var v := MapViewer.new()
	v.records = get_parent().records_path
	v.setup(diff, Campaign.open_maps(), classic_map)
	battlefields = v
	v.start.connect(func(map: String):
		if picking:
			return
		classic_map = map
		picking = true
		fade_through_black(func():
			battlefields = null
			v.queue_free()
			mode_chosen.emit(diff + ("|" + map if map != "" else ""))))
	v.back.connect(func():
		classic_map = v.maps[v.at] if v.open_maps.has(v.maps[v.at]) else classic_map
		battlefields = null
		v.queue_free())
	add_child(v)
	_place_battlefields()


## The battlefield viewer covers the whole screen (not just the 640-wide middle), above the
## title screen: placed so when it opens, and again whenever the window changes (going full
## screen, say).
func _place_battlefields() -> void:
	if battlefields == null or not is_instance_valid(battlefields):
		return
	var view := get_viewport().get_visible_rect().size
	battlefields.position = Vector2(-offset.x, -offset.y) / ui_scale
	battlefields.size = view / ui_scale


## Battle Modes, a kind of battle chosen: the viewer, through its battlefields (its own
## scenarios and the campaign's battles of that kind). Start goes on to the difficulty;
## Back to the kinds of battle.
func show_battle_maps(t: String, first := "") -> void:
	if battlefields != null:
		return
	for c in mode_cards:
		if is_instance_valid(c):
			c.visible = false
	var v := MapViewer.new()
	v.records = get_parent().records_path
	v.setup_battles(t, Scenarios.of_type(t), Campaign, first)
	battlefields = v
	var close := func(then: String):
		battlefields = null
		v.queue_free()
		_show_cards(then)
	v.start.connect(func(id: String): close.call("bmd:" + id))
	v.back.connect(func(): close.call(_battle_page_of(t)))
	add_child(v)
	_place_battlefields()


func _battlefield_name(map: String) -> String:
	return "The Meadow" if map == "" else Maps.get_map(map).get("name", map)


## A difficulty's card (Classic, or a new campaign's), keyed `key`.
func _difficulty_card(diff: String, key: String) -> Array:
	var d: Dictionary = Data.DIFFICULTIES[diff]
	var lines := ["Castle %d HP" % roundi(Data.CASTLE_HP * d["castle"])]
	if d["cost"] < 1.0:
		lines.append("Everything %d%% cheaper" % roundi((1.0 - d["cost"]) * 100))
	elif d["cost"] > 1.0:
		lines.append("Everything %d%% pricier" % roundi((d["cost"] - 1.0) * 100))
	else:
		lines.append("Standard prices")
	lines.append("Fallen troops die after\n%ds unless revived" % int(d["down_time"]) if d["permadeath"] else "Fallen troops get\nback up after %ds" % int(d["down_time"]))
	return [key, d["name"], "\n".join(lines), d["color"], d["icon"], diff]


## Cards are 190 wide, three to a row; narrow ones (NARROW_W) go four to a row.
const NARROW_W := 150.0
const BATTLE_PAGES := [4, 6, 2]   # kinds of battle on each of the Battle Modes' pages (the first after Challenges and Freeplay)
const CHALLENGE_PAGE := 6    # challenges on Challenge mode's first page
const MEDAL_COLORS := [Color(0.85, 0.85, 0.9), Color(0.85, 0.6, 0.35), Color(0.85, 0.88, 0.95), Color(1.0, 0.85, 0.3)]
const Challenges = preload("res://scripts/mission/challenges.gd")
const Controls = preload("res://scripts/game/controls.gd")
const Share = preload("res://scripts/ui/share.gd")
const Saves = preload("res://scripts/game/saves.gd")
const Expedition = preload("res://scripts/expedition/expedition.gd")
const ExpData = preload("res://scripts/expedition/expedition_data.gd")


func _mode_card(m: Array, at: Vector2, delay: float, w := 190.0) -> Button:
	var b := _button(mode_screen, at + Vector2(0, 420), Vector2(w, 184), "")
	b.pivot_offset = b.size / 2
	b.modulate.a = 0.0
	var name := _label(b, Vector2(0, 10), Vector2(w, 36), m[3], 28)
	name.text = m[1]
	# Long names (the battlefields) shrink to fit the card.
	var size := 28
	while size > 14 and ThemeDB.fallback_font.get_string_size(m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w - 14.0:
		size -= 1
	_font_size(name, "font_size", size)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_font_color(name, "font_outline_color", Color.BLACK)
	name.add_theme_constant_override("outline_size", 4)
	var icon := TextureRect.new()
	icon.texture = m[4] if m[4] is Texture2D else Sprites.troop_icon(m[4])   # (a troop in the costume it wears)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size = Vector2(48, 48)
	icon.position = Vector2((w - 48.0) / 2.0, 42)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	var desc := _label(b, Vector2(4, 90), Vector2(w - 8.0, 86), Color(0.85, 0.85, 0.85), 13)   # room for four lines
	desc.text = m[2]
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Fly in from below, settling with a little overshoot.
	var t := create_tween().set_parallel()
	t.tween_property(b, "position", at, 0.55).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "modulate:a", 1.0, 0.3).set_delay(delay)
	# The character on the card bobs up and down, each a little out of step.
	var bob := create_tween().set_loops()
	bob.tween_property(icon, "position:y", 37.0, 0.5 + delay * 0.3).set_trans(Tween.TRANS_SINE)
	bob.tween_property(icon, "position:y", 42.0, 0.5 + delay * 0.3).set_trans(Tween.TRANS_SINE)
	icon.tree_exiting.connect(bob.kill)
	# Hovering lifts the card and sets the scene behind for that mode.
	var look: String = m[5] if m.size() > 5 else m[0]
	b.set_meta("look", look)
	b.mouse_entered.connect(func():
		if not picking:
			title_scene.set_look(look)
			create_tween().tween_property(b, "scale", Vector2(1.07, 1.07), 0.12))
	b.mouse_exited.connect(func():
		if not picking:
			title_scene.set_look("")
			create_tween().tween_property(b, "scale", Vector2.ONE, 0.12))
	return b


## The picked card pulses and bursts, the rest fall away, then the screen fades out
## and the game starts.
func _pick_mode(key: String, card: Button, cards: Array, title: Label, sub: Label) -> void:
	if picking:
		return
	picking = true
	title_scene.set_look(card.get_meta("look", key))
	for c in cards:
		c.disabled = c != card
		if c != card:
			var away := create_tween().set_parallel()
			away.tween_property(c, "scale", Vector2(0.6, 0.6), 0.3).set_ease(Tween.EASE_IN)
			away.tween_property(c, "modulate:a", 0.0, 0.3)
	for b in mode_banners:
		b.disabled = true
		create_tween().tween_property(b, "modulate:a", 0.0, 0.3)
	var pulse := create_tween()
	pulse.tween_property(card, "scale", Vector2(1.25, 1.25), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pulse.parallel().tween_property(card, "modulate", Color(1.8, 1.8, 1.8), 0.15)
	pulse.tween_property(card, "scale", Vector2(1.1, 1.1), 0.2)
	pulse.parallel().tween_property(card, "modulate", Color.WHITE, 0.2)
	# Sparks fly out from the card in its color.
	var center := card.position + card.size / 2
	var col: Color = (card.get_child(0) as Label).get_theme_color("font_color")
	for i in 16:
		var spark := ColorRect.new()
		spark.color = col
		spark.size = Vector2(6, 6)
		spark.position = center
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mode_screen.add_child(spark)
		var dir := Vector2.from_angle(i * TAU / 16.0 + randf_range(-0.15, 0.15))
		var fly := create_tween().set_parallel()
		fly.tween_property(spark, "position", center + dir * randf_range(110, 170), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		fly.tween_property(spark, "modulate:a", 0.0, 0.5).set_delay(0.15)
	var out := create_tween()
	out.tween_interval(0.55)
	out.tween_property(title, "modulate:a", 0.0, 0.2)
	out.parallel().tween_property(sub, "modulate:a", 0.0, 0.2)
	out.parallel().tween_property(card, "modulate:a", 0.0, 0.3)
	# Through black into whatever's next, set up out of sight (the field behind the title
	# screen is the meadow, which isn't where every mode is played).
	out.tween_callback(func(): fade_through_black(func(): mode_chosen.emit(key)))


## Fades the whole screen to black, runs `then` (which sets up the next screen out of
## sight), lets the field be painted, and fades back in.
func fade_through_black(then: Callable) -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.modulate.a = 0.0
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	var view := get_viewport().get_visible_rect().size
	black.position = Vector2(-offset.x, -offset.y) - Vector2(8, 8)
	black.size = view + Vector2(16, 16)
	black.z_index = 100
	add_child(black)
	var t := create_tween()
	t.tween_property(black, "modulate:a", 1.0, 0.3)
	t.tween_callback(then)
	t.tween_callback(func():
		# Still over whatever `then` put up (the map, a cutscene...), and still the whole
		# screen if the field's fitting changed.
		if is_instance_valid(black):
			move_child(black, get_child_count() - 1)
			black.position = Vector2(-offset.x, -offset.y) - Vector2(8, 8)
			black.size = get_viewport().get_visible_rect().size + Vector2(16, 16))
	t.tween_interval(0.12)   # a few frames for the battlefield to be painted
	t.tween_property(black, "modulate:a", 0.0, 0.35)
	t.tween_callback(black.queue_free)


## Sandbox bar along the top of the field: wave level, single-enemy spawns, clear.
func show_freeplay_bar() -> void:
	var bar := Panel.new()
	freeplay_bar = bar
	bar.add_theme_stylebox_override("panel", Forge.box("card"))
	bar.position = Vector2(2, 2)
	add_child(bar)
	var minus := _button(bar, Vector2(4, 12), Vector2(28, 30), "-")
	minus.tooltip_text = "Lower the wave level"
	minus.pressed.connect(func(): freeplay_level_changed.emit(-1))
	freeplay_level_label = _label(bar, Vector2(32, 16), Vector2(54, 24), Color(0.55, 0.8, 1.0), 15)
	freeplay_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := _button(bar, Vector2(86, 12), Vector2(28, 30), "+")
	plus.tooltip_text = "Raise the wave level"
	plus.pressed.connect(func(): freeplay_level_changed.emit(1))
	# The foes a page at a time, big enough to tell apart (names in the tooltip); the
	# arrows either side bring up the next or the last few.
	freeplay_prev = _button(bar, Vector2.ZERO, Vector2(24, FREEPLAY_ICON), "<")
	freeplay_prev.tooltip_text = "The previous foes"
	freeplay_prev.pressed.connect(func(): _freeplay_turn(-1))
	freeplay_next = _button(bar, Vector2.ZERO, Vector2(24, FREEPLAY_ICON), ">")
	freeplay_next.tooltip_text = "More foes"
	freeplay_next.pressed.connect(func(): _freeplay_turn(1))
	for kind in Data.ENEMIES:
		var b := _button(bar, Vector2.ZERO, Vector2(FREEPLAY_ICON, FREEPLAY_ICON), "")
		b.icon = Sprites.frames(kind)[0]
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", int(FREEPLAY_ICON) - 8)
		b.pressed.connect(func(): freeplay_spawn_pressed.emit(kind))
		freeplay_spawn_buttons[kind] = b
	freeplay_clear = _button(bar, Vector2.ZERO, Vector2(102, 30), "Clear field")
	_font_size(freeplay_clear, "font_size", 13)
	freeplay_clear.pressed.connect(func(): freeplay_clear_pressed.emit())
	_layout_freeplay()


## How many foe buttons fit on one page of Freeplay's bar.
func _freeplay_per_page() -> int:
	var room := ui_w - 120.0 - 114.0 - 2.0 * 28.0   # (the level, Clear field, the two arrows)
	if _freeplay_two_rows():
		room = ui_w - 12.0 - 2.0 * 28.0   # (a row of their own: just the arrows beside them)
	return clampi(int((room + 3.0) / (FREEPLAY_ICON + 3.0)), 1, freeplay_spawn_buttons.size())


func _freeplay_two_rows() -> bool:
	return ui_w < FREEPLAY_TWO_ROWS_UNDER


## How tall Freeplay's bar is: one row, or two on a narrow screen.
func freeplay_bar_h() -> float:
	return FREEPLAY_BAR_H + (FREEPLAY_ICON + 4.0 if _freeplay_two_rows() else 0.0)


func _freeplay_pages() -> int:
	var per := _freeplay_per_page()
	return (freeplay_spawn_buttons.size() + per - 1) / per


## Turns Freeplay's foe buttons a page on (dir 1) or back (-1), wrapping round.
func _freeplay_turn(dir: int) -> void:
	freeplay_page = posmod(freeplay_page + dir, _freeplay_pages())
	_layout_freeplay()


func _layout_freeplay() -> void:
	freeplay_bar.size = Vector2(ui_w - 4, freeplay_bar_h())
	freeplay_clear.position = Vector2(ui_w - 114, 12)
	var per := _freeplay_per_page()
	var pages := _freeplay_pages()
	freeplay_page = clampi(freeplay_page, 0, pages - 1)
	var y := (FREEPLAY_BAR_H - FREEPLAY_ICON) / 2.0
	var left := 120.0
	if _freeplay_two_rows():
		y = FREEPLAY_BAR_H - 4.0   # (the second row, under the level and Clear field)
		left = 6.0
	freeplay_prev.position = Vector2(left, y)
	freeplay_prev.visible = pages > 1
	var x0 := left + (28.0 if pages > 1 else 0.0)
	var i := 0
	for kind in freeplay_spawn_buttons:
		var b: Button = freeplay_spawn_buttons[kind]
		var slot := i - freeplay_page * per
		b.visible = slot >= 0 and slot < per
		b.position = Vector2(x0 + slot * (FREEPLAY_ICON + 3.0), y)
		b.size = Vector2(FREEPLAY_ICON, FREEPLAY_ICON)
		i += 1
	freeplay_next.position = Vector2(x0 + per * (FREEPLAY_ICON + 3.0) + 1.0, y)
	freeplay_next.visible = pages > 1


func hide_mode_select() -> void:
	if mode_screen:
		mode_screen.queue_free()
		mode_screen = null


## Keeps a 640-wide overlay in the middle of the screen (and above the hover card).
func _center(c: Control) -> void:
	centered.append(c)
	_place_centered(c)
	hide_hover()


## Where a 640-wide overlay goes. On the desktop: in the middle. On a phone, one of three:
##   meta "phone": it lays itself out for the phone (the title, the story box): put at the
##     top-left, the size of the screen;
##   meta "fit_w" (a dialog's board width): drawn as large as it can be with the board
##     still on the screen (no larger than on the desktop);
##   anything else (the campaign map, cutscenes): shrunk to the phone's width, in the
##     middle of the screen, so none of it is cut off.
func _place_centered(c: Control) -> void:
	if not compact:
		c.scale = Vector2.ONE
		c.position.x = (ui_w - WIDTH) / 2.0
		return
	if c.get_meta("phone", false):
		c.scale = Vector2.ONE
		c.position = Vector2.ZERO
		c.size = Vector2(ui_w, ui_h)
		return
	var k := ui_w / WIDTH
	if c.has_meta("fit_w"):
		k = minf(1.0, (ui_w - 8.0) / float(c.get_meta("fit_w")))
	elif not c.has_meta("backdrop"):
		# Shrunk to fit, it doesn't reach the top and bottom of a phone: a dark backdrop
		# behind it covers the rest (and keeps clicks off the game underneath).
		var back := ColorRect.new()
		back.color = Color(0.06, 0.05, 0.04)
		back.position = Vector2(-2000, -2000)
		back.size = Vector2(WIDTH + 4000, HEIGHT + 4000)
		back.mouse_filter = Control.MOUSE_FILTER_STOP
		back.show_behind_parent = true
		c.add_child(back)
		c.move_child(back, 0)
		c.set_meta("backdrop", back)
	c.scale = Vector2(k, k)
	c.position = Vector2((ui_w - WIDTH * k) / 2.0, maxf(0.0, (ui_h - HEIGHT * k) / 2.0))


## A copy of a full-screen dim's colour reaching well past the game's 640x960, so
## it also covers the scenery around the field on a wide or tall screen.
func _bleed(dim: ColorRect) -> ColorRect:
	var r := ColorRect.new()
	r.color = dim.color
	r.position = Vector2(-2000, -2000)
	r.size = Vector2(WIDTH + 4000, HEIGHT + 4000)
	r.mouse_filter = Control.MOUSE_FILTER_STOP   # (nothing beyond the middle can be clicked through it either)
	r.show_behind_parent = true
	dim.add_child(r)
	dim.color = Color(0, 0, 0, 0)   # the copy does the dimming, so the middle isn't darkened twice
	return r



## Sets a Forge board behind everything on a dimmed screen (the menu box, the end
## screens): framed round its contents, with room to spare.
func _board_behind(dim: Control, pad := Vector2(36, 28)) -> void:
	var r := Rect2()
	var first := true
	for c in dim.get_children():
		if not c is Control or c.show_behind_parent or c.size.x >= WIDTH - 1.0 and c is Label and (c as Label).text == "":
			continue
		var cr := Rect2(c.position, c.size)
		if c is Label:
			# A label as wide as the screen only needs its words' width.
			var l := c as Label
			var tw := 0.0
			for line in l.text.split("\n"):
				tw = maxf(tw, l.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
			if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
				cr = Rect2(c.position.x + (c.size.x - tw) / 2.0, c.position.y, tw, c.size.y)
		r = cr if first else r.merge(cr)
		first = false
	if first:
		return
	r = r.grow_individual(pad.x, pad.y, pad.x, pad.y)
	r.position.x = minf(r.position.x, (WIDTH - 420.0) / 2.0)
	r.end.x = maxf(r.end.x, (WIDTH + 420.0) / 2.0)
	var board := Panel.new()
	board.add_theme_stylebox_override("panel", Forge.box("dialog"))
	board.position = r.position
	board.size = r.size
	dim.set_meta("fit_w", r.size.x)
	_place_centered(dim)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(board)
	dim.move_child(board, 0)


## Pauses the game and asks before throwing the current run away.
func show_menu_confirm() -> void:
	if menu_dim != null and is_instance_valid(menu_dim):
		return   # (already up)
	get_tree().paused = true
	var dim := ColorRect.new()
	menu_dim = dim
	dim.color = Color(0, 0, 0, 0.7)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	var title := _label(dim, Vector2(0, 360), Vector2(WIDTH, 40), Color.WHITE, 28)
	title.text = "Return to the menu?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(dim, Vector2(0, 404), Vector2(WIDTH, 26), Color(0.8, 0.8, 0.8), 16)
	var m = get_parent()
	var kept: bool = m.saves.save()
	sub.text = "This game's progress will be lost."
	if kept:
		sub.text = "It's saved here: pick it up again with Continue on the main menu."
	elif m.waves.survival() and m.started and not m.game_over and m.waves.waves_survived() > 0:
		sub.text = "The %d wave%s survived so far still count toward your best." % [m.waves.waves_survived(), "" if m.waves.waves_survived() == 1 else "s"]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var leave := _button(dim, Vector2(150, 460), Vector2(160, 50), "Save and leave" if kept else "Leave game")
	leave.pressed.connect(func():
		get_tree().paused = false
		menu_confirmed.emit())
	var stay := _button(dim, Vector2(330, 460), Vector2(160, 50), "Keep playing")
	stay.pressed.connect(func():
		get_tree().paused = false
		dim.queue_free())
	_volume_sliders(dim, 150.0, 550.0)
	_display_rows(dim, 150.0, 646.0)
	_board_behind(dim)


## Pauses the game and asks before selling a whole group (a misclick mustn't cost an army).
func show_sell_confirm(count: int, total: int) -> void:
	if sell_dim != null and is_instance_valid(sell_dim):
		return   # (already up)
	get_tree().paused = true
	var dim := ColorRect.new()
	sell_dim = dim
	dim.color = Color(0, 0, 0, 0.7)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	var title := _label(dim, Vector2(0, 380), Vector2(WIDTH, 40), Color.WHITE, 28)
	title.text = "Sell %d troop%s for %dg?" % [count, "" if count == 1 else "s", total]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(dim, Vector2(0, 424), Vector2(WIDTH, 26), Color(0.8, 0.8, 0.8), 16)
	sub.text = "Each goes for 60% of what was spent on it. Downed troops aren't sold."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var yes := _button(dim, Vector2(150, 470), Vector2(160, 50), "Sell all")
	yes.theme_type_variation = "ForgePrimary"
	yes.pressed.connect(func():
		get_tree().paused = false
		dim.queue_free()
		sell_all_confirmed.emit())
	var no := _button(dim, Vector2(330, 470), Vector2(160, 50), "Keep them")
	no.pressed.connect(func():
		get_tree().paused = false
		dim.queue_free())
	_board_behind(dim)


## Music and sound effects volume sliders (saved for next time), with a percentage
## beside each. Used by the in-game Menu and the title screen's Settings.
func _volume_sliders(parent: Control, x: float, y0: float) -> void:
	var audio = get_parent().audio
	if audio == null:
		return
	var rows := [["Music", audio.music_volume, audio.set_music_volume], ["Sound effects", audio.sfx_volume, audio.set_sfx_volume]]
	for i in rows.size():
		var y := y0 + i * 48.0
		var l := _label(parent, Vector2(x, y), Vector2(130, 30), Color(0.9, 0.9, 0.85), 17)
		l.text = rows[i][0]
		var slider := HSlider.new()
		slider.position = Vector2(x + 132, y + 4)
		slider.size = Vector2(190, 24)
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = rows[i][1]
		slider.focus_mode = Control.FOCUS_NONE
		var pct := _label(parent, Vector2(x + 330, y), Vector2(56, 30), Color(1, 0.85, 0.3), 16)
		pct.text = "%d%%" % roundi(rows[i][1] * 100)
		var setter: Callable = rows[i][2]
		slider.value_changed.connect(func(v):
			setter.call(v)
			pct.text = "%d%%" % roundi(v * 100))
		if i == 1:
			slider.drag_ended.connect(func(_changed): audio.play("coin"))   # a sample at the new volume
		parent.add_child(slider)


## The effects and combat text settings (game/clutter.gd): a button for each that steps
## through its levels, saved for next time. Under the volumes in the Menu and Settings.
func _display_rows(parent: Control, x: float, y0: float) -> void:
	var rows := [["Effects", "fx", Clutter.FX_NAMES], ["Combat text", "text", Clutter.TEXT_NAMES]]
	for i in rows.size():
		var y := y0 + i * 48.0
		var l := _label(parent, Vector2(x, y), Vector2(130, 30), Color(0.9, 0.9, 0.85), 17)
		l.text = rows[i][0]
		var which: String = rows[i][1]
		var names: Array = rows[i][2]
		var b := _button(parent, Vector2(x + 132, y - 2), Vector2(190, 36), names[Clutter.fx if which == "fx" else Clutter.text])
		b.name = "clutter_" + which
		b.tooltip_text = "Fewer effects and floating words keep big battles readable" if which == "fx" \
				else "All: every number and name. Key only: no gold or damage numbers. Off: no floating words"
		b.pressed.connect(func():
			if which == "fx":
				Clutter.set_levels((Clutter.fx + 2) % 3, Clutter.text)   # (Full, Reduced, Minimal, round again)
			else:
				Clutter.set_levels(Clutter.fx, (Clutter.text + 2) % 3)
			b.text = names[Clutter.fx if which == "fx" else Clutter.text])


## The title screen's Settings panel: sound volumes, the effects and combat text, and a button to close it.
func show_settings() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Forge.box("dialog"))
	panel.position = Vector2(90, 254)
	panel.size = Vector2(460, 446)
	dim.add_child(panel)
	dim.set_meta("fit_w", 470.0)
	_place_centered(dim)
	var title := _label(panel, Vector2(0, 16), Vector2(460, 40), Color(1, 0.85, 0.3), 30)
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(panel, Vector2(30, 66), Vector2(400, 22), Color(0.75, 0.75, 0.72), 14)
	sub.text = "Volume"
	_volume_sliders(panel, 30.0, 96.0)
	var sub2 := _label(panel, Vector2(30, 192), Vector2(400, 22), Color(0.75, 0.75, 0.72), 14)
	sub2.text = "Display"
	_display_rows(panel, 30.0, 222.0)
	var sub3 := _label(panel, Vector2(30, 324), Vector2(400, 22), Color(0.75, 0.75, 0.72), 14)
	sub3.text = "Outfits"
	var wardrobe := _button(panel, Vector2(170, 318), Vector2(260, 36), "Wardrobe")
	wardrobe.name = "wardrobe"
	wardrobe.tooltip_text = "Dress each troop in its own outfits or another costume"
	wardrobe.pressed.connect(show_wardrobe)
	var close := _button(panel, Vector2(310, 386), Vector2(120, 42), "Done")
	close.pressed.connect(dim.queue_free)
	var codex := _button(panel, Vector2(170, 386), Vector2(120, 42), "Codex")
	codex.name = "codex"
	codex.tooltip_text = "How everything works, from the game's own numbers"
	codex.pressed.connect(show_codex)
	var credits := _button(panel, Vector2(30, 386), Vector2(120, 42), "Credits")
	credits.pressed.connect(show_credits)
	panel.scale = Vector2(0.9, 0.9)
	panel.pivot_offset = panel.size / 2
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The field guide's card (game/guide.gd): a mechanic met for the first time, said in a
## line or two at the top of the field, with a button to its Codex page (the battle paused
## while it's read). Goes by itself after `life` seconds, or with Got it.
func show_guide(title_text: String, text: String, section: String, life: float) -> Control:
	var old := get_node_or_null("guide_card")
	if old != null:
		old.free()
	var w := minf(ui_w - 16.0, 560.0)
	var card := Panel.new()
	card.name = "guide_card"
	card.add_theme_stylebox_override("panel", Forge.box("dialog"))
	card.size = Vector2(w, 132)
	card.position = Vector2((ui_w - w) / 2.0, 150)   # (below the scouts' report)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card)
	var head := _label(card, Vector2(14, 8), Vector2(w - 28, 24), Color(1, 0.85, 0.3), 18)
	head.text = "Field guide: " + title_text
	var body := _label(card, Vector2(14, 34), Vector2(w - 28, 56), Color(0.92, 0.92, 0.88), 14)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = Controls.say(text)
	var ok := _button(card, Vector2(w - 124, 92), Vector2(110, 32), "Got it")
	ok.pressed.connect(card.queue_free)
	var idx := -1
	var secs: Array = Codex.sections()
	for i in secs.size():
		if secs[i]["title"] == section:
			idx = i
	if idx >= 0:
		var more := _button(card, Vector2(w - 284, 92), Vector2(150, 32), "Read more")
		more.name = "more"
		more.pressed.connect(func():
			var m = get_parent()
			if m != null and m.started and not m.game_over and not m.modes.paused:
				m.modes.set_paused(true)   # (P to go on)
			card.queue_free()
			show_codex(idx))
	var t := create_tween()
	t.tween_interval(life)
	t.tween_property(card, "modulate:a", 0.0, 0.6)
	t.tween_callback(card.queue_free)
	return card


## The Codex (Settings): how the expansion's systems work, built from the game's own data
## (game/codex.gd, also written out for the web page by tools/codex_gen.gd). A page of its
## sections, each opening on its own page; Back returns to the list.
func show_codex(section := -1) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	dim.set_meta("codex", true)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Forge.box("dialog"))
	panel.position = Vector2(20, 50)
	panel.size = Vector2(600, 940)
	dim.add_child(panel)
	dim.set_meta("fit_w", 610.0)
	_place_centered(dim)
	var secs: Array = Codex.sections()
	var title := _label(panel, Vector2(0, 14), Vector2(600, 40), Color(1, 0.85, 0.3), 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 70)
	scroll.size = Vector2(572, 790)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	if section < 0:
		title.text = "Codex"
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		scroll.add_child(grid)
		for i in secs.size():
			var b := Button.new()
			b.text = str(secs[i]["title"])
			b.custom_minimum_size = Vector2(276, 48)
			b.focus_mode = Control.FOCUS_NONE
			b.clip_text = true
			b.name = "section_%d" % i
			var idx := i
			b.pressed.connect(func():
				dim.queue_free()
				show_codex(idx))
			grid.add_child(b)
	else:
		var s: Dictionary = secs[clampi(section, 0, secs.size() - 1)]
		title.text = str(s["title"])
		var text := RichTextLabel.new()
		text.name = "text"
		text.bbcode_enabled = false
		text.fit_content = true
		text.custom_minimum_size = Vector2(556, 0)
		text.add_theme_font_size_override("normal_font_size", 17)
		text.add_theme_color_override("default_color", Color(0.92, 0.9, 0.84))
		text.add_theme_constant_override("paragraph_separation", 10)
		var body := ""
		for l in s["lines"]:
			body += "• %s\n" % l
		text.text = Controls.say(body.strip_edges())
		scroll.add_child(text)
	var close := _button(panel, Vector2(310 if section >= 0 else 240, 876), Vector2(120, 44), "Done")
	close.pressed.connect(dim.queue_free)
	if section >= 0:
		var back := _button(panel, Vector2(170, 876), Vector2(120, 44), "Back")
		back.name = "back"
		back.pressed.connect(func():
			dim.queue_free()
			show_codex())


## The Wardrobe (title menu): each troop in its own outfits ("Default") or its other
## costume (Sprites.SKINS), with how it looks plain and at tier 3 in each path. Kept in
## the settings, not a save (game/wardrobe.gd).
func show_wardrobe() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	dim.set_meta("wardrobe", true)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Forge.box("dialog"))
	panel.position = Vector2(20, 50)
	panel.size = Vector2(600, 940)
	dim.add_child(panel)
	dim.set_meta("fit_w", 610.0)
	_place_centered(dim)
	var title := _label(panel, Vector2(0, 14), Vector2(600, 40), Color(1, 0.85, 0.3), 30)
	title.text = "Wardrobe"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(panel, Vector2(20, 58), Vector2(560, 22), Color(0.75, 0.75, 0.72), 14)
	sub.text = "Each troop's look: plain, then at tier 3 in each path"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 90)
	scroll.size = Vector2(572, 770)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for kind in Sprites.SKINS:
		list.add_child(_wardrobe_row(kind))
	var close := _button(panel, Vector2(240, 876), Vector2(120, 44), "Done")
	close.pressed.connect(func():
		dim.queue_free()
		_show_cards("top"))   # (the menu's cards show the troops as now dressed)


## One troop in the Wardrobe: its name, a button for each costume, and that costume's looks.
func _wardrobe_row(kind: String) -> Control:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(556, 84)
	row.add_theme_stylebox_override("panel", Forge.box("dialog"))
	row.name = kind
	var d: Dictionary = Data.Troops.WARRIORS[kind]
	var name := _label(row, Vector2(12, 6), Vector2(220, 26), Color(1, 0.9, 0.6), 19)
	name.text = d["name"]
	var choices := [["", "Default"]]
	for sk in Sprites.SKINS[kind]:
		choices.append([sk, Sprites.SKINS[kind][sk]])
	var buttons := []
	var icons := []
	for p in 5:
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.size = Vector2(56, 56)
		icon.position = Vector2(244 + p * 62, 14)
		icon.tooltip_text = "Plain" if p == 0 else str(d["paths"][p - 1]["name"]) if p - 1 < d["paths"].size() else ""
		row.add_child(icon)
		icons.append(icon)
	var dress := func():
		var look := Sprites.look_kind(kind)
		for p in 5:
			var outfit := "%s_p%d" % [look, p - 1]
			icons[p].texture = Sprites.frames(outfit if p > 0 and Sprites.SPRITES.has(outfit) else look)[0]
		for b in buttons:
			b.button_pressed = b.get_meta("skin") == Wardrobe.wearing(kind)
			b.modulate = Color.WHITE if b.button_pressed else Color(0.6, 0.6, 0.6)   # (the costume worn stands out)
	for i in choices.size():
		var b := _button(row, Vector2(12 + i * 112, 38), Vector2(106, 36), choices[i][1])
		_font_size(b, "font_size", 14 if choices[i][1].length() < 13 else 12)
		b.toggle_mode = true
		b.set_meta("skin", choices[i][0])
		b.pressed.connect(func():
			Wardrobe.choose(kind, choices[i][0])
			dress.call())
		buttons.append(b)
	dress.call()
	return row


const CREDITS := """Hold the Line

Music and sound effects are composed in code by the game itself.

Made with the Godot Engine (godotengine.org).

Fonts, each under the SIL Open Font License 1.1 (openfontlicense.org):
Jersey 10 - Copyright 2023 The Soft Type Project Authors
Pixelify Sans - Copyright 2021 The Pixelify Sans Project Authors
Silkscreen - Copyright 2001 The Silkscreen Project Authors

Portions of this software are copyright (c) The FreeType Project (www.freetype.org). All rights reserved.
ENet - Copyright (c) 2002-2020 Lee Salzman (MIT license).
Mbed TLS - Copyright The Mbed TLS Contributors (Apache License 2.0)."""


## Credits and the notices the engine and fonts ask to ship with the game.
func show_credits() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Forge.box("dialog"))
	panel.position = Vector2(40, 140)
	panel.size = Vector2(560, 720)
	dim.add_child(panel)
	dim.set_meta("fit_w", 570.0)
	_place_centered(dim)
	var title := _label(panel, Vector2(0, 16), Vector2(560, 40), Color(1, 0.85, 0.3), 30)
	title.text = "Credits"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(24, 66)
	scroll.size = Vector2(512, 572)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var body := Label.new()
	body.custom_minimum_size = Vector2(496, 0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", Color(0.85, 0.85, 0.82))
	body.text = CREDITS + "\n\n--- Godot Engine ---\n" + Engine.get_license_text()
	scroll.add_child(body)
	var close := _button(panel, Vector2(220, 656), Vector2(120, 42), "Back")
	close.pressed.connect(dim.queue_free)


## survived = waves cleared this game; previous = this mode's record before it.
func show_end(won: bool, survived: int, previous: int, endless: bool, why := "", share := "") -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	var title := _label(dim, Vector2(0, 320), Vector2(WIDTH, 60),
			Color(1, 0.85, 0.3) if won or survived > previous else Color(1, 0.4, 0.35), 44)
	title.text = "Victory!" if won else (why if why != "" else "The castle has fallen")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(dim, Vector2(0, 390), Vector2(WIDTH, 30), Color.WHITE, 20)
	if won:
		sub.text = "You held out through all %d waves." % survived
	elif endless:
		sub.text = "You survived %d waves, %d past wave %d." % [survived, survived - Data.FINAL_WAVE, Data.FINAL_WAVE]
	else:
		sub.text = "You survived %d wave%s." % [survived, "" if survived == 1 else "s"]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rec := _label(dim, Vector2(0, 424), Vector2(WIDTH, 26), Color(1, 0.85, 0.3), 16)
	rec.text = "New best!" if survived > previous else "Best: %d waves" % previous
	rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn := _button(dim, Vector2(220, 480), Vector2(200, 56), "Play again")
	btn.pressed.connect(func(): restart_pressed.emit())
	_share_button(dim, Rect2(110, 546, 420, 46), share)
	_board_behind(dim)


## The battle's result to send to friends (share.gd): a phone's own way of sharing where it
## has one, else copied, to paste anywhere.
func _share_button(dim: Control, r: Rect2, share: String) -> void:
	if share == "":
		return
	var b := _button(dim, r.position, r.size, "Share result" if touch else "Copy result to share")
	b.pressed.connect(func():
		Share.send(share, touch, func(how: String):
			if is_instance_valid(b):
				b.text = {"copied": "Copied! Paste it anywhere", "shared": "Shared!", "box": "Copy it from the box"}.get(how, b.text)))


## The end of a Battle Modes scenario: how it went, the best result, and Play again.
func show_battle_end(won: bool, name: String, summary: String, record: String, again_key: String, survived := -1, again_label := "Play again", share := "") -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	var title := _label(dim, Vector2(0, 280), Vector2(WIDTH, 60), Color(1, 0.85, 0.3) if won or record == "New best!" else Color(1, 0.4, 0.35), 44)
	title.text = "Victory!" if won else "The line has broken"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if survived >= 0:
		var held := _label(dim, Vector2(0, 340), Vector2(WIDTH, 30), Color.WHITE, 22)
		held.text = "You survived %d wave%s" % [survived, "" if survived == 1 else "s"]
		held.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(dim, Vector2(40, 372), Vector2(WIDTH - 80, 50), Color(0.85, 0.85, 0.85), 16)
	sub.text = name + (": " + summary if summary != "" else "")
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rec := _label(dim, Vector2(0, 424), Vector2(WIDTH, 26), Color(1, 0.85, 0.3), 16)
	rec.text = record
	rec.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var again := _button(dim, Vector2(110, 470), Vector2(200, 56), again_label)
	again.pressed.connect(func(): battle_again.emit(again_key))
	var menu := _button(dim, Vector2(330, 470), Vector2(200, 56), "Main menu")
	menu.pressed.connect(func(): restart_pressed.emit())
	_share_button(dim, Rect2(110, 540, 420, 46), share)
	_board_behind(dim)


# --- Campaign ----------------------------------------------------------------

## A story scene over everything; `then` runs once it's over (or skipped).
## A story: the allies' lines in the dialogue box, and the enemy's (the Ogre King's and
## his heralds') each as a cutscene of their own (unless marked "box"), in order. Esc skips the rest of it.
func play_story(lines: Array, then: Callable = Callable()) -> void:
	if foe_card != null and is_instance_valid(foe_card):
		foe_card.queue_free()   # (a new foe's card isn't left over the story)
		foe_card = null
	if lines.is_empty():
		if then.is_valid():
			then.call()
		return
	# The next run of lines with the same kind of speaker.
	var villain: bool = _cutscene_line(lines[0])
	var n := 0
	while n < lines.size() and _cutscene_line(lines[n]) == villain:
		n += 1
	var rest := lines.slice(n)
	var next := func(skipped: bool):
		story = null
		if skipped or rest.is_empty():
			if then.is_valid():
				then.call()
		else:
			play_story(rest, then)
	if villain:
		var c := Cutscene.new()
		c.scenes = lines.slice(0, n).map(func(l): return {"scene": l.get("scene", l.get("who", "")), "who": l.get("who", ""), "text": l["text"]})
		story = c
		scene_music = "villain" if lines.slice(0, n).any(func(l): return VILLAINS.has(l.get("who", ""))) else "story"
		c.finished.connect(func():
			scene_music = ""
			centered.erase(c)
			next.call(c.skipped))
		add_child(c)
		_center(c)
		return
	var s := Story.new()
	s.setup(lines.slice(0, n))
	if compact:
		s.phone = true
		s.phone_size = Vector2(ui_w, ui_h)
		s.set_meta("phone", true)
	story = s
	s.finished.connect(func():
		next.call(s.skipped))
	add_child(s)
	_center(s)


## Whether a story line plays as a cutscene of its own: the enemy's, unless it's marked
## "box" (a villain who's there on the battlefield talks in the dialogue box like anyone).
func _cutscene_line(line: Dictionary) -> bool:
	return (VILLAINS.has(line.get("who", "")) or line.has("scene")) and not line.get("box", false)


## The campaign's prologue cutscene; `then` runs once it's over (or skipped).
func play_prologue(then: Callable) -> void:
	var c := Cutscene.new()
	story = c   # the game takes no input underneath it
	scene_music = "story"
	c.finished.connect(func():
		story = null
		scene_music = ""
		centered.erase(c)
		then.call())
	add_child(c)
	_center(c)


func show_world_map(campaign) -> Control:
	hide_world_map()
	var m := WorldMap.new()
	m.campaign = campaign
	m.ability_icon = func(key): return _power_icon(key, 3)
	m.story_player = play_story
	world_map = m
	add_child(m)
	_center(m)
	return m


## The Expedition's road between battles (scripts/expedition/expedition_view.gd).
func show_expedition(trip) -> Control:
	hide_world_map()
	var v := preload("res://scripts/expedition/expedition_view.gd").new()
	v.setup(self, trip)
	world_map = v   # (one full-screen map at a time: hide_world_map takes it away too)
	add_child(v)
	_center(v)
	return v


func hide_world_map() -> void:
	if world_map:
		centered.erase(world_map)
		world_map.queue_free()
		world_map = null


## Before a long operation with checkpoints: where to begin it, from the beginning or as
## the army stood at any field it's reached. `pick` gets the field (0: the beginning).
func show_start_choice(mission_name: String, cps: Array, pick: Callable) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	var title := _label(dim, Vector2(0, 250), Vector2(WIDTH, 44), Color(1, 0.85, 0.3), 30)
	title.text = "Where to begin?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(dim, Vector2(40, 298), Vector2(WIDTH - 80, 44), Color(0.9, 0.88, 0.82), 16)
	sub.text = "%s: from the beginning, or as your army stood when it reached a field it's fought through." % mission_name
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var starts: Array = [[0, "From the beginning"]] + cps.map(func(c): return [c[0], "From " + str(c[1])])
	for i in starts.size():
		var z: int = starts[i][0]
		var b := _button(dim, Vector2(170, 360 + i * 62), Vector2(300, 52), starts[i][1])
		_fit_text(b, 18, b.size.x - 14.0)
		b.pressed.connect(func():
			dim.queue_free()
			pick.call(z))
	var cancel := _button(dim, Vector2(220, 372 + starts.size() * 62), Vector2(200, 44), "Cancel")
	cancel.pressed.connect(func(): dim.queue_free())
	_board_behind(dim)


## A choice to make mid-battle (going on to the next field, say): a title, what each choice
## means, and a button per option ([label, Callable or null to just close, tooltip]); the
## last option is the "not yet" one. Returns the dialog (closed by any button).
var choice_box: Control = null

func show_choice(title_text: String, body: String, options: Array) -> Control:
	if choice_box != null and is_instance_valid(choice_box):
		choice_box.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	choice_box = dim
	var top := 230.0
	var title := _label(dim, Vector2(30, top), Vector2(WIDTH - 60, 44), Color(1, 0.85, 0.3), 28)
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fit_label(title, 16)
	var sub := _label(dim, Vector2(40, top + 50), Vector2(WIDTH - 80, 190), Color(0.92, 0.9, 0.84), 16)
	sub.text = body
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fit_label(sub, 11)
	for i in options.size():
		var o: Array = options[i]
		var last := i == options.size() - 1 and options.size() > 1
		var b := _button(dim, Vector2(150 if not last else 210, top + 252 + i * 60), Vector2(340 if not last else 220, 50 if not last else 42), str(o[0]))
		_fit_text(b, 17, b.size.x - 14.0)
		if o.size() > 2:
			b.tooltip_text = str(o[2])
		var then = o[1]
		b.pressed.connect(func():
			dim.queue_free()
			if then is Callable and then.is_valid():
				then.call())
	_board_behind(dim)
	return dim


## A mission is over: won (on to the map, where its story and reward wait) or lost
## (try it again, or go back to the map; nothing is lost either way).
func show_campaign_end(won: bool, mission: Dictionary, survived: int, summary := "") -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.size = Vector2(WIDTH, HEIGHT)
	add_child(dim)
	_center(dim)
	_bleed(dim)
	var title := _label(dim, Vector2(0, 300), Vector2(WIDTH, 60), Color(1, 0.85, 0.3) if won else Color(1, 0.4, 0.35), 44)
	title.text = "Victory!" if won else "The line has broken"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(dim, Vector2(40, 370), Vector2(WIDTH - 80, 60), Color.WHITE, 18)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var open_ended: bool = int(mission.get("waves", 0)) >= 99   # (won by its objective, not by a count of waves)
	if won:
		if open_ended and summary != "":
			sub.text = "%s: won!\n%s" % [mission["name"], summary]
		else:
			sub.text = "%s: you held through all %d waves." % [mission["name"], mission["waves"]] + ("\n" + summary if summary != "" else "")
		var go := _button(dim, Vector2(200, 460), Vector2(240, 56), "Continue to the map")
		go.pressed.connect(func(): campaign_map.emit())
	else:
		var cps: Array = Campaign.checkpoints_for(Campaign.mission_id)
		var cp: String = get_parent().rules.checkpoint_name() if get_parent() != null and get_parent().get("rules") != null else ""
		sub.text = (summary + " " if summary != "" else "%s: you held %d of %d waves. " % [mission["name"], survived, mission["waves"]]) + \
				("What your troops learned since %s half counts; the rest waits for the win. Start again from:" % cp if cp != "" else "Half of what your troops learned still counts; try again.")
		if not cps.is_empty():
			# A long operation: again from the beginning, or from any field it reached.
			var starts: Array = [[0, "The beginning"]] + cps
			var n := starts.size() + 1
			var bw := (WIDTH - 40.0 - 8.0 * (n - 1)) / n
			var btns := []
			for i in starts.size():
				var z: int = starts[i][0]
				var b := _button(dim, Vector2(20 + i * (bw + 8.0), 460), Vector2(bw, 56), str(starts[i][1]))
				b.tooltip_text = "Play the whole operation again" if z == 0 else "Take it up again as the army stood when it reached %s" % starts[i][1]
				b.pressed.connect(func():
					Campaign.op_resume_zone = z
					campaign_retry.emit())
				btns.append(b)
			var map_btn := _button(dim, Vector2(20 + starts.size() * (bw + 8.0), 460), Vector2(bw, 56), "Back to the map")
			map_btn.pressed.connect(func(): campaign_map.emit())
			btns.append(map_btn)
			for b in btns:
				_fit_text(b, 17, b.size.x - 10.0)
		else:
			var again := _button(dim, Vector2(110, 460), Vector2(200, 56), "Try again")
			again.pressed.connect(func(): campaign_retry.emit())
			var map_btn := _button(dim, Vector2(330, 460), Vector2(200, 56), "Back to the map")
			map_btn.pressed.connect(func(): campaign_map.emit())
	# A flawless win (or what spoiled it), on its own line under the buttons.
	if won and flawless_note.size() == 2 and flawless_note[0] != "":
		var fl := _label(dim, Vector2(30, 528), Vector2(WIDTH - 60, 22), Color(1.0, 0.85, 0.3) if flawless_note[1] else Color(0.75, 0.72, 0.68), 15)
		fl.text = flawless_note[0]
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flawless_note = []
	# What each unit learned: XP earned, and any training points it reached.
	var earned: Array = Campaign.last_battle.keys()
	earned.sort_custom(func(a, b): return Campaign.last_battle[a][0] > Campaign.last_battle[b][0])
	if not earned.is_empty():
		var head := _label(dim, Vector2(0, 572), Vector2(WIDTH, 24), Color(1, 0.85, 0.3), 17)
		head.text = "Experience"
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for i in mini(earned.size(), 8):
			var kind: String = earned[i]
			var got: Array = Campaign.last_battle[kind]
			var line := _label(dim, Vector2(WIDTH / 2.0 - 240, 602 + i * 24), Vector2(480, 22), Color(0.92, 0.9, 0.85), 15)
			var caught: bool = got.size() > 2 and got[2] > 0.0
			line.text = "%s  +%d XP%s%s" % [Data.WARRIORS[kind]["name"], roundi(got[0]), " (x2 catch-up)" if caught else "",
					"  ·  +%d training point%s!" % [got[1], "" if got[1] == 1 else "s"] if got[1] > 0 else ""]
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if got[1] > 0:
				_font_color(line, "font_color", Color(1, 0.85, 0.3))
		if earned.size() > 8:
			var more := _label(dim, Vector2(WIDTH / 2.0 - 240, 602 + 8 * 24), Vector2(480, 22), Color(0.75, 0.72, 0.68), 14)
			var pts := 0
			for kind in earned.slice(8):
				pts += int(Campaign.last_battle[kind][1])
			more.text = "...and %d more%s (the Ledger has them all)" % [earned.size() - 8, ", +%d training point%s" % [pts, "" if pts == 1 else "s"] if pts > 0 else ""]
			more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# A long summary (an operation's) takes more lines: everything under it moves down to
	# make room, so the buttons never sit on the text.
	var font: Font = sub.get_theme_font("font")
	var need: float = font.get_multiline_string_size(sub.text, HORIZONTAL_ALIGNMENT_CENTER, sub.size.x, sub.get_theme_font_size("font_size"), -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y + 6.0
	var extra := maxf(0.0, need - sub.size.y)
	if extra > 0.0:
		sub.size.y = need
		for c in dim.get_children():
			if c is Control and c != sub and c != title and c.position.y > sub.position.y:
				c.position.y += extra
	_board_behind(dim)


## A figure in the top bar: its value label, with a caption label over it (its meta "cap").
func _stat_label(pos: Vector2, w: float, color: Color) -> Label:
	var cap := _label(panel, pos, Vector2(w, 12), Color(Forge.INK_DIM), 9)
	cap.add_theme_font_override("font", Forge.font_label)
	var v := _label(panel, pos + Vector2(0, 8), Vector2(w, 30), color, 28)
	v.add_theme_font_override("font", Forge.font_num)
	v.set_meta("cap", cap)
	return v


## Fills a top-bar figure from text like "Gold 540": the first word becomes the caption,
## the rest the figure (one word on its own is all figure). The whole text is kept as
## its meta "full" (stat_text).
func _set_stat(l: Label, text: String) -> void:
	if l.get_meta("full", "") == text:
		return
	l.set_meta("full", text)
	var cap: Label = l.get_meta("cap")
	var cut := text.find(" ")
	cap.text = text.substr(0, cut).trim_suffix(":").to_upper() if cut > 0 else ""
	l.text = text.substr(cut + 1) if cut > 0 else text
	# A long figure (a battle's own count, "Towers 3/3") shrinks to fit.
	var size := 28
	while size > 16 and Forge.font_num.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > l.size.x:
		size -= 2
	_font_size(l, "font_size", size)


## A top-bar figure's whole text ("Gold 540", "Wave 0/8").
func stat_text(l: Label) -> String:
	return l.get_meta("full", l.text)


func _label(parent: Node, pos: Vector2, size: Vector2, color: Color, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	_font_color(l, "font_color", color)
	_font_size(l, "font_size", font_size)
	parent.add_child(l)
	return l


func _button(parent: Node, pos: Vector2, size: Vector2, text: String) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = size
	b.text = text
	b.focus_mode = Control.FOCUS_NONE  # keep Space/number keys for the game
	parent.add_child(b)
	return b


# --- Orders: the selected unit's (or group's) target priority, commitment, movement
# zone, danger reactions and answering calls for help ----------------------------------

var flawless_note := []       # [what to say, flawless] for the campaign's end screen (main._finish)
var orders_box: Panel = null
var orders_for = null          # the first of the units the box was built for (for a group, any one of them)
var orders_units := []         # the units the box gives orders to (one, or the group)
var orders_main = null
var orders_ui := {}            # the box's controls, by name
var orders_page := 0           # 0: the everyday orders; 1: More (stance, self-preservation, focus, protect, flank)
var orders_syncing := false    # set while the box is brought in step with its units (its controls' own signals are ignored then)


## A unit's orders in a few words, for the panel's button.
func _orders_short(w) -> String:
	var mode: String = {"hold": "Hold", "guard": "Guard", "free": "Free"}[w.move_mode] if not w.is_emplacement() and not w.wall_guard else "Fixed"
	if not w.uses_targeting() and not w.is_mobile_healer():
		return mode
	return "%s · %s" % [Warrior.PRIORITY_NAMES[w.priority], mode]


## A unit's orders spelled out (the info line under its stats).
func orders_summary(w) -> String:
	var parts := []
	if w.uses_targeting():
		parts.append(Warrior.PRIORITY_NAMES[w.priority] + " target")
		parts.append(Warrior.COMMIT_NAMES[w.commit])
	if not w.is_emplacement() and not w.wall_guard:
		var mode: String = Warrior.MOVE_NAMES[w.move_mode]
		if w.move_mode == "guard":
			var r: Rect2 = w.zone_rect()
			var preset: String = w.main.orders.area_preset_of(r)
			mode += " (%s)" % (w.main.AREA_PRESET_NAMES[preset] if preset != "" else "%s × %s" % [Data.ft(r.size.x), Data.ft(r.size.y)])
		parts.append(mode)
		parts.append(Warrior.DANGER_NAMES[w.danger_mode] + (", calls for help" if w.call_help else ""))
		if not w.is_mobile_healer() and w.answer != "ignore":
			parts.append("answers calls " + Warrior.ANSWER_NAMES[w.answer].to_lower())
	return "  ·  ".join(parts)


## What a unit's orders mean, in a sentence or three.
func orders_meaning(w) -> String:
	var out := ""
	if w.is_mobile_healer():
		match w.care():
			"heal":
				out += "Heals whoever's hurt worst first (villagers too), then revives the downed. "
			"stay":
				var who: String = (w.wards[0].label.to_lower() if w.wards.size() == 1 else "group of %d" % w.wards.size()) if not w.wards.is_empty() else "troop"
				out += "Stays with the %s and looks after them first; anyone else only if it can reach them from there. " % who
			"danger":
				out += "Goes to allies in danger first, wherever they are; then revives the downed and heals the hurt. "
			_:
				out += "Revives the downed first (they're on a clock), then heals whoever's hurt worst. "
	if w.uses_targeting():
		var pick: String = {"closest": "the nearest enemy", "first": "the enemy closest to the castle",
				"strongest": "the toughest kind of enemy", "weakest": "the weakest kind of enemy",
				"objective": "the enemy nearest to getting at what you're protecting",
				"side": "the enemy nearest to getting at what you're protecting, while it goes to take the side objectives"}[w.priority]
		out += "Picks %s, " % pick
		out += ("and sticks with it until it falls or gets away. " if w.commit == "focused" else "and switches whenever a better one comes along. ")
	if w.is_emplacement() or w.wall_guard:
		out += "Never moves: fights what comes in range."
	else:
		match w.move_mode:
			"hold":
				out += "Stands at its post and fights only what it can reach from there."
			"guard":
				out += "Fights anywhere in its area (outlined on the field), then comes back to its post."
			_:
				out += "Chases enemies anywhere on the field."
		if w.uses_targeting() and w.move_mode != "hold":
			out += " Strikes anything it passes on the way."
		out += " When badly hurt it %s." % ("falls back to a Healer, its post or the castle (still shooting or healing on the way, if it can)" if w.danger_mode == "fall_back" else "fights on")
		if not w.is_mobile_healer() and w.answer != "ignore":
			out += " Goes to others' calls for help."
	return out


## Whether `w` has orders to give: a targeting unit, or one that moves (a Healer).
func _takes_orders(w) -> bool:
	return w != null and is_instance_valid(w) and w.kind != "barricade" and (w.uses_targeting() or (not w.is_emplacement() and not w.wall_guard))


## The units the panel is for now: the selected one, or the group's that take orders.
func _orders_targets(main) -> Array:
	if main.selected != null:
		return [main.selected] if _takes_orders(main.selected) else []
	return main.group.filter(_takes_orders)


func toggle_orders(main) -> void:
	if orders_box != null:
		_close_orders()
	else:
		var units := _orders_targets(main)
		if not units.is_empty():
			_open_orders(main, units)


func _close_orders() -> void:
	if orders_box != null:
		orders_box.queue_free()
	orders_box = null
	orders_for = null
	orders_units = []
	orders_ui = {}


## The orders window's layout: it takes the place of the upgrade cards in the bottom
## panel (under its top bar), in compact rows, a close button at the top right.
var ORDERS_TOP := 46.0      # below the panel's gold / wave / buttons bar
var ORDER_ROW := 26.0         # one row of buttons (24 high, 2 apart; 40 on a phone)
const ORDER_X0 := 104.0       # where the buttons start, right of the row's label
const ORDER_RIGHT := 44.0     # room kept clear on the right for the close button


## A row of toggle buttons: `keys` labelled by `names`, giving order `field`.
func _order_row(box: Panel, y: float, label: String, field: String, keys: Array, names: Dictionary, tips: Dictionary, x0 := ORDER_X0, width := -1.0) -> void:
	if label != "":
		var lab := _label(box, Vector2(10, y + (10 if compact else 2)), Vector2(ORDER_X0 - 12.0, 20), Color(0.85, 0.82, 0.76), 12)
		lab.text = _keys(label)
	var span := (box.size.x - x0 - ORDER_RIGHT) if width < 0.0 else width
	var bw := span / keys.size() - 4.0
	var btns := {}
	for i in keys.size():
		var key = keys[i]
		var b := _button(box, Vector2(x0 + i * (bw + 4.0), y), Vector2(bw, ORDER_ROW - 2.0), names[key])
		b.toggle_mode = true
		_font_size(b, "font_size", (13 if bw < 70.0 else 14) if compact else (11 if bw < 70.0 else 12))
		_fit_button(b, 9, bw)
		b.tooltip_text = tips.get(key, "")
		b.pressed.connect(func(): _order_from_box(field, key))
		btns[key] = b
	orders_ui[field] = btns


func _open_orders(main, units: Array) -> void:
	_close_orders()
	orders_main = main
	orders_units = units.duplicate()
	orders_for = units[0]
	var fighters := units.filter(func(w): return w.uses_targeting())
	var healers := units.filter(func(w): return w.is_mobile_healer())
	var movers := units.filter(func(w): return not w.is_emplacement() and not w.wall_guard)
	# In the bottom panel, over the upgrade cards (and a group's make-up): the field stays clear.
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", Forge.box("bar"))
	box.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing under it can be clicked while it's open
	box.position = Vector2(0, ORDERS_TOP)
	box.size = Vector2(ui_w, _panel_h() - ORDERS_TOP)
	ORDER_ROW = 42.0 if compact else 26.0   # (finger-sized rows on a phone)
	panel.add_child(box)
	orders_box = box
	var close := _button(box, Vector2(box.size.x - 40, 4), Vector2(34, 34), "X") if compact else _button(box, Vector2(box.size.x - 36, 4), Vector2(28, 24), "X")
	close.tooltip_text = "Close the orders, back to the upgrades [O]"
	close.pressed.connect(_close_orders)
	var more := _button(box, Vector2(box.size.x - 40, 40), Vector2(34, 34), "..." if orders_page == 0 else "<") if compact else _button(box, Vector2(box.size.x - 36, 30), Vector2(28, 22), "..." if orders_page == 0 else "<")
	more.tooltip_text = "More orders: reserve, disengage, fall back, self-preservation, focus fire, protect, flank" if orders_page == 0 else "Back to the everyday orders"
	more.pressed.connect(func():
		orders_page = 1 - orders_page
		_open_orders(main, orders_units.filter(func(w): return is_instance_valid(w))))
	orders_ui["more"] = more
	var who := _label(box, Vector2(box.size.x - 40, 56 if not compact else 76), Vector2(36, 40), Color(1, 0.85, 0.3), 11)
	who.text = str(units.size()) if units.size() > 1 else ""
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.tooltip_text = "%d troops get these orders" % units.size()
	var tips := {"focused": "Sticks to the enemy it picked until it falls, gets out of reach or leaves this unit's area (recommended)",
			"reactive": "Looks again a few times a second and switches to whichever enemy is now the best pick",
			"hold": "Stays at its post and fights only what it can reach from there (it doesn't leave it for others' calls for help)",
			"guard": "Fights anywhere in its area: pick one below, or draw your own on the field",
			"free": "Chases enemies anywhere on the field",
			"closest": "The enemy nearest this unit", "first": "The enemy closest to the castle",
			"strongest": "The toughest kind of enemy", "weakest": "The weakest kind of enemy",
			"objective": "The enemy nearest to getting at what you're protecting (then the nearest)",
			"side": "Goes to take this field's side objectives (archer towers, prison pens, the winch house, supplies); an Archer, Mage or Frost Witch also mans a tower once it's taken. With none left, it guards the ram. Fights like Objective",
			"revive": "Revives the downed first (they're on a clock), then heals the hurt",
			"heal": "Heals the hurt first (villagers too), then revives the downed",
			"stay": "Stays with a troop or a group and looks after them first: pick this, then click the troop (or right-click a troop with the Healer selected)",
			"danger": "Goes to allies in danger (badly hurt and under attack, or calling for help) first, wherever they are",
			"fight": "Badly hurt and under attack, it keeps fighting",
			"fall_back": "Badly hurt and under attack, it breaks off and falls back to a Healer or Medic Bay (else its post or the castle) until it's patched up or out of the fight",
			"ignore": "Doesn't answer calls for help",
			"after": "Answers a call for help once its own enemy's dealt with: leaves its area and its target priority to go, then comes back",
			"now": "Answers a call for help at once, dropping its enemy: leaves its area and its target priority to go, then comes back",
			"front": "The front half of the field", "left": "The left side, and a little of the middle", "center": "The middle, overlapping both flanks a little",
			"right": "The right side, and a little of the middle", "back": "The back half of the field, in front of the castle",
			"draw": "Drag out an area of your own on the field, any size [D]"}
	var y := 4.0
	tips.merge({"intercept": "Whatever's about to get past its post first (the deepest of them), then what's after an objective",
			"fallen": "Whatever's standing over a downed ally first, while a Healer gets to them"})
	if orders_page == 1:
		_open_more_orders(main, box, units, y)
		return
	if not fighters.is_empty():
		_order_row(box, y, "Target [T]", "priority", Warrior.priorities_for(main), Warrior.PRIORITY_NAMES, tips)
		y += ORDER_ROW
	if not healers.is_empty():
		_order_row(box, y, "Focus [T]" if fighters.is_empty() else "Healers", "care", Warrior.HEAL_PRIORITIES, Warrior.PRIORITY_NAMES, tips)
		y += ORDER_ROW
	if not movers.is_empty():
		_order_row(box, y, "Position [M]", "move_mode", Warrior.MOVE_MODES, {"hold": "Hold", "guard": "Guard area", "free": "Free"}, tips)
		y += ORDER_ROW
		if movers.any(func(w): return w.move_mode == "guard"):
			var keys: Array = main.orders.AREA_PRESETS.keys() + ["draw"]
			var names: Dictionary = {"front": "Front", "left": "Left", "center": "Centre", "right": "Right", "back": "Back", "draw": "Draw…"}
			_order_row(box, y, "Area [D]", "area", keys, names, tips)
			y += ORDER_ROW
		_order_row(box, y, "When hurt", "danger_mode", Warrior.DANGER_MODES, Warrior.DANGER_NAMES, tips)
		y += ORDER_ROW
	# Something on the field to follow (a wagon, villagers): a row to follow it, or not.
	var to_follow: Array = main.rules.followable() if not movers.is_empty() else []
	if not to_follow.is_empty():
		var fl := _label(box, Vector2(10, y + 2), Vector2(ORDER_X0 - 12.0, 20), Color(0.85, 0.82, 0.76), 12)
		fl.text = _keys("Follow [J]")
		var opts: Array = [null] + to_follow.slice(0, 2)
		var bw := (box.size.x - ORDER_X0 - ORDER_RIGHT) / opts.size() - 4.0
		var fbtns := []
		for i in opts.size():
			var o = opts[i]
			var b := _button(box, Vector2(ORDER_X0 + i * (bw + 4.0), y), Vector2(bw, ORDER_ROW - 2.0), "Its post" if o == null else o.label)
			b.toggle_mode = true
			_font_size(b, "font_size", 12)
			b.tooltip_text = "Keeps to the post you gave it" if o == null else "Its post moves with the %s, and it keeps its place around it" % o.label.to_lower()
			b.pressed.connect(func():
				main.formation_ctl.set_follow(o, orders_units.filter(func(w): return is_instance_valid(w) and not w.is_emplacement() and not w.wall_guard))
				_refresh_orders(main, null))
			b.set_meta("follow", o)
			fbtns.append(b)
		orders_ui["follow"] = fbtns
		y += ORDER_ROW
	# A group: lay it out in a formation, turn it, save it, put a saved one back on.
	var formers := movers.filter(func(w): return not w.summoned and w.clone_of == null)
	if formers.size() >= 2:
		var layouts: Array = main.Formation.LAYOUTS.duplicate()
		if not main.rules.followable().any(func(o): return o.is_mover()):
			layouts.erase("escort")
		var fnames := {}
		var ftips := {}
		for k in layouts:
			fnames[k] = main.Formation.SHORT[k]
			ftips[k] = main.Formation.TIPS[k] + _bonus_tip(main, k)
		_order_row(box, y, "Formation", "formation", layouts.slice(0, 4), fnames, ftips)
		y += ORDER_ROW
		_order_row(box, y, "", "formation2", layouts.slice(4), fnames, ftips)
		y += ORDER_ROW
		var shape := ["left", "right", "save", "load", "none"]
		var snames := {"left": "Turn left", "right": "Turn right", "save": "Save", "load": "Saved", "none": "Break up"}
		var stips := {"left": "Turn the formation 45° to the left (its slots go round with it)", "right": "Turn the formation 45° to the right",
				"save": "Remember this formation's shape (drag single troops to make it your own first)", "load": "Put your saved formation on these troops",
				"none": "No formation: each keeps the post it has"}
		_order_row(box, y, "Shape", "shape", shape, snames, stips)
		for k in orders_ui["shape"]:
			orders_ui["shape"][k].toggle_mode = false
		y += ORDER_ROW
	# What the orders mean, in whatever room is left under the rows (all of it in a tooltip).
	var meaning := _label(box, Vector2(10, y + 2), Vector2(box.size.x - 20, maxf(box.size.y - y - 4.0, 0.0)), Color(0.9, 0.9, 0.85), 11)
	meaning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meaning.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	meaning.mouse_filter = Control.MOUSE_FILTER_PASS
	orders_ui["meaning"] = meaning
	_refresh_orders(main, null)


func _order_from_box(field: String, value) -> void:
	if orders_syncing or orders_main == null:
		return
	var units := orders_units.filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())
	if units.is_empty():
		return
	match field:
		"care":
			orders_main.orders.give_order("priority", value, units.filter(func(w): return w.is_mobile_healer()))
		"priority":
			orders_main.orders.give_order("priority", value, units.filter(func(w): return not w.is_mobile_healer()))
		"area":
			if value == "draw":
				orders_main.orders.start_area_pick(units)
			else:
				orders_main.orders.give_order("area", orders_main.orders.area_preset(value), units)
		"formation", "formation2":
			orders_main.formation_ctl.make_formation(units, value)
		"stance":
			match value:
				"normal":
					orders_main.orders.release(units)
				"reserve":
					orders_main.orders.give_order("reserve", true, units)
				"disengage":
					orders_main.orders.disengage(units)
				"fall_back":
					orders_main.orders.fall_back(units)
				"gateway":
					orders_main.gateways.send(units)
		"gate":
			orders_main.orders.start_pick("link", units)
		"cmd":
			if value == "flank":
				var on: bool = not units.filter(func(w): return w.is_melee()).all(func(w): return w.flank)
				orders_main.orders.give_order("flank", on, units)
			else:
				orders_main.orders.start_pick(value, units)
		"retreat_at", "return_post":
			orders_main.orders.give_order(field, value, units)
		"preset":
			var bits: PackedStringArray = str(value).split(":")
			if bits[0] == "save":
				orders_main.presets.save(units[0], bits[1])
			else:
				orders_main.presets.apply(units, bits[1])
		"shape":
			match value:
				"left":
					orders_main.formation_ctl.turn_formation(units, -PI / 4.0)
				"right":
					orders_main.formation_ctl.turn_formation(units, PI / 4.0)
				"save":
					if not orders_main.formation_ctl.save_formation(units, orders_main.formation_ctl.slot_for(units)):
						show_message("Lay them out in a formation first")
				"load":
					if orders_main.formation_ctl.load_formation(units, orders_main.formation_ctl.slot_for(units)) == null:
						show_message("No saved formation yet")
				"none":
					orders_main.formation_ctl.leave_formation(units)
		_:
			orders_main.orders.give_order(field, value, units)
	_refresh_orders(orders_main, null)


## The More orders page: stance (reserve, disengage, fall back), self-preservation, what to
## do after a kill, and the orders that wait for a click (focus fire, protect, a fall-back
## point) or switch (flank).
func _open_more_orders(main, box: Panel, units: Array, y: float) -> void:
	var movers := units.filter(func(w): return not w.is_emplacement() and not w.wall_guard)
	var tips := {"normal": "Fights as its orders say (sends a reserve into battle)",
		"reserve": "Hold in Reserve: stays at its post and starts no fight until sent in (it still strikes what comes right up to it)",
		"disengage": "Breaks off now and goes back to its post, stopping for no one (it strikes only what it passes)",
		"fall_back": "Falls back to its fall-back point (set one below; else a little behind its post). Its post moves there",
		0.0: "Fights on, however hurt", 0.25: "Falls back to be mended below a quarter of its health (when it's under attack)",
		0.4: "Falls back below 40% health", 0.6: "Falls back below 60% health: the most careful",
		false: "Its foe down, it looks for the next from where it is", true: "Return to Post: its foe down, it walks back to its post before picking another",
		"focus": "Focus Fire: click an enemy; these go for it first while it's within their orders' reach",
		"protect": "Protect: click a troop; these keep by it and go for whatever comes at it first",
		"fallback": "Click the spot these fall back to when told to (Fall back above)",
		"flank": "Flank: blades go round to their foe's side or back before closing in (not Pikemen: they hold their front)",
		"gateway": "Through Gateway: walks to the nearest linked Runic Gateway and crosses to the other (its post moves there)",
		"link": "Link: click another Runic Gateway to link this one to it instead"}
	var gates := units.filter(func(w): return w.kind == "gateway")
	if not gates.is_empty() and gates.size() == units.size():
		_order_row(box, y, "Gateway", "gate", ["link"], {"link": "Link to…"}, tips)
		orders_ui["gate"]["link"].toggle_mode = false
		y += ORDER_ROW
	if not movers.is_empty():
		var stances := ["normal", "reserve", "disengage", "fall_back"]
		if main.gateways.all().any(func(g): return main.gateways.linked(g) != null):
			stances.append("gateway")
		_order_row(box, y, "Stance", "stance", stances,
				{"normal": "Normal", "reserve": "Reserve", "disengage": "Disengage", "fall_back": "Fall back", "gateway": "Gateway"}, tips)
		y += ORDER_ROW
		for k in orders_ui["stance"]:
			if k != "normal" and k != "reserve":
				orders_ui["stance"][k].toggle_mode = false
		_order_row(box, y, "Retreat at", "retreat_at", main.orders.RETREAT_LEVELS,
				{0.0: "Never", 0.25: "25%", 0.4: "40%", 0.6: "60%"}, tips)
		y += ORDER_ROW
		_order_row(box, y, "After a kill", "return_post", [false, true], {false: "Next foe", true: "Back to post"}, tips)
		y += ORDER_ROW
	var builders := units.filter(func(w): return not w.summoned and w.clone_of == null)
	if not builders.is_empty():
		_order_row(box, y, "Build", "preset", ["save:A", "apply:A", "save:B", "apply:B"],
				{"save:A": "Save A", "apply:A": "Apply A", "save:B": "Save B", "apply:B": "Apply B"},
				{"save:A": "Save this troop's upgrades (in the order bought) as its kind's build A", "apply:A": "Buy the next steps of build A for these, as far as the gold goes",
				"save:B": "Save as build B", "apply:B": "Buy the next steps of build B"})
		for k in orders_ui["preset"]:
			orders_ui["preset"][k].toggle_mode = false
		y += ORDER_ROW
	_order_row(box, y, "Orders", "cmd", ["focus", "protect", "fallback", "flank"],
			{"focus": "Focus fire…", "protect": "Protect…", "fallback": "Fall-back pt…", "flank": "Flank"}, tips)
	for k in ["focus", "protect", "fallback"]:
		orders_ui["cmd"][k].toggle_mode = false
	y += ORDER_ROW
	var meaning := _label(box, Vector2(10, y + 2), Vector2(box.size.x - 20, maxf(box.size.y - y - 4.0, 0.0)), Color(0.9, 0.9, 0.85), 11)
	meaning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meaning.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	meaning.mouse_filter = Control.MOUSE_FILTER_PASS
	orders_ui["meaning"] = meaning
	_refresh_orders(main, null)


func _retreat_level(v: float) -> float:
	var best := 0.25
	for l in [0.25, 0.4, 0.6]:
		if absf(v - l) < absf(v - best):
			best = l
	return best


func _more_meaning(units: Array) -> String:
	var bits := []
	var res := units.filter(func(w): return w.reserve).size()
	if res > 0:
		bits.append("%d held in reserve" % res)
	var foc := units.filter(func(w): return w.focus != null and is_instance_valid(w.focus) and not w.focus.dead)
	if not foc.is_empty():
		bits.append("focusing fire")
	var prot := units.filter(func(w): return w.protect != null and is_instance_valid(w.protect) and w.priority == "protect")
	if not prot.is_empty():
		bits.append("protecting the %s" % prot[0].protect.label.to_lower())
	var fl := units.filter(func(w): return w.flank)
	if not fl.is_empty():
		bits.append("flanking")
	var head := "Orders here go to all %d. " % units.size() if units.size() > 1 else ""
	return head + ("Now: " + ", ".join(bits) + "." if not bits.is_empty() else "Explicit orders come first, then falling back when hurt, reserve, protect, formation, focus, then target priority.")


## A formation's bonus, as a tooltip line (formation.gd bonus_text).
func _bonus_tip(main, k: String) -> String:
	return main.Formation.bonus_text(k)


func _layout_of(main, w) -> String:
	var f = main.formation_ctl.formation_of(w)
	return f.layout if f != null else ""


## The one value `field` has across `units`, or null if they differ (no button lit then).
func _common(units: Array, getter: Callable):
	var vals := []
	for w in units:
		var v = getter.call(w)
		if not vals.has(v):
			vals.append(v)
	return vals[0] if vals.size() == 1 else null


## Keeps the box in step with its units (and with orders given by hotkey); follows the
## selection to another unit or group, and closes when nothing that takes orders is selected.
func _refresh_orders(main, _w) -> void:
	if orders_box == null:
		return
	var now := _orders_targets(main)
	if now.is_empty():
		_close_orders()
		return
	if now != orders_units:
		_open_orders(main, now)
		return
	var fighters := now.filter(func(w): return w.uses_targeting())
	var healers := now.filter(func(w): return w.is_mobile_healer())
	var movers := now.filter(func(w): return not w.is_emplacement() and not w.wall_guard)
	if orders_page == 0 and orders_ui.has("area") != movers.any(func(w): return w.move_mode == "guard"):
		_open_orders(main, now)   # (the Area row comes and goes with Guard area)
		return
	var answering := fighters.filter(func(w): return not w.is_emplacement() and not w.wall_guard)
	var current := {
		"formation": _common(movers, func(w): return _layout_of(main, w)),
		"formation2": _common(movers, func(w): return _layout_of(main, w)),
		"stance": _common(movers, func(w): return "reserve" if w.reserve else "normal"),
		"retreat_at": _common(movers, func(w): return 0.0 if w.danger_mode == "fight" else _retreat_level(w.retreat_at)),
		"return_post": _common(movers, func(w): return w.return_post),
		"priority": _common(fighters.filter(func(w): return not w.is_mobile_healer()), func(w): return w.priority),
		"care": _common(healers, func(w): return w.care()),
		"commit": _common(fighters, func(w): return w.commit),
		"move_mode": _common(movers, func(w): return w.move_mode),
		"area": _common(movers, func(w): return main.orders.area_preset_of(w.zone_rect()) if w.move_mode == "guard" else ""),
		"danger_mode": _common(movers, func(w): return w.danger_mode),
		"answer": _common(answering, func(w): return w.answer),
	}
	for field in current:
		if not orders_ui.has(field):
			continue
		for key in orders_ui[field]:
			var b: Button = orders_ui[field][key]
			b.set_pressed_no_signal(current[field] != null and key == current[field])
			if field == "answer":
				b.disabled = answering.is_empty()
	if orders_ui.has("area"):
		var drawing: bool = not main.area_pick.is_empty()
		orders_ui["area"]["draw"].set_pressed_no_signal(drawing or (current["area"] == "" and current["move_mode"] == "guard"))
	if orders_ui.has("call_help"):
		var c = _common(now, func(w): return w.call_help)
		orders_ui["call_help"].set_pressed_no_signal(c == true)
		orders_ui["call_help"].text = "Call for help" + (": on" if c == true else ": off" if c == false else ": mixed")
	for b in orders_ui.get("follow", []):
		var fo = b.get_meta("follow") if b.has_meta("follow") else null
		var a = _common(movers, func(w): return w.anchor)
		b.set_pressed_no_signal(a != null and a == fo or (fo == null and a == null and _common(movers, func(w): return w.anchor == null) == true))
	if orders_ui.has("cmd") and orders_ui["cmd"].has("flank"):
		var melee := now.filter(func(w): return w.is_melee() and not w.data.get("pike", false))
		orders_ui["cmd"]["flank"].disabled = melee.is_empty()
		orders_ui["cmd"]["flank"].set_pressed_no_signal(not melee.is_empty() and melee.all(func(w): return w.flank))
	if orders_page == 1:
		var info: Label = orders_ui["meaning"]
		info.text = _more_meaning(now)
		info.tooltip_text = info.text
		return
	var meaning: Label = orders_ui["meaning"]
	if now.size() == 1:
		meaning.text = orders_meaning(now[0])
		if now[0].anchor != null and now[0].wards.is_empty():
			meaning.text += " Follows the %s." % now[0].anchor.label.to_lower()
	else:
		meaning.text = "Orders here go to all %d. A row with nothing lit: they differ. Their areas are outlined on the field." % now.size()
	meaning.tooltip_text = meaning.text
