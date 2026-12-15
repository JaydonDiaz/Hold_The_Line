extends SceneTree
## The words for the control scheme in use, and the troop screens on a phone. Run from the
## project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/controls_test.gd
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## W  controls.gd says it right: with a mouse nothing changes; on a touchscreen no step of
##    the Tutorial, story hint, order prompt or field-guide card speaks of clicks, the mouse
##    or keys; on a controller the story says A and B.
## S  The scheme follows what's used: a controller's button, a touch, a key.
## K  The story box and the cutscenes: "Tap to continue" and a Skip button on a phone (it
##    skips), none with a mouse; a controller's A goes on and B skips.
## P  On a phone: a troop's card (a veteran's, a legend's: the longest) stays on the screen
##    wherever the troop stands, even at the right edge; the More orders' buttons keep to
##    their own space (none grows over its neighbour); the scouts' report isn't drawn over
##    the Army list, and a new foe's card comes under the report, not over it.
## F  The game's font draws "fi" as "fi" (its ligature drew a capital A: "Arst").

var main
var fails := 0
var checks := 0
const C = preload("res://scripts/game/controls.gd")
const MOUSE := ["click", "Click", "Shift", "hover", "Hover", "mouse", "Esc", "Space"]
var keys := RegEx.create_from_string("\\[[A-Z0-9][^\\]\\n]{0,3}\\]|\\([0-9]-[0-9]\\)|\\(or (press )?[A-Z0-9]|\\([A-Z]\\) ")


func check(ok: bool, what: String) -> void:
	checks += 1
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	root.get_node("Campaign").save_path = "user://controls_test.cfg"
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _mouse_words(t: String) -> Array:
	var found := []
	for w in MOUSE:
		if t.contains(w):
			found.append(w)
	for m in keys.search_all(t):
		found.append(m.get_string())
	return found


func _fresh(phone: bool) -> void:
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
		main.hud.layout(640, 1385, true)
	await _frames(3)


func _run() -> void:
	_w()
	_s()
	await _k()
	await _p()
	_f()
	if main != null:
		main.free()
	C.scheme = "mouse"
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


# --- W ---

func _texts() -> Array:
	var out := []
	for s in load("res://scripts/ui/tutorial.gd").new().steps:
		out.append(["Tutorial: " + s[0], s[1]])
	out.append(["story hint", "Click or Space to continue  ·  Esc to skip  (1/3)"])
	out.append(["cutscene hint", "Click or Space to continue  ·  Esc to skip   1/3"])
	out.append(["cutscene title", "Click to begin"])
	for t in ["Click the enemy to focus fire on (Esc: cancel)", "Click the troop to protect (Esc: cancel)", "Click where they fall back to (Esc: cancel)",
			"Drag out an area to guard (Esc: cancel)", "Click the troop for the Healer to stay with (Esc: cancel)"]:
		out.append(["order prompt", t])
	var G = load("res://scripts/game/guide.gd")
	for k in G.TIPS:
		out.append(["guide: " + k, G.TIPS[k][1]])
	return out


func _w() -> void:
	C.scheme = "mouse"
	check(_texts().all(func(t): return C.say(t[1]) == t[1]), "W  with a mouse and keys every text is as it was")
	C.scheme = "touch"
	var bad := []
	for t in _texts():
		var found := _mouse_words(C.say(t[1]))
		if not found.is_empty():
			bad.append("%s: %s (%s)" % [t[0], ", ".join(found), C.say(t[1])])
	check(bad.is_empty(), "W  on a touchscreen no clicks, mouse or keys in the Tutorial, story, order prompts or guide%s" % ("" if bad.is_empty() else ":\n      " + "\n      ".join(bad)))
	check(C.say("Click or Space to continue  ·  Esc to skip  (1/3)") == "Tap to continue  (1/3)", "W  ...the story says \"%s\"" % C.say("Click or Space to continue  ·  Esc to skip  (1/3)"))
	check(C.say("Buy an upgrade by clicking a card (or press Q, W, E or R).") == "Buy an upgrade by tapping a card.", "W  ...\"%s\"" % C.say("Buy an upgrade by clicking a card (or press Q, W, E or R)."))
	C.scheme = "pad"
	check(C.say("Click or Space to continue  ·  Esc to skip  (1/3)") == "A to continue  ·  B to skip  (1/3)", "W  on a controller the story says \"%s\"" % C.say("Click or Space to continue  ·  Esc to skip  (1/3)"))
	check(C.say("Click the enemy to focus fire on (Esc: cancel)") == "Press A on the enemy to focus fire on (B: cancel)", "W  ...an order prompt \"%s\"" % C.say("Click the enemy to focus fire on (Esc: cancel)"))
	C.scheme = "mouse"


# --- S ---

func _s() -> void:
	C.scheme = "mouse"
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	C.notice(pad)
	check(C.scheme == "pad", "S  a controller's button: the controller's words")
	var t := InputEventScreenTouch.new()
	t.pressed = true
	C.notice(t)
	check(C.scheme == "touch", "S  a touch: a touchscreen's")
	var fake := InputEventMouseButton.new()
	fake.pressed = true
	fake.button_index = MOUSE_BUTTON_LEFT
	fake.device = InputEvent.DEVICE_ID_EMULATION
	C.notice(fake)
	check(C.scheme == "touch", "S  ...a click the engine made from a touch doesn't undo that")
	var k := InputEventKey.new()
	k.pressed = true
	k.keycode = KEY_A
	C.notice(k)
	check(C.scheme == "mouse", "S  a key: the mouse-and-keys words again")


