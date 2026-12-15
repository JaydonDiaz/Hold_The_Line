extends SceneTree
## A tour of every screen, one screenshot each, to check the look across the whole game:
## the title and its card sets, settings, a battle's HUD (a unit picked, a hire card, the
## foe card, the orders box, the castle's tabs), the menu box, the end screens, Freeplay,
## the Tutorial, a story box, the campaign map and its Ledger, the campaign's end.
## Needs a window (not --headless):
##   godot --path . --resolution 640x1040 -s tools/ui_tour.gd -- <out dir> [only these steps]
## (Uses its own campaign save, never the player's.)

var out := ""
var only := []
var main
var step := 0
var wait := 0
var campaign
var steps := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	only = args.slice(1)
	campaign = root.get_node("Campaign")
	campaign.save_path = "user://ui_tour_campaign.cfg"
	campaign.started_once = true
	steps = [
		["00_start", func(): _fresh(); main.hud.hide_mode_select(); main.hud.show_splash(func(): pass), 90],
		["01_title", func(): _fresh(), 80],
		["01b_campaign_slots", func(): main.hud._show_cards("campaign"), 70],
		["02_battlefields", func(): main.hud._show_cards("classic"), 70],
		["02b_viewer", func(): main.hud.show_battlefields("normal"), 60],
		["02c_viewer_greenwood", func(): _view("greenwood_roads"), 30],
		["02d_viewer_gate", func(): _view("monastery_gate"), 30],
		["02e_viewer_carnival", func(): _view("city_carnival"), 30],
		["03_battle_modes", func(): main.hud._show_cards("battle"), 70],
		["03b_trials", func(): main.hud._show_cards("challenges2"), 70],
		["03c_draft", func(): main.hud._show_cards("draft:777:assassin.archer"), 50],
		["03d_daily", func(): main.hud._show_cards("chd:daily-20261214"), 50],
		["04_settings", func(): _fresh(); main.hud.show_settings(), 40],
		["04b_credits", func(): main.hud.show_credits(), 30],
		["04c_wardrobe", func(): _fresh(); main.hud.show_wardrobe(), 40],
		["04d_wardrobe_dressed", func(): _dress_all(); _fresh(); main.hud.show_wardrobe(), 40],
		["04e_title_dressed", func(): _fresh(), 80],
		["04f_codex", func(): _fresh(); main.hud.show_codex(), 40],
		["04g_codex_relics", func(): _fresh(); main.hud.show_codex(23), 40],
		["04h_codex_music", func(): _fresh(); main.hud.show_codex(24), 40],
		["05_battle_hud", func(): _battle(); _pick("archer"), 60],
		["06_hire_card", func(): main.selected = null; main.hud._show_hire_card("frost", main.hud.hire_buttons["frost"]); main.hud.show_foe("wolf", "Wolf", "Fast. Runs past your troops to bite at the walls."), 40],
		["06b_pick", func(): main.hud.hide_hover(); _pick("swordsman"), 10],
		["07_orders", func(): main.hud.toggle_orders(main), 40],
		["08_abilities", func(): main.hud.toggle_orders(main); main.selected = null; main.formation_ctl.switch_tab("abilities"), 30],
		["09_castle", func(): main.castle_ctl.select_castle(), 30],
		["10_menu", func(): main.hud.show_menu_confirm(), 30],
		["10b_guide", func(): _battle(); main.hud.show_guide("A soldier promoted", load("res://scripts/game/guide.gd").TIPS["promoted"][1], "Veterancy and service records", 30.0), 30],
		["11_end", func(): _battle(); main.hud.show_end(false, 7, 9, false, "The castle fell."), 60],
		["12_freeplay", func(): _fresh(); main.hud.hide_mode_select(); main.setup.choose_mode("freeplay"), 60],
		["13_tutorial", func(): _fresh(); main.hud.hide_mode_select(); main.setup.choose_mode("tutorial"), 120],
		["14_story", func(): _battle(); main.hud.play_story([{"who": "hale", "text": "Commander, the scouts are back. Goblins on all three roads, and wolves with them."}]), 90],
		["15_world_map", func(): _map(), 90],
		["16_ledger", func(): main.hud.world_map.show_ledger(), 40],
		["16b_training", func(): _map(); main.hud.world_map.show_training(), 60],
		["19_cutscene", func(): _battle(); main.hud.play_story([{"who": "ogre", "text": "One little fire on the frontier? Let it flicker."}]), 120],
		["20_group", func(): _battle(); main.groups._set_group(main.battlefield.get_warriors()), 40],
		["21_powers", func(): main.formation_ctl._cancel(); main.gold = 5000; main.castle_ctl.ability_item("fireball"); main.castle_ctl.ability_item("arrows"); main.castle_ctl.ability_item("heal"), 40],
		["22_retreat", func(): _fresh(); main.hud.hide_mode_select(); main.missions._on_mode_chosen("battle:long_retreat:normal"), 200],
		["17_battle_end", func(): _battle(); main.hud.show_battle_end(true, "The Old Fort", "You held the fort for 12 waves.", "Best: 12 waves", "battle:old_fort", 12), 60],
		["18_campaign_end", func(): _battle(); main.hud.show_campaign_end(true, (load("res://scripts/data/campaign_data.gd").MISSIONS["stonehollow"] as Dictionary), 5, "Every workshop stood."), 60],
		# The expansion's screens (docs/expansion_roadmap.md, Phase 1).
		["30_scouts", func(): _battle(); main.deploying = false; main.wave = 9; _veterans(), 40],
		["31_veteran_card", func(): main.selected = main.battlefield.get_warriors()[0]; main.hud.show_unit_card(main.selected, main.selected.position), 30],
		["32_more_orders", func(): main.hud.hide_hover(); main.groups._set_group(main.battlefield.get_warriors()); main.hud.orders_page = 1; main.hud.toggle_orders(main), 40],
		["33_formation_bonus", func(): main.hud.toggle_orders(main); main.hud.orders_page = 0; _formed(), 140],
		["34_groups_notices", func(): _groups_and_notices(), 30],
		["35_paused", func(): main.modes.toggle_pause(), 30],
		["36_army", func(): main.modes.toggle_pause(); main.hud.army.toggle_army(main), 30],
		["37_overlays", func(): main.hud.army.toggle_army(main); main.hud.army.toggle_view(main); for k in main.drawing.OVERLAYS: main.drawing.overlays[k] = true, 40],
		["38_report", func(): _battle(); _veterans(); main.modes._finish(true); main.hud.army.report_btn.emit_signal("pressed"), 40],
		["39_end_report_btn", func(): _battle(); main.modes._finish(false), 40],
		["40_sandbox", func(): _fresh(); main.hud.hide_mode_select(); main.setup.choose_mode("freeplay"); main.hud.army.sandbox.toggle(main), 50],
		["41_medals", func(): _battle(); main.achieve.grant("legend"); main.hud.army.show_medals(main), 30],
		# Phase 2: Beacon Tower, Runic Gateways and their overlays; the Gateway stance.
		["42_beacon_gateway", func(): _expansion(); main.drawing.overlays["beacons"] = true, 60],
		["43_gateway_orders", func(): main.groups._set_group(main.battlefield.get_warriors().filter(func(w): return not w.is_emplacement())); main.hud.orders_page = 1; main.hud.toggle_orders(main), 40],
	]
	if not only.is_empty():
		steps = steps.filter(func(s): return only.has(s[0]))


