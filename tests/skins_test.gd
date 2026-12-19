extends SceneTree
## Alternative costumes (Sprites.SKINS) and the Wardrobe that picks them. Run from the
## project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/skins_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## O  Every skin has all its outfits: the plain look and one for each path the troop's own
##    outfits have, 16 rows of at least 16, every color letter known
## R  Every look of every skin renders: both walk frames, every pose, every mix of two paths,
##    the Knight's lance; none blank, none with a missing color
## S  The choice is saved in the settings (beside the volumes), loaded back, an unknown one
##    ignored; no campaign save is touched
## D  Default stays the default: nothing worn without a choice, and the troops' own looks
##    render exactly as before
## A  Worn everywhere: on the field, the hire bar, the title cards, an Archer tower's crew
## W  The Wardrobe screen: on the title menu, a row per troop with Default and the other
##    costume, five looks shown; picking one dresses the troop and saves it

const Sprites = preload("res://scripts/art/sprites.gd")
const Wardrobe = preload("res://scripts/game/wardrobe.gd")
const Data = preload("res://scripts/data/data.gd")
const SETTINGS := "user://skins_test_settings.cfg"
const SAVE := "user://skins_test_campaign.cfg"
const POSES := ["swing", "strike", "strike2", "plant", "couch", "level", "twirl", "draw", "cast", "raise", "strum", "serenade",
		"punch", "kick", "stance", "catch", "brew", "throw"]
# md5 of every troop's own looks (plain, path outfits and mixes, walk frames and poses),
# rendered: their pixels before the skins came in (see _default_hash).
const DEFAULT_HASH := "d14f084f55edd09db975520a20ba9a37"

var main
var fails := 0
var checks := 0
var only := ""


func check(ok: bool, what: String) -> void:
	checks += 1
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	root.get_node("Campaign").save_path = SAVE
	Wardrobe.path = SETTINGS
	_clear()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		only = args[0]
	_run.call_deferred()


func _clear() -> void:
	for f in [SETTINGS, SAVE]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _on(s: String) -> bool:
	return only == "" or s in only


func _run() -> void:
	if _on("D"):
		_defaults()   # (first: before anything has been worn)
	if _on("O"):
		_outfits()
	if _on("R"):
		_renders()
	if _on("S"):
		_saving()
	if _on("A"):
		await _everywhere()
	if _on("W"):
		await _wardrobe()
	Sprites.skin.clear()
	if main != null:
		main.free()
	_clear()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## The troop's own outfits: plain, then each path's that it has.
func _own(kind: String) -> Array:
	var out := [kind]
	for p in 4:
		if Sprites.SPRITES.has("%s_p%d" % [kind, p]):
			out.append("%s_p%d" % [kind, p])
	return out


## Every look of `look` (a kind, or a kind in a skin): plain, outfits, and two-path mixes.
func _looks(kind: String, look: String) -> Array:
	var out := [look]
	for p in 4:
		if Sprites.SPRITES.has("%s_p%d" % [look, p]):
			out.append("%s_p%d" % [look, p])
	for a in 4:
		for b in range(a + 1, 4):
			var c := Sprites.combo(kind, a, b, look)
			if c != "":
				out.append(c)
	return out


func _filled(tex: Texture2D) -> Array:
	var img: Image = Sprites._image_of(tex)
	var opaque := 0
	var magenta := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				opaque += 1
				if c.r > 0.9 and c.b > 0.9 and c.g < 0.15:
					magenta += 1
	return [opaque, magenta]


func _outfits() -> void:
	check(Sprites.SKINS.size() == 10, "O  ten troops have another costume: %s" % ", ".join(Sprites.SKINS.keys()))
	check(not Sprites.SKINS["martial"].has("dbz") and Sprites.SKINS["martial"].has("luchador"), "O  ...the Martial Artist's is the Luchador, no Dragon Ball")
	for kind in Sprites.SKINS:
		for sk in Sprites.SKINS[kind]:
			var look := "%s_%s" % [kind, sk]
			var missing := []
			var bad := []
			for own in _own(kind):
				var name: String = look + own.substr(kind.length())
				if not Sprites.SPRITES.has(name):
					missing.append(name)
					continue
				var rows: Array = Sprites._entry(name)["rows"]
				if rows.size() != 16 or rows.any(func(r): return (r as String).length() < 16):
					bad.append(name)
				var pal := Sprites._palette(name)
				for r in rows + Sprites._alt_rows(name):
					for ch in (r as String):
						if ch != "." and ch != "k" and ch != "_" and not pal.has(ch) and not Sprites.COMMON.has(ch):
							bad.append("%s '%s'" % [name, ch])
			check(missing.is_empty(), "O  %s (%s): every outfit there %s" % [kind, sk, missing])
			check(bad.is_empty(), "O  %s (%s): every row whole and every color known %s" % [kind, sk, bad])


