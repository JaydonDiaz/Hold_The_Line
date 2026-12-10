extends SceneTree
## Phase 7's presentation: the clutter settings (game/clutter.gd), the Codex in game and on
## the web (game/codex.gd, tools/codex_gen.gd), the field guide (game/guide.gd) and the
## relics' feedback on the field (game/relics.gd).
## Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/presentation_test.gd [-- SECTIONS]
## Prints one "ok"/"FAIL" line per check and a total; exits 1 if anything failed.
##
## X  Clutter: Full shows everything (as before); Key only drops numbers but keeps names; Off
##    drops every floating word; Reduced thins small bursts only once the field is busy;
##    Minimal keeps only big ones; fewer bodies; saved beside the volumes, read leniently
## C  Codex: every section the spec asks for, built from the data (numbers match it); the
##    relic entries Phase 6 left; the in-game Codex opens on its list and on a section
## G  Field guide: a card the first time a mechanic comes up, not in the first wave, one a
##    wave, once for this player, kept in the settings; never in the Tutorial
## R  Relics: the Banner of the First Oath flares and names itself; the Bell of Mercy rings
##    (its name now and then); each told on the event bus

const Clutter = preload("res://scripts/game/clutter.gd")
const Guide = preload("res://scripts/game/guide.gd")
const RD = preload("res://scripts/data/relics_data.gd")
const SETTINGS := "user://presentation_test_settings.cfg"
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
	root.get_node("Campaign").save_path = "user://presentation_test.cfg"
	Clutter.path = SETTINGS
	Guide.path = SETTINGS
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		only = args[0]
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _secs(s: float) -> void:
	await _frames(int(s * 60.0))


func _on(s: String) -> bool:
	return only == "" or s in only


func _run() -> void:
	seed(7)
	if _on("X"):
		await _clutter()
	if _on("C"):
		await _codex()
	if _on("G"):
		await _guide()
	if _on("R"):
		await _relics()
	if main != null:
		main.free()
	for p in ["user://presentation_test.cfg", SETTINGS]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _fresh(mode := "normal") -> void:
	if main != null:
		main.free()
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)
	await _frames(3)
	main.hud.picking = true
	main.setup.choose_mode(mode)
	main.gold = 99999
	await _frames(2)


func _texts() -> Array:
	return main.fx_layer.get_children().filter(func(f): return f.mode == "text").map(func(f): return f.text)


func _clear_fx() -> void:
	for f in main.fx_layer.get_children():
		f.free()


# --- X ---