# --- K ---

func _story(cut: bool) -> Control:
	var hud = main.hud
	var line := {"who": "ogre_king" if cut else "maren", "text": "One little fire on the field, and another, and another."}
	hud.play_story([line, line, line])
	await _frames(3)
	return hud.story


func _k() -> void:
	await _fresh(true)
	for cut in [false, true]:
		var what := "cutscene" if cut else "story box"
		C.scheme = "touch"
		var st: Control = await _story(cut)
		check(st != null and st.hint.text.begins_with("Tap to continue") and st.skip_btn.visible, "K  %s on a phone: \"%s\", and a Skip button" % [what, st.hint.text if st != null else "-"])
		st.skip_btn.pressed.emit()
		await _frames(3)
		check(main.hud.story == null and not is_instance_valid(st), "K  ...Skip skips it (all three lines)")
		C.scheme = "mouse"
		st = await _story(cut)
		check(st.hint.text.begins_with("Click or Space") and not st.skip_btn.visible, "K  %s with a mouse: as before, no Skip button" % what)
		var a := InputEventJoypadButton.new()
		a.button_index = JOY_BUTTON_A
		a.pressed = true
		var before: int = st.at
		st.advance()   # (the line typed out)
		st._input(a)
		await _frames(2)
		check(st.at > before and st.hint.text.begins_with("A to continue"), "K  %s: a controller's A goes on, and the hint speaks of buttons (%s)" % [what, st.hint.text])
		var b := InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_B
		b.pressed = true
		st._input(b)
		await _frames(3)
		check(main.hud.story == null and not is_instance_valid(st), "K  ...and B skips it")
	C.scheme = "mouse"


# --- P ---

func _p() -> void:
	await _fresh(true)
	var hud = main.hud
	check(hud.compact, "P  (the phone layout)")
	for h in [["archer", Vector2(600, 500)], ["frost", Vector2(40, 300)], ["mage", Vector2(320, 120)]]:
		main.placing_type = h[0]
		main.hiring.hire_at(h[1])
	main.placing_type = ""
	await _frames(2)
	for w in main.battlefield.get_warriors():
		w.position = w.post
		var sd = main.service.soldier_of(w)
		if sd != null:
			sd.veteran = true
			sd.rank = 3
			for i in 4:
				sd.add_deed("first_blood", "Goblin")
		w.legend = {"name": "Stormcaller", "desc": "Every fifth shot splits into three arrows that each strike a different foe nearby."}
	var off := []
	for w in main.battlefield.get_warriors():
		hud.show_unit_card(w, w.position)
		await _frames(2)
		hud.show_unit_card(w, w.position)
		var r: Rect2 = Rect2(hud.hover_card.position, hud.hover_card.size)
		if r.position.x < 0.0 or r.end.x > hud.ui_w or r.position.y < 0.0 or r.end.y > hud.panel_top + 1.0:
			off.append("%s at %s: card %s" % [w.kind, w.position.round(), r])
	check(off.is_empty(), "P  a veteran's card stays on the screen wherever it stands%s" % ("" if off.is_empty() else ": " + "; ".join(off)))
	hud.hide_hover()
	# More orders.
	main.selected = main.battlefield.get_warriors()[0]
	await _frames(1)
	hud.toggle_orders(main)
	await _frames(1)
	hud.orders_page = 1
	hud._open_orders(main, [main.selected])
	await _frames(2)
	var over := []
	for f in ["stance", "cmd", "retreat_at", "preset"]:
		var row: Array = hud.orders_ui.get(f, {}).values()
		for i in row.size():
			var b: Button = row[i]
			if i + 1 < row.size() and b.position.x + b.size.x > (row[i + 1] as Button).position.x + 0.5:
				over.append("%s over %s" % [b.text.replace("\n", " "), (row[i + 1] as Button).text.replace("\n", " ")])
			if b.get_theme_font_size("font_size") < 10 and not b.text.contains("\n"):
				over.append("%s at size %d" % [b.text, b.get_theme_font_size("font_size")])
	check(over.is_empty(), "P  More orders: every button keeps to its own space, its words readable%s" % ("" if over.is_empty() else ": " + ", ".join(over)))
	hud._close_orders()
	# The scouts' report and the Army list, a new foe's card.
	main.deploying = false
	main.wave = 3
	await _frames(3)
	var scouts: Control = hud.army.scout_card
	check(scouts.visible, "P  (the scouts' report is up between waves)")
	hud.army.toggle_army(main)
	await _frames(2)
	check(not scouts.visible, "P  the Army list open: the scouts' report isn't drawn over it")
	hud.army.toggle_army(main)
	await _frames(2)
	hud.show_foe("wolf", "Wolf", "Fast. Runs past your troops to bite at the walls.")
	await _frames(1)
	check(scouts.visible and hud.foe_card.position.y >= scouts.position.y + scouts.size.y, "P  a new foe's card comes under the scouts' report (%.0f, the report ends at %.0f)" % [hud.foe_card.position.y, scouts.position.y + scouts.size.y])


# --- F ---

func _f() -> void:
	var Forge = load("res://scripts/ui/forge.gd")
	Forge.fonts()
	var f: Font = Forge.font
	var w_fi := f.get_string_size("fi", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var w_sep := f.get_string_size("f", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + f.get_string_size("i", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	check(absf(w_fi - w_sep) < 0.5, "F  \"fi\" is drawn as its two letters, not a ligature (%.1f px vs %.1f)" % [w_fi, w_sep])