func _renders() -> void:
	for kind in Sprites.SKINS:
		for sk in Sprites.SKINS[kind]:
			Sprites.skin[kind] = sk
			var look := Sprites.look_kind(kind)
			var blank := []
			var magenta := []
			var poses := 0
			for name in _looks(kind, look):
				var texes: Array = Sprites.frames(name).duplicate()
				for p in POSES:
					var t = Sprites.pose(name, p)
					if t != null:
						texes.append(t)
						poses += 1
				for t in texes:
					var f := _filled(t)
					if f[0] < 40:
						blank.append(name)
					if f[1] > 0:
						magenta.append(name)
			# Every pose the troop has, its skin has too (the same weapon, the same moves).
			var same := true
			for own in _own(kind):
				for p in POSES:
					var theirs = Sprites.pose(own, p)
					var mine = Sprites.pose(look + own.substr(kind.length()), p)
					if (theirs == null) != (mine == null):
						same = false
			check(blank.is_empty(), "R  %s: %d looks and %d poses render, none blank %s" % [look, _looks(kind, look).size(), poses, blank])
			check(magenta.is_empty(), "R  %s: no missing colors %s" % [look, magenta])
			check(same, "R  %s: every pose the troop's own outfits have" % look)
			check(Sprites.blink(Sprites.frames(look)[0]) != null or kind in ["martial", "assassin", "healer"],
					"R  %s: the plain look blinks (or wears a mask)" % look)
	# The Knight charging with a spear in a mix of outfits: the lance look, in the skin.
	var lance := Sprites.combo_forced("swordsman", 0, 3, {"right": 3, "left": "body"}, "swordsman_samurai_p0p3_lance", "swordsman_samurai")
	check(_filled(Sprites.frames(lance)[0])[0] > 40, "R  a Samurai's lance look (axe and spear) renders")
	Sprites.skin.clear()


func _saving() -> void:
	_clear()
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music", 0.3)
	cfg.save(SETTINGS)
	Wardrobe.choose("archer", "corsair")
	Wardrobe.choose("bard", "glam")
	Sprites.skin.clear()
	Wardrobe.load_choice()
	check(Sprites.skin == {"archer": "corsair", "bard": "glam"}, "S  the choices come back after a restart: %s" % str(Sprites.skin))
	cfg = ConfigFile.new()
	cfg.load(SETTINGS)
	check(is_equal_approx(float(cfg.get_value("audio", "music", 0.0)), 0.3), "S  ...kept in the settings, the volumes left as they were")
	Wardrobe.choose("archer", "")
	Sprites.skin.clear()
	Wardrobe.load_choice()
	check(Sprites.skin == {"bard": "glam"}, "S  Default chosen again sticks too: %s" % str(Sprites.skin))
	cfg = ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("wardrobe", "mage", "dbz")
	cfg.set_value("wardrobe", "goblin", "anything")
	cfg.save(SETTINGS)
	Wardrobe.load_choice()
	check(not Sprites.skin.has("mage") and not Sprites.skin.has("goblin"), "S  an unknown costume in the file is ignored")
	check(not FileAccess.file_exists(SAVE), "S  no campaign save written (its version untouched)")
	Wardrobe.choose("bard", "")
	Sprites.skin.clear()


## md5 over every troop's own looks, rendered.
func _default_hash() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for kind in Sprites.SKINS:
		for name in _looks(kind, kind):
			var texes: Array = Sprites.frames(name).duplicate()
			for p in POSES:
				var t = Sprites.pose(name, p)
				if t != null:
					texes.append(t)
			for t in texes:
				ctx.update(Sprites._image_of(t).get_data())
	return ctx.finish().hex_encode()


func _defaults() -> void:
	Sprites.skin.clear()
	var plain := true
	for kind in Sprites.SKINS:
		plain = plain and Sprites.look_kind(kind) == kind
	check(plain, "D  nothing chosen: every troop wears its own outfits")
	var h := _default_hash()
	check(h == DEFAULT_HASH, "D  the troops' own looks render exactly as before (%s)" % h)
	var chained := []
	for name in Sprites.SPRITES:
		var base: String = Sprites.SPRITES[name].get("base", "")
		if base != "" and Sprites.SPRITES[base].has("base") and not Sprites.SKINS.has(name.get_slice("_", 0)):
			chained.append(name)
		elif base != "" and Sprites.SPRITES[base].has("base"):
			var sk: String = name.get_slice("_", 1)
			if not Sprites.SKINS[name.get_slice("_", 0)].has(sk):
				chained.append(name)
	check(chained.is_empty(), "D  only skins sit on an outfit that sits on another %s" % str(chained))


func _fresh() -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(3)


