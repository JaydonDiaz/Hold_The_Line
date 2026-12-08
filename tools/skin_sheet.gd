extends SceneTree
## Renders every troop's costumes for review: for each troop, its own looks (plain, then
## tier 3 in each path) on the left and its other costume's on the right; or, with a kind,
## that troop's two costumes in full: every look, mix of two paths and pose.
## Run: godot --headless --path . -s tools/skin_sheet.gd -- <out.png> [kind]

const Sprites = preload("res://scripts/art/sprites.gd")
const POSES := ["swing", "strike", "strike2", "plant", "couch", "level", "twirl", "draw", "cast", "raise", "strum",
		"serenade", "punch", "kick", "stance", "catch", "brew", "throw"]
const BG := Color(0.25, 0.47, 0.22)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		_one(args[0], args[1])
	else:
		_all(args[0])
	quit()


func _looks(kind: String, look: String, combos: bool) -> Array:
	var out := [look]
	for p in 4:
		var n := "%s_p%d" % [look, p]
		out.append(n if Sprites.SPRITES.has(n) else look)
	if combos and Sprites.COMBOS.has(kind):
		for a in 4:
			for b in range(a + 1, 4):
				out.append(Sprites.combo(kind, a, b, look))
	return out


func _all(out: String) -> void:
	var kinds := Sprites.SKINS.keys()
	var img := Image.create(18 * 11 + 2, 18 * kinds.size() + 2, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	for r in kinds.size():
		var kind: String = kinds[r]
		var row: Array = _looks(kind, kind, false) + [""] + _looks(kind, "%s_%s" % [kind, Sprites.SKINS[kind].keys()[0]], false)
		for c in row.size():
			if row[c] == "":
				img.fill_rect(Rect2i(c * 18 + 9, r * 18 + 1, 1, 16), Color(0.15, 0.3, 0.13))
				continue
			var im: Image = Sprites._image_of(Sprites.frames(row[c])[0])
			img.blend_rect(im, Rect2i(0, 0, mini(im.get_width(), 18), 16), Vector2i(c * 18 + 1, r * 18 + 2))
	img.resize(img.get_width() * 6, img.get_height() * 6, Image.INTERPOLATE_NEAREST)
	img.save_png(out)


func _one(out: String, kind: String) -> void:
	var sets := [_looks(kind, kind, true), _looks(kind, "%s_%s" % [kind, Sprites.SKINS[kind].keys()[0]], true)]
	var tall := 2
	for set in sets:
		for n in set:
			tall = maxi(tall, 2 + POSES.filter(func(p): return Sprites.pose(n, p) != null).size())
	var cols: int = sets[0].size()
	var img := Image.create(28 * cols, (18 * tall + 6) * 2, false, Image.FORMAT_RGBA8)
	img.fill(BG)
	for s in 2:
		for c in cols:
			var n: String = sets[s][c]
			var texes: Array = Sprites.frames(n).duplicate()
			for p in POSES:
				var t = Sprites.pose(n, p)
				if t != null:
					texes.append(t)
			for f in texes.size():
				var im: Image = Sprites._image_of(texes[f])
				img.blend_rect(im, Rect2i(0, 0, mini(im.get_width(), 27), 16), Vector2i(c * 28 + 1, s * (18 * tall + 6) + f * 18 + 1))
	img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	img.save_png(out)
