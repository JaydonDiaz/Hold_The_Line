extends SceneTree
## The text a phone shows: in a touchscreen's words, and all of it fitting. Run from the
## project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/phone_text_test.gd
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## W  On a touchscreen nothing speaks of the mouse or keys (click, right-click, Shift, Esc,
##    "[S]", "(1-6)"): every troop's and emplacement's card, every ability's, the castle's,
##    a unit's on the field, the panel's help on each tab and while placing or casting, a
##    selected unit's, the castle's, and the buttons (tabs, repairs, abilities, Sell,
##    Orders). In the phone layout and in the desktop one (a phone in a browser whose
##    bars leave it too short for the phone layout).
## F  On phones of every height that get the phone layout (640x1152 to 640x1500), the
##    cards sit above the panel, on the screen, the panel's text is never cut off (a
##    selected unit's, frame after frame, at one size: it flickered), and no
##    button's text runs past its edges or makes it grow over its neighbour (hires,
##    abilities, repairs, tabs).
## S  A phone held upright (1.3 times as tall as wide or more: an iPhone in Safari, its
##    bars showing, an iPhone SE) gets the phone layout, its battle drawn at least 1260
##    tall (the field wider on a short screen); on its side, or a desktop, it doesn't.
##    The fit checks (F) run on those wider, shorter shapes too.
## B  On a touchscreen a selected troop (or group) has a Back button: in a wave a tap on
##    the ground sends the troop there, so there was no way back to the hire tabs. It sits
##    in the bottom row, on the screen, over nothing else (with a Bard's Song and a tower
##    crew's Climb too), and lets the troop go. With a mouse there's none.
## D  With a mouse nothing changes: the keys and clicks are still there.
## G  The fonts are drawn with smoothed edges, no hinting and no ligatures. Unsmoothed, a
##    pixel font draws true only at sizes on its own pixel grid, and a phone scales the game
##    by an odd amount: letters lost or doubled a row ("Closest · Free" read "Glosast ·
##    Fraa", "+30%" "+80%"). (The "fi" ligature drew a capital A.) The digits 0-9 are
##    Silkscreen's: Pixelify's "5" is an "S", and small its "3" an "8" ("25g" read "28g").

var main
var fails := 0
var checks := 0
const MOUSE := ["click", "Click", "Shift", "hover", "Hover", "mouse", "Esc"]
var keys := RegEx.create_from_string("\\[[A-Z0-9][^\\]\\n]{0,3}\\]|\\([0-9]-[0-9]\\)|Q/W/E/R")


func check(ok: bool, what: String) -> void:
	checks += 1
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	root.get_node("Campaign").save_path = "user://phone_text_test.cfg"
	_run.call_deferred()