func _everywhere() -> void:
	Wardrobe.path = ""
	Sprites.skin.clear()
	await _fresh()
	check(Sprites.skin.is_empty(), "A  a test run never puts on the player's saved choice")
	main.hud.hide_mode_select()
	main.records_path = ""
	Wardrobe.choose("swordsman", "samurai")
	Wardrobe.choose("archer", "corsair")
	main.setup.choose_mode("normal")
	await _frames(4)
	main.missions._lock_portrait(true)
	await _frames(2)
	main.gold = 99999
	main.spawn_queue.clear()
	main.placing_type = "swordsman"
	main.hiring.hire_at(Vector2(320, 560))
	main.placing_type = ""
	var w = main.battlefield.get_warriors().filter(func(x): return x.kind == "swordsman")[-1]
	check(w.sprite_name() == "swordsman_samurai" and w._look()["name"] == "swordsman_samurai", "A  a hired Knight is drawn as a Samurai (%s)" % w.sprite_name())
	main.selected = w
	for p in [0, 0, 0, 3, 3, 3]:
		main.groups.upgrade_selected(p)
	main.selected = null
	check(w.sprite_name() == "swordsman_samurai_p0p3", "A  ...Damage III and Charge III: the Samurai outfits mixed (%s)" % w.sprite_name())
	var lance: Dictionary = w._lance_look(w._look())
	check((lance["name"] as String).begins_with("swordsman_samurai"), "A  ...his lance look too (%s)" % lance["name"])
	var bar = main.hud.hire_buttons.get("swordsman")
	check(Sprites.troop_icon("swordsman") == Sprites.frames("swordsman_samurai")[0], "A  the troop's picture (hire bar, title cards, map) is the Samurai")
	check(bar != null and (bar.icon == null or bar.icon == Sprites.troop_icon("swordsman")), "A  ...and the hire bar uses it (when it shows pictures)")
	main.placing_type = "tower"
	main.hiring.hire_at(Vector2(200, 600))
	main.placing_type = ""
	var archer_tower = main.battlefield.get_warriors().filter(func(x): return x.kind == "tower")
	if not archer_tower.is_empty() and archer_tower[-1].has_method("_crew_look") and archer_tower[-1].MOUNTS.has("tower"):
		var crew: Dictionary = archer_tower[-1]._crew_look()
		check((crew["name"] as String).begins_with("archer_corsair"), "A  an Archer tower's crew is a Corsair (%s)" % crew["name"])
	Sprites.skin.erase("archer")
	Sprites.skin.erase("swordsman")
	w._look_key = -1
	check(w.sprite_name() == "swordsman_p0p3", "A  Default again: his own outfits (%s)" % w.sprite_name())


func _wardrobe() -> void:
	Wardrobe.path = SETTINGS
	_clear()
	Sprites.skin.clear()
	await _fresh()
	main.hud._show_cards("top")
	await _frames(2)
	var names: Array = main.hud.mode_cards.map(func(c): return (c.get_child(0) as Label).text)
	check("Settings" in names and not "Wardrobe" in names, "W  the title menu has Settings, the Wardrobe in it: %s" % ", ".join(names))
	main.hud.mode_cards[names.find("Settings")].pressed.emit()
	await _frames(2)
	var btn = main.hud.find_child("wardrobe", true, false)
	check(btn is Button and btn.text == "Wardrobe", "W  ...Settings has a Wardrobe button")
	if btn == null:
		return
	btn.pressed.emit()
	await _frames(2)
	var dims: Array = main.hud.get_children().filter(func(c): return c.has_meta("wardrobe"))
	check(dims.size() == 1, "W  ...it opens")
	if dims.is_empty():
		return
	var rows: Array = dims[0].find_children("*", "Panel", true, false).filter(func(p): return Sprites.SKINS.has(String(p.name)))
	check(rows.size() == 10, "W  a row for each of the ten troops")
	var ok := true
	for row in rows:
		var btns: Array = row.get_children().filter(func(c): return c is Button)
		var icons: Array = row.get_children().filter(func(c): return c is TextureRect)
		var labels: Array = btns.map(func(b): return b.text)
		ok = ok and labels[0] == "Default" and labels[1] == Sprites.SKINS[String(row.name)].values()[0] and icons.size() == 5 \
				and btns[0].button_pressed and not btns[1].button_pressed
	check(ok, "W  each: Default (worn) and its other costume, and five looks: plain and a path each")
	var bard: Control = rows.filter(func(r): return r.name == "bard")[0]
	var b_icons: Array = bard.get_children().filter(func(c): return c is TextureRect)
	var before: Array = b_icons.map(func(i): return i.texture)
	var b_btns: Array = bard.get_children().filter(func(c): return c is Button)
	b_btns[1].pressed.emit()
	check(Sprites.skin.get("bard", "") == "glam" and b_btns[1].button_pressed and not b_btns[0].button_pressed, "W  picking Glam Rock dresses the Bard in it")
	var changed := true
	for i in 5:
		changed = changed and b_icons[i].texture != before[i]
	check(changed and b_icons[1].texture == Sprites.frames("bard_glam_p0")[0], "W  ...all five looks shown change to it")
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	check(cfg.get_value("wardrobe", "bard", "") == "glam", "W  ...and it's saved")
	b_btns[0].pressed.emit()
	check(not Sprites.skin.has("bard") and b_icons[0].texture == Sprites.frames("bard")[0], "W  Default puts the Bard back in his own outfits")
	Sprites.skin.clear()