func _fresh() -> void:
	if main != null:
		main.free()   # (gone now, not at the end of the frame: two games at once confuse the HUD)
	paused = false   # (a menu box left the game paused)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _battle() -> void:
	_fresh()
	main.classic_map = "greenwood_roads"
	main.hud.hide_mode_select()
	main.setup.choose_mode("normal")
	main.gold = 2000
	for h in [["swordsman", Vector2(200, 420)], ["archer", Vector2(440, 520)], ["mage", Vector2(320, 600)], ["frost", Vector2(240, 600)]]:
		main.placing_type = h[0]
		main.hiring.hire_at(h[1])
	main.placing_type = ""
	for w in main.battlefield.get_warriors():
		w.position = w.post


## A field with a Beacon Tower (Revealing Beacon) and two linked Runic Gateways.
func _expansion() -> void:
	_battle()
	main.expansion_open = true
	for h in [["beacon", Vector2(320, 500), [3, 1, 0, 0]], ["gateway", Vector2(140, 640), [2, 0, 1, 0]], ["gateway", Vector2(500, 420), [2, 0, 1, 0]]]:
		main.placing_type = h[0]
		main.hiring.hire_at(h[1])
		var w = main.battlefield.get_warriors()[-1]
		w.build_left = 0.0
		w.position = w.post
		w.tiers = h[2]
		w._apply_upgrades()
	main.placing_type = ""