func _clutter() -> void:
	check(Clutter.fx == 2 and Clutter.text == 2, "a test run starts with everything shown (Full, All)")
	await _fresh()
	var fx = main.effects
	_clear_fx()
	fx.spawn_text(Vector2(100, 100), "+12", Color.WHITE)
	fx.spawn_text(Vector2(100, 100), "Formation broken!", Color.WHITE)
	fx.spawn_burst(Vector2(100, 100), 12.0, Color.WHITE)
	check(_texts().size() == 2 and main.fx_layer.get_child_count() == 3, "Full / All: every word and burst, as before")
	Clutter.set_levels(2, 1)
	_clear_fx()
	fx.spawn_text(Vector2(100, 100), "+12", Color.WHITE)
	fx.spawn_text(Vector2(100, 100), "-30", Color.WHITE)
	fx.spawn_text(Vector2(100, 100), "Seasoned!", Color.WHITE)
	fx.spawn_text(Vector2(100, 100), "Formation broken!", Color.WHITE)
	check(_texts() == ["Seasoned!", "Formation broken!"], "Key only: no numbers, the names kept (%s)" % str(_texts()))
	Clutter.set_levels(2, 0)
	_clear_fx()
	fx.spawn_text(Vector2(100, 100), "Formation broken!", Color.WHITE)
	check(_texts().is_empty(), "Off: no floating words")
	Clutter.set_levels(1, 2)
	_clear_fx()
	for i in 10:
		fx.spawn_burst(Vector2(100, 100), 12.0, Color.WHITE)
	check(main.fx_layer.get_child_count() == 10, "Reduced: small bursts still shown on a quiet field")
	for i in Clutter.BUSY:
		fx.spawn_beam(Vector2(0, 0), Vector2(10, 10), Color.WHITE)
	var before: int = main.fx_layer.get_child_count()
	fx.spawn_burst(Vector2(100, 100), 12.0, Color.WHITE)
	fx.spawn_sparkle(Vector2(100, 100), Color.WHITE)
	check(main.fx_layer.get_child_count() == before, "...thinned once it's busy")
	fx.spawn_burst(Vector2(100, 100), 50.0, Color.WHITE)
	check(main.fx_layer.get_child_count() == before + 1, "...a big blast always shown")
	Clutter.set_levels(0, 2)
	_clear_fx()
	fx.spawn_burst(Vector2(100, 100), 12.0, Color.WHITE)
	fx.spawn_flash(Vector2(100, 100), 20.0)
	fx.spawn_beam(Vector2(0, 0), Vector2(10, 10), Color.WHITE)
	fx.spawn_burst(Vector2(100, 100), 40.0, Color.WHITE)
	check(main.fx_layer.get_child_count() == 2, "Minimal: only the beam and the big blast")
	check(Clutter.corpse_cap() < 40, "...and fewer falling bodies (%d)" % Clutter.corpse_cap())
	# Saved beside the volumes, read back; nonsense read leniently.
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	check(int(cfg.get_value("display", "effects", -1)) == 0 and int(cfg.get_value("display", "text", -1)) == 2, "saved in the settings file")
	cfg.set_value("audio", "music", 0.3)
	cfg.set_value("display", "effects", 9)
	cfg.save(SETTINGS)
	Clutter.load_choice()
	check(Clutter.fx == 2 and Clutter.text == 2, "...an unknown level read as the nearest (clamped)")
	Clutter.set_levels(1, 1)
	cfg = ConfigFile.new()
	cfg.load(SETTINGS)
	check(is_equal_approx(float(cfg.get_value("audio", "music", 0.0)), 0.3), "...the volumes kept when it's saved")
	Clutter.set_levels(2, 2)
	# The Settings panel's buttons step through the levels.
	main.hud.show_settings()
	await _frames(2)
	var b: Button = main.hud.find_child("clutter_fx", true, false)
	check(b != null and b.text == "Full", "Settings shows the effects level (%s)" % (b.text if b != null else "none"))
	if b != null:
		b.pressed.emit()
		check(Clutter.fx == 1 and b.text == "Reduced", "...a press steps it down: Reduced")
	var t: Button = main.hud.find_child("clutter_text", true, false)
	if t != null:
		t.pressed.emit()
		check(Clutter.text == 1 and t.text == "Key only", "...and combat text: Key only")
	Clutter.set_levels(2, 2)


# --- C ---

func _codex() -> void:
	var secs: Array = load("res://scripts/game/codex.gd").sections()   # (loaded once the game's autoloads are up)
	var titles: Array = secs.map(func(s): return s["title"])
	for want in ["Veterancy and service records", "Formations", "Advanced orders", "Control groups", "Scout reports", "Crosspath synergies",
			"Inter-unit reactions", "Beacon Tower", "Runic Gateway", "New foes", "Elite foes", "Regional minibosses", "Regional terrain",
			"Campaign operations", "Faction reinforcements", "Champions", "The Hall of Remembrance", "Battle types", "Challenge mode",
			"Expedition", "Relics", "Achievements", "Quality of life", "Music of the Line", "Settings and the Wardrobe"]:
		check(titles.has(want), "the Codex has %s" % want)
	var rel: Dictionary = secs[titles.find("Relics")]
	var named := 0
	for id in RD.RELICS:
		for l in rel["lines"]:
			if str(l).begins_with(RD.RELICS[id]["name"] + " (" + RD.RELICS[id]["rarity"] + ")"):
				named += 1
				break
	check(named == RD.RELICS.size(), "every relic has its entry, with its rarity (%d of %d)" % [named, RD.RELICS.size()])
	check(str(rel["lines"][0]).contains("At most %d carried" % RD.MAX_HELD), "...and the rules: how many carried")
	var bt: Dictionary = secs[titles.find("Beacon Tower")]
	check(" ".join(bt["lines"]).contains("open in Classic"), "the Beacon's entry says it's in Classic now")
	var empty := secs.filter(func(s): return (s["lines"] as Array).is_empty())
	check(empty.is_empty(), "no section is empty")
	# In game.
	await _fresh()
	main.hud.show_codex()
	await _frames(2)
	var first: Button = main.hud.find_child("section_0", true, false)
	check(first != null and main.hud.find_child("section_%d" % (secs.size() - 1), true, false) != null, "the in-game Codex lists every section")
	first.pressed.emit()
	await _frames(2)
	var text: RichTextLabel = main.hud.find_child("text", true, false)
	check(text != null and text.text.contains(str(secs[0]["lines"][0]).left(30)), "...a section opens on its own page")
	var back: Button = main.hud.find_child("back", true, false)
	back.pressed.emit()
	await _frames(2)
	check(main.hud.find_child("section_0", true, false) != null, "...and Back returns to the list")
	main.hud.show_settings()
	await _frames(1)
	check(main.hud.find_child("codex", true, false) != null, "Settings has a Codex button")


