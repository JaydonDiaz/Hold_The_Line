extends SceneTree
## Records a few seconds of battle for the store page, posts and short videos: an army set
## up partway through a game, then the real battle playing itself. Needs a window; Godot's
## movie writer keeps the picture and the sound (and plays none of it aloud):
##   godot --path . --fixed-fps 30 --write-movie out.avi -s tools/clips.gd -- <scene> [seconds]
## The movie is the size of the window override in project.godot (480x780): for another,
## record from a copy of the project with that changed.
## Scenes: wall, king, frost, forest (see SCENES). Never touches the player's saves.

const SCENES := {
	"wall": {"map": "", "wave": 16, "warm": 2.5, "tiers": 3, "foes": ["warlord", "ogre", "ogre", "troll", "troll", "troll", "orc", "orc", "orc", "orc", "orc", "shieldbearer", "shieldbearer", "goblin", "goblin", "goblin", "goblin", "goblin", "goblin", "wolf", "wolf", "wolf"]},
	"king": {"map": "ds_dawngate", "wave": 20, "warm": 2.5, "tiers": 4, "foes": ["ogre_king", "ogre", "ogre", "orc", "orc", "orc", "orc", "orc", "orc", "goblin", "goblin", "goblin", "goblin", "goblin", "goblin"]},
	"frost": {"map": "frostmarch_pass", "wave": 16, "warm": 2.5, "tiers": 3, "foes": ["pale_colossus", "wolf", "wolf", "wolf", "wolf", "wolf", "orc", "orc", "orc", "orc", "slime", "slime", "troll", "troll"]},
	"forest": {"map": "greenwood_roads", "wave": 16, "warm": 2.5, "tiers": 3, "foes": ["hollowfang", "wolf", "wolf", "wolf", "wolf", "wolf", "wolf", "orc", "orc", "orc", "goblin", "goblin", "goblin", "goblin", "wyvern"]},
}
const ARMY := [["swordsman", 200, 455, 0], ["swordsman", 320, 440, 2], ["swordsman", 440, 455, 0], ["pikeman", 260, 470, 0], ["pikeman", 380, 470, 1],
	["martial", 150, 480, 0], ["martial", 490, 480, 1], ["archer", 130, 600, 1], ["archer", 230, 615, 2], ["archer", 410, 615, 1], ["archer", 510, 600, 2],
	["mage", 290, 590, 2], ["mage", 350, 590, 0], ["frost", 180, 560, 2], ["frost", 460, 560, 1], ["healer", 320, 640, 0], ["bard", 260, 650, 0], ["alchemist", 390, 560, 1],
	["cannon", 90, 660, 0], ["ballista", 550, 660, 0]]

var main
var scene := {}
var length := 12.0
var t := 0.0
var frame := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	scene = SCENES[args[0] if args.size() > 0 else "wall"]
	if args.size() > 1:
		length = float(args[1])
	root.get_node("Campaign").save_path = "user://clips_campaign.cfg"
	root.get_node("Campaign").started_once = true   # (straight past the Start Game screen)
	seed(7)
	main = load("res://main.tscn").instantiate()
	main.records_path = ""
	root.add_child(main)


func _begin() -> void:
	main.hud.hide_mode_select()
	main.classic_map = scene["map"]
	main.setup.choose_mode("normal")
	main.gold = 999999
	main.wave = int(scene["wave"]) - 1
	for a in ARMY:
		main.placing_type = a[0]
		main.hiring.hire_at(Vector2(a[1], a[2]))
		var all: Array = main.battlefield.get_warriors()
		var w = all[-1] if not all.is_empty() else null
		if w != null and w.kind == a[0]:
			w.position = w.post
			main.selected = w
			for i in int(scene["tiers"]):
				main.groups.upgrade_selected(a[3])
			if w.move_mode == "free":
				w.move_mode = "guard"   # (they hold the line, rather than chase the enemy off the top)
	main.placing_type = ""
	main.formation_ctl._cancel()
	main.gold = 340
	main.waves.start_wave()
	var i := 0
	for kind in scene["foes"]:
		# Already well down the field: the biggest in the middle, the rest round it in rows.
		var at := Vector2(320, 150) if i == 0 else Vector2(95 + (i * 137) % 460, 170 + (i % 5) * 34)
		main.waves._spawn_enemy(kind, int(scene["wave"]), at)
		i += 1
	main.hud.visible = false   # (the field alone: the panel's words are too small in a clip)


func _process(d: float) -> bool:
	frame += 1
	t += d
	if frame == 5:
		_begin()
	return t > float(scene["warm"]) + length