func _run() -> void:
	await _words(true)
	await _words(false)
	_shapes()
	_glyphs()
	# Tall phones (640 wide), and short ones held upright, drawn PHONE_H tall with the field
	# wider: an iPhone in Safari (393x659: 752 wide), an iPhone SE in Safari (375x548: 864),
	# the shortest that counts as upright (1.3: 969).
	for size in [[640, 1152], [640, 1200], [640, 1260], [640, 1385], [640, 1500], [752, 1260], [864, 1260], [969, 1260]]:
		await _fit(size[0], size[1])
	for size in [[640, 1385], [640, 1152], [969, 1260]]:
		await _back(size[0], size[1])
	await _back_desktop_touch()
	await _desktop()
	if main != null:
		main.free()
	if FileAccess.file_exists("user://phone_text_test.cfg"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://phone_text_test.cfg"))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## What on a text speaks of the mouse or keys.
func _mouse(t: String) -> Array:
	var found := []
	for w in MOUSE:
		if t.contains(w):
			found.append(w)
	for m in keys.search_all(t):
		found.append(m.get_string())
	return found


func _fresh(phone: bool, h := 1385, w := 640) -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	main.missions.pretend_phone = phone
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode("normal")
	main.gold = 99999
	await _frames(2)
	if phone:
		main.hud.layout(w, h, h > 1040)
	await _frames(3)


func _card_text() -> String:
	var hud = main.hud
	return "%s\n%s\n%s" % [hud.hover_title.text, hud.hover_sub.text, hud.hover_body.text]


## Every card, the panel's help and the buttons, gathered as [where, text].
func _texts() -> Array:
	var hud = main.hud
	var out := []
	for kind in hud.hire_buttons:
		hud.show_tab(hud.tab_of(kind))
		await _frames(1)
		hud._show_hire_card(kind, hud.hire_buttons[kind])
		out.append(["%s's card" % kind, _card_text()])
		out.append(["%s's button" % kind, hud.hire_buttons[kind].text])
		hud.hide_hover()
	hud.show_tab("abilities")
	await _frames(2)
	for key in hud.ability_buttons:
		hud._show_ability_card(key, hud.ability_buttons[key])
		out.append(["%s's card" % key, _card_text()])
		out.append(["%s's button" % key, hud.ability_buttons[key].text])
		hud.hide_hover()
	hud.show_castle_card(main, Vector2(320, 700))
	out.append(["the castle's card", _card_text()])
	hud.hide_hover()
	for tab in ["troops", "emplacements", "abilities", "repair"]:
		hud.show_tab(tab)
		await _frames(3)
		out.append(["the help on " + tab, hud.info_label.text])
	for b in hud.repair_buttons:
		out.append(["a repair button", b.text])
	for b in hud.tab_buttons.values() + [hud.count_btn]:
		out.append(["a tab", b.text])
	hud.show_tab("troops")
	for kind in ["swordsman", "barricade"]:
		main.placing_type = kind
		await _frames(3)
		out.append(["the help placing " + kind, hud.info_label.text])
	main.placing_type = ""
	main.powers.owned["lightning"] = true
	main.powers.aiming = "lightning"
	await _frames(3)
	out.append(["the help casting", hud.info_label.text])
	main.powers.aiming = ""
	main.placing_type = "assassin"
	main.hiring.hire_at(Vector2(320, 400))
	main.placing_type = ""
	var ws: Array = main.battlefield.get_warriors()
	if not ws.is_empty():
		main.selected = ws[0]
		await _frames(3)
		out.append(["a selected Assassin", hud.info_label.text])
		out.append(["Sell", hud.sell_btn.text])
		out.append(["Orders", hud.target_btn.text])
		hud.show_unit_card(ws[0], Vector2(320, 400))
		out.append(["an Assassin's card on the field", _card_text()])
		main.selected = null
	main.castle_selected = true
	await _frames(3)
	out.append(["the castle selected", hud.info_label.text])
	main.castle_selected = false
	await _frames(2)
	return out


func _words(phone_layout: bool) -> void:
	await _fresh(true, 1385 if phone_layout else 1040)
	var where := "phone layout" if phone_layout else "desktop layout, on a phone"
	check(main.hud.touch, "W  (%s) the HUD knows it's a touchscreen" % where)
	var texts: Array = await _texts()
	var bad := []
	for t in texts:
		var found := _mouse(t[1])
		if not found.is_empty():
			bad.append("%s: %s" % [t[0], found])
	check(texts.size() > 40, "W  (%s) %d texts looked at" % [where, texts.size()])
	check(bad.is_empty(), "W  (%s) none speaks of the mouse or keys %s" % [where, bad])
	main.placing_type = "swordsman"
	await _frames(3)
	check(main.hud.info_label.text.begins_with("Tap the field"), "W  (%s) placing a hire: \"%s\"" % [where, main.hud.info_label.text])
	main.placing_type = ""
	main.hud.show_tab("abilities")
	main.hud._show_ability_card("lightning", main.hud.ability_buttons["lightning"])
	check(main.hud.hover_body.text.contains("where you tap"), "W  (%s) Thunderstrike strikes where you tap" % where)
	main.hud.hide_hover()


## The lines of a button's text that run past its edges (beside its icon, if any).
func _spills(b: Button) -> Array:
	var font: Font = b.get_theme_font("font")
	var fs: int = b.get_theme_font_size("font_size")
	var style: StyleBox = b.get_theme_stylebox("normal")
	var room := b.size.x - style.get_margin(SIDE_LEFT) - style.get_margin(SIDE_RIGHT)
	if b.icon != null and b.icon_alignment != HORIZONTAL_ALIGNMENT_CENTER:
		var iw := float(b.icon.get_width())
		var most: int = b.get_theme_constant("icon_max_width")
		if most > 0:
			iw = minf(iw, most)
		room -= iw + b.get_theme_constant("h_separation")
	var out := []
	for line in b.text.split("\n"):
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room + 0.5:
			out.append(line)
	return out


func _fit(w: int, h: int) -> void:
	await _fresh(true, h, w)
	var hud = main.hud
	var off := []
	for kind in hud.hire_buttons:
		hud.show_tab(hud.tab_of(kind))
		await _frames(1)
		hud._show_hire_card(kind, hud.hire_buttons[kind])
		await _frames(1)
		var r := Rect2(hud.hover_card.position, hud.hover_card.size)
		if r.position.x < 0.0 or r.position.y < 0.0 or r.end.x > hud.ui_w + 0.5 or r.end.y > hud.panel_top + 0.5:
			off.append(kind)
		hud.hide_hover()
	hud.show_tab("abilities")
	await _frames(2)
	for key in hud.ability_buttons:
		hud._show_ability_card(key, hud.ability_buttons[key])
		await _frames(1)
		var r := Rect2(hud.hover_card.position, hud.hover_card.size)
		if r.position.y < 0.0 or r.end.x > hud.ui_w + 0.5 or r.end.y > hud.panel_top + 0.5:
			off.append(key)
		hud.hide_hover()
	check(off.is_empty(), "F  %dx%d: every card above the panel, on the screen %s" % [w, h, off])
	var cut := []
	var il: Label = hud.info_label
	for tab in ["troops", "emplacements", "abilities", "repair"]:
		hud.show_tab(tab)
		await _frames(3)
		if il.get_visible_line_count() < il.get_line_count():
			cut.append(tab)
	hud.show_tab("troops")
	main.placing_type = "barricade"
	await _frames(3)
	if il.get_visible_line_count() < il.get_line_count():
		cut.append("placing a wall")
	main.placing_type = "assassin"
	main.hiring.hire_at(Vector2(320, 400))
	main.placing_type = ""
	main.selected = main.battlefield.get_warriors()[0]
	main.mouse_stand_in = main.selected.position   # (a finger on it: its card up too)
	await _frames(3)
	# Frame after frame, not just once: it flickered every other frame between two sizes,
	# its last line there and gone.
	var sizes := {}
	for i in 8:
		if il.get_visible_line_count() < il.get_line_count():
			cut.append("a unit selected (frame %d)" % i)
		sizes[il.get_theme_font_size("font_size")] = true
		await _frames(1)
	var small: int = il.get_theme_font_size("font_size")
	main.mouse_stand_in = Vector2.INF
	main.selected = null
	check(cut.is_empty(), "F  %dx%d: the panel's text is never cut off %s" % [w, h, cut])
	check(sizes.size() == 1, "F  %dx%d: a selected unit's text holds one size frame to frame %s" % [w, h, sizes.keys()])
	var spill := []
	for tab in ["troops", "emplacements", "abilities", "repair"]:
		hud.show_tab(tab)
		await _frames(3)
		var shown: Array = (hud.hire_buttons.values() + hud.ability_buttons.values() + hud.repair_buttons + hud.tab_buttons.values()).filter(func(b): return b.is_visible_in_tree())
		for b in shown:
			for line in _spills(b):
				spill.append("%s: %s" % [tab, line])
			# (A button too narrow for its text grows to fit it, over its neighbour.)
			var r: Rect2 = b.get_global_rect().grow(-0.5)
			if r.end.x > hud.ui_w:
				spill.append("%s: %s off the screen" % [tab, b.text.get_slice("\n", 0)])
			for o in shown:
				if o != b and o.get_instance_id() > b.get_instance_id() and r.intersects(o.get_global_rect().grow(-0.5)):
					spill.append("%s: %s over %s" % [tab, b.text.get_slice("\n", 0), o.text.get_slice("\n", 0)])
	check(spill.is_empty(), "F  %dx%d: no button's text runs past its edges %s" % [w, h, spill])
	check(small >= 10, "F  %dx%d: a selected unit's text is at least 10 (%d)" % [w, h, small])


## Which screens count as a phone held upright, and the size the battle is drawn at.
func _shapes() -> void:
	var Setup = load("res://scripts/game/setup.gd")
	var cases := [
		["an iPhone in Safari, bars showing (393x659)", Vector2(393, 659), true, true],
		["an iPhone SE in Safari (375x548)", Vector2(375, 548), true, true],
		["a tall Android in Chrome (412x839)", Vector2(412, 839), true, true],
		["a phone on its side (844x390)", Vector2(844, 390), true, false],
		["a square-ish screen (600x700)", Vector2(600, 700), true, false],
		["a tall desktop window (500x1000)", Vector2(500, 1000), false, false],
	]
	for c in cases:
		check(Setup.upright_phone(c[1], c[2]) == c[3], "S  %s: %s" % [c[0], "held upright" if c[3] else "not a phone held upright"])
	check(Setup.base_size(true) == Vector2i(640, 1260) and Setup.base_size(false) == Vector2i(640, 1040),
			"S  the battle is drawn at least 640x1260 on a phone held upright, 640x1040 elsewhere")


func _glyphs() -> void:
	var F = load("res://scripts/ui/forge.gd")
	F.fonts()
	var ts := TextServerManager.get_primary_interface()
	for pair in [[F.font, "Pixelify Sans (everything)"], [F.font_num, "Jersey 10 (numbers)"], [F.font_label, "Silkscreen (captions)"]]:
		var f: FontFile = pair[0]
		check(f.antialiasing == TextServer.FONT_ANTIALIASING_GRAY and f.hinting == TextServer.HINTING_NONE,
				"G  %s: smoothed edges, no hinting (true letters at a phone's odd scale)" % pair[1])
	var rids: Array = F.font.get_rids()
	check(rids.size() == 2 and not ts.font_has_char(rids[0], 0x35) and ts.font_has_char(rids[0], 0x41) \
			and ts.font_has_char(rids[1], 0x35) and not ts.font_has_char(rids[1], 0x41),
			"G  0-9 drawn from Silkscreen, every letter from Pixelify (its 5 an S, small its 3 an 8)")
	var digits: Font = F.font.fallbacks[0] if F.font.fallbacks.size() > 0 else null
	check(digits != null and digits.get_string_size("120", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x < F.font_label.get_string_size("120", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x,
			"G  the digits set closer than Silkscreen's own (one of its pixels between them, not two)")
	var pixelify: FontFile = load("res://fonts/PixelifySans.ttf")
	var tall := []
	for sz in [9, 10, 11, 12, 14, 16]:
		if F.font.get_height(sz) != pixelify.get_height(sz):
			tall.append("%d: %d not %d" % [sz, F.font.get_height(sz), pixelify.get_height(sz)])
	check(tall.is_empty(), "G  a line with digits in it is as tall as Pixelify's own (Silkscreen's taller line made a phone's info spill) %s" % [tall])
	check(int(F.font.opentype_feature_overrides.get(ts.name_to_tag("liga"), 1)) == 0,
			"G  no ligatures (Pixelify's \"fi\" drew a capital A)")


func _back(w: int, h: int) -> void:
	await _fresh(true, h, w)
	var hud = main.hud
	for kind_at in [["swordsman", Vector2(200, 420)], ["bard", Vector2(320, 420)]]:
		main.placing_type = kind_at[0]
		main.hiring.hire_at(kind_at[1])
	main.placing_type = ""
	main.waves.start_wave()
	await _frames(5)
	var tag := "%dx%d" % [w, h]
	for who in main.battlefield.get_warriors():
		main.selected = who
		await _frames(2)
		var b: Button = hud.back_btn
		check(b.is_visible_in_tree(), "B  %s, in a wave: a selected %s has Back" % [tag, who.kind])
		var r: Rect2 = b.get_global_rect()
		var screen := Rect2(Vector2.ZERO, Vector2(hud.ui_w, hud.ui_h))   # (the HUD's own units: it's drawn ui_scale times larger)
		var over := []
		for o in [hud.target_btn, hud.sell_btn, hud.song_btn, hud.climb_btn]:
			if o.is_visible_in_tree() and r.grow(-0.5).intersects(o.get_global_rect().grow(-0.5)):
				over.append(o.text.get_slice("\n", 0))
		check(screen.encloses(r) and over.is_empty() and _spills(b).is_empty(),
				"B  %s: its Back is on the screen, its word inside it, over nothing %s" % [tag, over])
		b.pressed.emit()
		await _frames(2)
		check(main.selected == null and hud.tab_buttons["troops"].is_visible_in_tree() and not b.is_visible_in_tree(),
				"B  %s: Back lets the %s go, the hire tabs back" % [tag, who.kind])
	main.groups._set_group(main.battlefield.get_warriors())
	await _frames(2)
	check(hud.back_btn.is_visible_in_tree(), "B  %s: a group selected has Back too" % tag)
	hud.back_btn.pressed.emit()
	await _frames(2)
	check(main.group.is_empty() and main.selected == null, "B  %s: Back lets the group go" % tag)


## A touchscreen too short for the phone layout (the desktop one, with taps): Back too.
func _back_desktop_touch() -> void:
	await _fresh(false)
	var hud = main.hud
	hud.touch = true
	main.placing_type = "swordsman"
	main.hiring.hire_at(Vector2(200, 420))
	main.placing_type = ""
	main.selected = main.battlefield.get_warriors()[0]
	await _frames(2)
	var r: Rect2 = hud.back_btn.get_global_rect()
	check(hud.back_btn.is_visible_in_tree() and r.position.x >= 0.0 and not r.grow(-0.5).intersects(hud.target_btn.get_global_rect()) \
			and not r.grow(-0.5).intersects(hud.info_label.get_global_rect().grow(-0.5)),
			"B  a touchscreen in the desktop layout: Back beside Orders, clear of the troop's text")
	hud.touch = false
	main.selected = null


func _desktop() -> void:
	await _fresh(false)
	var hud = main.hud
	check(not hud.touch, "D  with a mouse, not a touchscreen")
	main.placing_type = "swordsman"
	main.hiring.hire_at(Vector2(200, 420))
	main.placing_type = ""
	main.selected = main.battlefield.get_warriors()[0]
	await _frames(2)
	check(not hud.back_btn.visible, "D  with a mouse a selected troop has no Back (Esc, a click away)")
	main.selected = null
	await _frames(2)
	check(hud.tab_buttons["troops"].text.contains("[Z]") or hud.tab_buttons["troops"].text.contains("["), "D  the tabs still show their keys (%s)" % hud.tab_buttons["troops"].text)
	main.placing_type = "swordsman"
	await _frames(3)
	check(hud.info_label.text.begins_with("Click the field") and hud.info_label.text.contains("Right-click cancels"), "D  placing a hire still says click and right-click")
	main.placing_type = ""
	hud.show_tab("repair")
	await _frames(3)
	check(hud.repair_buttons[0].text.contains("[1]"), "D  the repair buttons still show their keys")
	hud.show_tab("abilities")
	hud._show_ability_card("lightning", hud.ability_buttons["lightning"])
	check(hud.hover_body.text.contains("where you click"), "D  Thunderstrike still strikes where you click")
	hud.hide_hover()