# --- G ---

func _guide() -> void:
	Guide.reset()
	await _fresh()
	main.guide.start(true)   # (as for a player)
	var g = main.guide
	main.wave = 1
	main.events.emit("promoted", {})
	check(g.last == "" and main.hud.get_node_or_null("guide_card") == null, "no card in the first wave")
	main.wave = 2
	main.events.emit("promoted", {})
	check(g.last == "promoted" and main.hud.get_node_or_null("guide_card") != null, "a promotion in wave 2: its card")
	check(main.hud.find_child("more", true, false) != null, "...with Read more (its Codex page)")
	main.events.emit("synergy", {})
	check(g.last == "promoted", "...one card a wave")
	main.wave = 3
	main.events.emit("promoted", {})
	check(g.last == "promoted" and g.shown_wave == 2, "a card seen isn't shown again")
	main.events.emit("synergy", {})
	check(g.last == "synergy", "...another mechanic the next wave has its own")
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	var seen: Array = cfg.get_value("guide", "seen", [])
	check(seen.has("promoted") and seen.has("synergy"), "kept in the settings (%s)" % str(seen))
	Guide.seen.clear()
	Guide.load_seen()
	check(Guide.seen.has("synergy"), "...and read back")
	(main.hud.find_child("more", true, false) as Button).pressed.emit()
	await _frames(2)
	check(main.modes.paused and main.hud.find_child("text", true, false) != null, "Read more: the battle paused, the Codex at its page")
	main.modes.set_paused(false)
	Guide.reset()
	await _fresh("tutorial")
	main.guide.start(false)   # (what setup does for the Tutorial)
	main.wave = 3
	main.events.emit("promoted", {})
	check(main.guide.last == "", "never in the Tutorial")
	await _fresh()
	check(not main.guide.enabled, "...nor in a test run")
	Guide.reset()


# --- R ---

func _relics() -> void:
	await _fresh()
	main.relics.start(["first_oath", "bell_of_mercy"])
	var heard := []
	main.events.on("relic", func(d): heard.append(d["id"]))
	main.placing_type = "swordsman"
	main.hiring.hire_at(Vector2(320, 500))
	main.placing_type = ""
	var w = main.battlefield.get_warriors().filter(func(x): return x.kind == "swordsman")[0]
	w.build_left = 0.0
	main.waves.start_wave()
	main.spawn_queue.clear()
	await _frames(2)
	_clear_fx()
	w.take_damage(99999.0)
	await _frames(3)
	check(w.is_active(), "the Banner of the First Oath: the first troop downed rises")
	check(_texts().has("First Oath!") and heard.has("first_oath"), "...flaring, its name over the troop, told on the event bus")
	_clear_fx()
	main.relics.warded.clear()
	main.relics.on_heal(w)
	check(heard.has("bell_of_mercy") and main.fx_layer.get_child_count() >= 1, "the Bell of Mercy rings on a healed troop")
	_clear_fx()
	main.relics.warded.clear()
	main.relics.on_heal(w)
	check(not _texts().has("Bell of Mercy"), "...its name only now and then (it rings on every heal)")