## Some troops of every rank, to see their marks and records.
func _veterans() -> void:
	var r := 1
	for w in main.battlefield.get_warriors():
		var sd = main.service.soldier_of(w)
		if sd != null and sd.veteran:
			sd.xp = float(load("res://scripts/data/veterancy_data.gd").RANKS[r]["xp"]) + 10.0
			sd.rank = r
			sd.add("kills", 12 * r)
			sd.add("damage", 400 * r)
			sd.add_deed("first_blood", "Goblin")
			main.service._apply_rank(w, true)
			r = mini(r + 1, 4)


## A Shield Wall that's held.
func _formed() -> void:
	main.formation_ctl._cancel()
	var ts := []
	for h in [["swordsman", Vector2(260, 470)], ["swordsman", Vector2(320, 470)], ["pikeman", Vector2(380, 470)], ["healer", Vector2(320, 540)]]:
		main.placing_type = h[0]
		main.hiring.hire_at(h[1])
	main.placing_type = ""
	ts = main.battlefield.get_warriors().slice(-4)
	var f = main.formation_ctl.make_formation(ts, "shield_wall")
	for w in ts:
		w.position = w.post
	main.groups._set_group(ts)


func _groups_and_notices() -> void:
	main.formation_ctl._cancel()
	var ws: Array = main.battlefield.get_warriors()
	main.groups._set_group(ws.slice(0, 3))
	main.groups.assign_group(1)
	main.groups._set_group(ws.slice(3))
	main.groups.assign_group(2)
	ws[0].hp = ws[0].max_hp * 0.3
	main.events.emit("boss_arrived", {"name": "The Ogre King"})
	main.events.emit("castle_hit", {"amount": 5.0})
	ws[1].take_damage(99999.0)
	main.formation_ctl._cancel()


## The battlefield viewer, showing map `id`.
func _view(id: String) -> void:
	var v = main.hud.battlefields
	v.open_maps = v.maps.duplicate()   # (all of them, to see them unlocked)
	v.show_map(v.maps.find(id))


func _pick(kind: String) -> void:
	for w in main.battlefield.get_warriors():
		if w.kind == kind:
			main.selected = w
			return


func _map() -> void:
	_fresh()
	campaign.reset()
	campaign.new_campaign("normal")
	campaign.completed = ["ashwatch", "ashwatch_road", "stonehollow"]
	campaign.allies = ["stonehollow"]
	main.hud.hide_mode_select()
	main.hud.show_world_map(campaign)


func _process(_d: float) -> bool:
	if step >= steps.size():
		if main != null:
			main.queue_free()
		return true
	if wait == 0:
		steps[step][1].call()
		wait = int(steps[step][2])
		return false
	wait -= 1
	if wait == 0:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, steps[step][0]])
		print("shot ", steps[step][0])
		step += 1
	return false


## Every troop in its other costume (kept for this run only, never in the player's settings).
func _dress_all() -> void:
	var wardrobe = load("res://scripts/game/wardrobe.gd")
	wardrobe.path = ""
	for kind in main.Sprites.SKINS:
		wardrobe.choose(kind, main.Sprites.SKINS[kind].keys()[0])
