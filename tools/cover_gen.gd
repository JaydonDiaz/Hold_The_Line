extends SceneTree
## Draws the itch.io cover (630 x 500) from the game's own sprites and title lettering:
## the line of heroes before a lit beacon at sunset, the Ogre King's horde coming on,
## the beacons of the Line burning along the far hills.
## Needs a window (not --headless):
##   godot --path . -s tools/cover_gen.gd -- <out.png> [scale]
## scale 2 writes it at 1260 x 1000 (the same picture, every pixel doubled).

const W := 630
const H := 500

var vp: SubViewport
var out := ""
var frames := 0
var cover


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if not args.is_empty() else "user://cover.png"
	var k := int(args[1]) if args.size() > 1 else 1
	vp = SubViewport.new()
	vp.size = Vector2i(W * k, H * k)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(k, k))
	cover = Cover.new()
	cover.size = Vector2(W, H)
	vp.add_child(cover)
	# The tagline under the title, a Label (outlined) over the drawing.
	var tag := Label.new()
	tag.text = "No one holds the line alone"
	var ls := LabelSettings.new()
	ls.font = load("res://fonts/PixelifySans.ttf")
	ls.font_size = 26
	ls.font_color = Color(1.0, 0.9, 0.7)
	ls.outline_size = 8
	ls.outline_color = Color(0.16, 0.06, 0.14)
	ls.shadow_color = Color(0.08, 0.02, 0.1, 0.6)
	ls.shadow_offset = Vector2(0, 3)
	ls.shadow_size = 8
	tag.label_settings = ls
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(0, 108)
	tag.size = Vector2(W, 40)
	vp.add_child(tag)
	root.add_child(vp)


func _process(_d: float) -> bool:
	frames += 1
	if frames == 4:
		cover.queue_redraw()   # (again, once the title font's glyphs are made)
	if frames == 12:
		vp.get_texture().get_image().save_png(out)
		print("cover saved: ", out)
		quit()
	return false


class Cover extends Control:
	const Sprites = preload("res://scripts/art/sprites.gd")
	const OUTLINE := Color(0.1, 0.07, 0.1)
	const HORIZON := 318.0
	const GROUND := 372.0
	# The title's chunky letters (as on the title screen).
	const FONT := {
		"H": ["X...X", "X...X", "X...X", "XXXXX", "X...X", "X...X", "X...X"],
		"O": [".XXX.", "X...X", "X...X", "X...X", "X...X", "X...X", ".XXX."],
		"L": ["X....", "X....", "X....", "X....", "X....", "X....", "XXXXX"],
		"D": ["XXXX.", "X...X", "X...X", "X...X", "X...X", "X...X", "XXXX."],
		"T": ["XXXXX", "..X..", "..X..", "..X..", "..X..", "..X..", "..X.."],
		"E": ["XXXXX", "X....", "X....", "XXXX.", "X....", "X....", "XXXXX"],
		"I": ["XXX", ".X.", ".X.", ".X.", ".X.", ".X.", "XXX"],
		"N": ["X...X", "XX..X", "X.X.X", "X.X.X", "X..XX", "X...X", "X...X"],
		" ": ["..", "..", "..", "..", "..", "..", ".."],
	}
	var rng := RandomNumberGenerator.new()

	func _draw() -> void:
		rng.seed = 11
		_sky()
		_sun()
		var far := _ridge(296.0, 30.0, 3, 0.012)
		_fill_ridge(far, Color(0.46, 0.27, 0.42), Color(0.62, 0.36, 0.45))
		_far_beacons(far)
		var near := _ridge(336.0, 16.0, 3, 0.02)
		_fill_ridge(near, Color(0.25, 0.15, 0.27), Color(0.36, 0.2, 0.3))
		_ground()
		_castle()
		_horde()
		_heroes()
		_embers()
		_vignette()
		_title()

	# --- Sky and land ---------------------------------------------------------

	func _sky() -> void:
		var stops := [[0.0, Color(0.09, 0.07, 0.22)], [0.35, Color(0.3, 0.14, 0.36)], [0.62, Color(0.78, 0.32, 0.36)],
				[0.82, Color(1.0, 0.56, 0.3)], [1.0, Color(1.0, 0.8, 0.46)]]
		var y := 0
		while y < int(GROUND):
			var f := float(y) / GROUND
			var c: Color = stops[0][1]
			for i in stops.size() - 1:
				if f >= stops[i][0] and f <= stops[i + 1][0]:
					c = (stops[i][1] as Color).lerp(stops[i + 1][1], (f - stops[i][0]) / (stops[i + 1][0] - stops[i][0]))
			# Banded every 4px, a pixel-art sky.
			draw_rect(Rect2(0, y, W, 4), c)
			y += 4
		for i in 70:
			var p := Vector2(rng.randf_range(0, W), rng.randf_range(0, 150))
			var a := rng.randf_range(0.25, 0.9) * (1.0 - p.y / 160.0)
			draw_rect(Rect2(p.floor(), Vector2(2, 2) if rng.randf() < 0.2 else Vector2(1, 1)), Color(1, 0.95, 0.85, a))
		# Long thin clouds catching the light.
		for c in [[Vector2(40, 196), 150.0], [Vector2(400, 176), 190.0], [Vector2(250, 226), 120.0], [Vector2(520, 236), 110.0]]:
			var p: Vector2 = c[0]
			var w: float = c[1]
			draw_rect(Rect2(p, Vector2(w, 4)), Color(1.0, 0.62, 0.5, 0.55))
			draw_rect(Rect2(p + Vector2(14, 4), Vector2(w - 34, 3)), Color(0.62, 0.28, 0.42, 0.55))
			draw_rect(Rect2(p + Vector2(28, -3), Vector2(w * 0.4, 3)), Color(1.0, 0.78, 0.6, 0.5))

	func _sun() -> void:
		var c := Vector2(560, 262)
		for i in 6:
			draw_circle(c, 70.0 + i * 22.0, Color(1.0, 0.7, 0.4, 0.07))
		draw_circle(c, 52.0, Color(1.0, 0.82, 0.5))
		draw_circle(c, 46.0, Color(1.0, 0.92, 0.66))
		for i in 4:   # the sun's bands, sinking
			draw_rect(Rect2(c.x - 60, c.y + 8 + i * 9, 120, 2 + i), Color(1.0, 0.6, 0.36, 0.9))

	## A ridge line: one height for every 3px column.
	func _ridge(base: float, amp: float, step: int, freq: float) -> PackedFloat32Array:
		var noise := FastNoiseLite.new()
		noise.seed = rng.randi()
		noise.frequency = freq
		noise.fractal_octaves = 3
		var hs := PackedFloat32Array()
		for x in range(0, W + step, step):
			hs.append(base - absf(noise.get_noise_1d(x)) * amp * 2.0)
		return hs

	func _fill_ridge(hs: PackedFloat32Array, col: Color, rim: Color) -> void:
		for i in hs.size():
			var x := i * 3
			var y: float = floorf(hs[i])
			draw_rect(Rect2(x, y, 3, GROUND + 4 - y), col)
			draw_rect(Rect2(x, y, 3, 2), rim)

	## The chain of beacons burning on the far hills, smaller the further off.
	func _far_beacons(hs: PackedFloat32Array) -> void:
		for x in [150, 238, 330, 600]:
			var best: int = x
			for dx in range(-30, 31, 3):
				var j := clampi((x + dx) / 3, 0, hs.size() - 1)
				if hs[j] < hs[clampi(best / 3, 0, hs.size() - 1)]:
					best = x + dx
			var top := Vector2(best, hs[clampi(best / 3, 0, hs.size() - 1)])
			draw_rect(Rect2(top + Vector2(-2, -9), Vector2(4, 9)), Color(0.28, 0.16, 0.26))
			draw_circle(top + Vector2(0, -12), 13.0, Color(1.0, 0.6, 0.2, 0.18))
			draw_circle(top + Vector2(0, -12), 6.0, Color(1.0, 0.6, 0.2, 0.35))
			_flame(top + Vector2(0, -9), 4.0, 9.0)

	func _ground() -> void:
		var y := GROUND
		var bands := [Color(0.55, 0.45, 0.24), Color(0.42, 0.4, 0.2), Color(0.3, 0.33, 0.18), Color(0.22, 0.26, 0.15),
				Color(0.17, 0.2, 0.13), Color(0.13, 0.15, 0.11)]
		var i := 0
		while y < H:
			draw_rect(Rect2(0, y, W, 22), bands[mini(i, bands.size() - 1)])
			y += 22
			i += 1
		draw_rect(Rect2(0, GROUND, W, 2), Color(1.0, 0.74, 0.4, 0.8))
		# Tufts and stones, lit from the sunset ahead.
		for n in 260:
			var p := Vector2(rng.randf_range(0, W), rng.randf_range(GROUND + 4, H)).floor()
			var d := (p.y - GROUND) / (H - GROUND)
			var c := Color(0.62, 0.55, 0.28).lerp(Color(0.22, 0.28, 0.16), d)
			draw_rect(Rect2(p, Vector2(1, 3)), c)
			draw_rect(Rect2(p + Vector2(2, 1), Vector2(1, 2)), c.darkened(0.15))
		# A worn road running off toward the sun.
		var road := PackedVector2Array([Vector2(392, GROUND), Vector2(424, GROUND), Vector2(520, H), Vector2(330, H)])
		draw_colored_polygon(road, Color(0.5, 0.38, 0.24, 0.45))

	## The castle the line stands before: a curtain wall with a gatehouse, a tower at
	## each end, and the beacon keep behind, its fire lit. The ranged troops are posted
	## up the towers.
	func _castle() -> void:
		var stone := Color(0.5, 0.44, 0.46)
		var base := GROUND + 18.0
		_beacon_tower(Vector2(106, base - 20), 176.0)
		# The curtain wall.
		var wall := Rect2(0, base - 76, 300, 76)
		_masonry(wall, stone.darkened(0.08))
		_merlons(wall.position.x, wall.end.x, wall.position.y, stone.darkened(0.08))
		_wall_tower(Rect2(8, base - 138, 58, 138), stone, "frost", "cast")
		_wall_tower(Rect2(146, base - 118, 66, 118), stone, "mage", "cast", true)
		_wall_tower(Rect2(258, base - 150, 60, 150), stone, "archer", "draw")
		# Banners of the Line on the wall.
		for x in [96.0, 232.0]:
			var b := PackedVector2Array([Vector2(x - 8, wall.position.y + 8), Vector2(x + 8, wall.position.y + 8),
					Vector2(x + 8, wall.position.y + 44), Vector2(x, wall.position.y + 38), Vector2(x - 8, wall.position.y + 44)])
			draw_colored_polygon(b, Color(0.62, 0.12, 0.14))
			draw_polyline(b + PackedVector2Array([b[0]]), OUTLINE, 2.0)
			draw_rect(Rect2(x - 1, wall.position.y + 14, 3, 16), Color(1.0, 0.8, 0.3))
			draw_rect(Rect2(x - 5, wall.position.y + 18, 11, 3), Color(1.0, 0.8, 0.3))

	## Stone courses over a rectangle, outlined, shaded on its far side, warm on the near.
	func _masonry(r: Rect2, stone: Color) -> void:
		draw_rect(r.grow(3), OUTLINE)
		draw_rect(r, stone)
		var rows := int(r.size.y / 10.0)
		for i in rows:
			var y := r.position.y + 8 + i * 10
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), stone.darkened(0.32), 1.0)
			var x := r.position.x + (6.0 if i % 2 == 0 else 15.0)
			while x < r.end.x:
				draw_line(Vector2(x, y - 10), Vector2(x, y), stone.darkened(0.32), 1.0)
				x += 18.0
		draw_rect(Rect2(r.position, Vector2(6, r.size.y)), Color(1.0, 0.6, 0.3, 0.16))
		draw_rect(Rect2(r.end.x - 10, r.position.y, 10, r.size.y), Color(1.0, 0.55, 0.35, 0.22))   # sunset on the near face

	func _merlons(x0: float, x1: float, y: float, stone: Color) -> void:
		var x := x0
		while x < x1 - 4:
			var m := Rect2(x, y - 10, 10, 10)
			draw_rect(m.grow(2), OUTLINE)
			draw_rect(m, stone)
			draw_rect(Rect2(m.position, Vector2(10, 2)), stone.lightened(0.2))
			x += 18.0

	## A tower with a troop up on it: the troop drawn first, then the parapet in front of
	## its legs, so it stands behind the battlements. A gatehouse has the gate.
	func _wall_tower(r: Rect2, stone: Color, kind: String, pose: String, gate := false) -> void:
		_masonry(r, stone)
		draw_rect(Rect2(r.position.x - 4, r.position.y - 3, r.size.x + 8, 6), OUTLINE)   # the corbel ledge
		draw_rect(Rect2(r.position.x - 3, r.position.y - 2, r.size.x + 6, 4), stone.darkened(0.25))
		var top := r.position.y
		_figure(kind, Vector2(r.get_center().x, top - 6), 3.1, false, Color(1.04, 0.96, 0.9), pose, 0.01)
		var par := Rect2(r.position.x - 3, top - 18, r.size.x + 6, 16)
		_masonry(par, stone)
		_merlons(par.position.x, par.end.x, par.position.y, stone)
		# An arrow slit, and the gate.
		var cx := r.get_center().x
		draw_rect(Rect2(cx - 3, top + 20, 6, 20), OUTLINE)
		draw_rect(Rect2(cx - 1, top + 23, 2, 14), Color(1.0, 0.75, 0.35, 0.8))
		if gate:
			var g := Rect2(cx - 20, r.end.y - 52, 40, 52)
			draw_rect(g.grow(3), OUTLINE)
			draw_rect(g, Color(0.32, 0.2, 0.12))
			draw_circle(Vector2(cx, g.position.y), 20.0, Color(0.32, 0.2, 0.12))
			for i in 5:
				draw_line(Vector2(g.position.x + 4 + i * 8, g.position.y - 10), Vector2(g.position.x + 4 + i * 8, g.end.y), Color(0.15, 0.1, 0.08), 2.0)
			for j in 4:
				draw_line(Vector2(g.position.x, g.position.y + j * 13), Vector2(g.end.x, g.position.y + j * 13), Color(0.15, 0.1, 0.08), 2.0)

	## The near beacon: a stone tower, its fire roaring.
	func _beacon_tower(foot: Vector2, tall := 150.0) -> void:
		var body := Rect2(foot.x - 26, foot.y - tall, 52, tall)
		draw_circle(body.position + Vector2(26, -40), 120.0, Color(1.0, 0.55, 0.2, 0.08))
		draw_circle(body.position + Vector2(26, -40), 70.0, Color(1.0, 0.6, 0.25, 0.12))
		draw_rect(body.grow(3), OUTLINE)
		var stone := Color(0.46, 0.4, 0.42)
		draw_rect(body, stone)
		for i in int(tall / 11.0) - 1:
			var y := body.position.y + 6 + i * 11
			draw_line(Vector2(body.position.x, y), Vector2(body.end.x, y), stone.darkened(0.35), 1.0)
			var x := body.position.x + (9.0 if i % 2 == 0 else 22.0)
			draw_line(Vector2(x, y - 11), Vector2(x, y), stone.darkened(0.35), 1.0)
			draw_line(Vector2(x + 17, y - 11), Vector2(x + 17, y), stone.darkened(0.35), 1.0)
		draw_rect(Rect2(body.end.x - 16, body.position.y, 16, body.size.y), Color(0.12, 0.05, 0.12, 0.35))   # shade
		draw_rect(Rect2(body.position.x, body.position.y, 8, body.size.y), Color(1.0, 0.6, 0.3, 0.22))       # firelit edge
		draw_rect(Rect2(foot.x - 6, foot.y - 34, 12, 34), OUTLINE)   # the door
		draw_rect(Rect2(foot.x - 4, foot.y - 30, 8, 30), Color(0.3, 0.18, 0.1))
		draw_rect(Rect2(foot.x - 5, foot.y - 100, 10, 14), OUTLINE)   # a window, lit
		draw_rect(Rect2(foot.x - 3, foot.y - 98, 6, 10), Color(1.0, 0.75, 0.35))
		# The brazier and its blaze.
		var br := Rect2(foot.x - 36, body.position.y - 12, 72, 14)
		draw_rect(br.grow(3), OUTLINE)
		draw_rect(br, Color(0.36, 0.32, 0.38))
		draw_rect(Rect2(br.position, Vector2(br.size.x, 3)), Color(0.6, 0.5, 0.5))
		var top := Vector2(foot.x, br.position.y)
		draw_circle(top + Vector2(0, -24), 46.0, Color(1.0, 0.7, 0.3, 0.25))
		_flame(top, 30.0, 64.0)
		# A long banner of the Line down its front.
		var b := PackedVector2Array([Vector2(foot.x - 12, body.position.y + 14), Vector2(foot.x + 12, body.position.y + 14),
				Vector2(foot.x + 12, body.position.y + 66), Vector2(foot.x, body.position.y + 58), Vector2(foot.x - 12, body.position.y + 66)])
		draw_colored_polygon(b, Color(0.62, 0.12, 0.14))
		draw_polyline(b + PackedVector2Array([b[0]]), OUTLINE, 2.0)
		draw_rect(Rect2(foot.x - 2, body.position.y + 24, 4, 22), Color(1.0, 0.8, 0.3))
		draw_rect(Rect2(foot.x - 8, body.position.y + 30, 16, 4), Color(1.0, 0.8, 0.3))

	## A layered flame (red, orange, gold) from base `at`.
	func _flame(at: Vector2, w: float, h: float) -> void:
		var layers := [[1.0, Color(0.88, 0.22, 0.08)], [0.72, Color(1.0, 0.55, 0.14)], [0.45, Color(1.0, 0.92, 0.55)]]
		for l in layers:
			var f: float = l[0]
			var col: Color = l[1]
			var tongues := 3
			for t in tongues:
				var off := (t - 1) * w * 0.45 * f
				var hh := h * f * (1.0 if t == 1 else 0.7)
				draw_colored_polygon(PackedVector2Array([at + Vector2(off - w * 0.55 * f, 0), at + Vector2(off + w * 0.55 * f, 0),
						at + Vector2(off + (t - 1) * 3.0, -hh)]), col)
			draw_rect(Rect2(at + Vector2(-w * f, -4 * f), Vector2(w * 2 * f, 4 * f)), col)

	# --- Figures ----------------------------------------------------------------

	## A sprite standing at `foot`, `s` times its size, facing left or right, tinted.
	func _figure(sprite: String, foot: Vector2, s: float, left: bool, tint := Color(1, 1, 1), pose := "", lift := 0.0) -> void:
		var tex: Texture2D = null
		if pose != "":
			tex = Sprites.pose(sprite, pose)
		if tex == null:
			tex = Sprites.frames(sprite)[0]
		var sz := tex.get_size() * s
		if lift <= 0.0:
			draw_set_transform(foot + Vector2(0, 1), 0, Vector2(1, 0.32))
			draw_circle(Vector2.ZERO, sz.x * 0.38, Color(0, 0, 0, 0.3))
		draw_set_transform((foot + Vector2(0, -sz.y / 2.0 - lift)).round(), 0, Vector2(-1.0 if left else 1.0, 1))
		draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false, tint)
		draw_set_transform(Vector2.ZERO)

	func _horde() -> void:
		var back := Color(0.62, 0.44, 0.52)   # far off, in the sun's glare
		var mid := Color(0.8, 0.6, 0.62)
		var front := Color(0.95, 0.8, 0.76)
		# The Ogre King at the back, arm raised, his banners about him.
		for x in [500.0, 616.0]:
			draw_rect(Rect2(x, GROUND - 120, 3, 122), Color(0.22, 0.12, 0.16))
			draw_colored_polygon(PackedVector2Array([Vector2(x + 3, GROUND - 120), Vector2(x + 30, GROUND - 114), Vector2(x + 22, GROUND - 104),
					Vector2(x + 30, GROUND - 94), Vector2(x + 3, GROUND - 98)]), Color(0.36, 0.1, 0.12))
		_figure("ogre_king", Vector2(560, GROUND + 20), 6.4, true, Color(0.5, 0.32, 0.42), "raise")
		var ranks := [
			[GROUND + 14, 2.6, back, ["goblin", "orc", "goblin", "shieldbearer", "goblin", "orc"], 452.0, 30.0],
			[GROUND + 30, 3.0, mid, ["orc", "goblin", "troll", "goblin", "shieldbearer"], 456.0, 38.0],
			[GROUND + 56, 3.3, front, ["wolf", "goblin", "orc", "warlord", "troll"], 448.0, 44.0],
			[GROUND + 86, 3.6, front, ["wolf", "orc", "goblin", "shieldbearer", "sapper"], 440.0, 48.0],
		]
		for r in ranks:
			var y: float = r[0]
			var s: float = r[1]
			var kinds: Array = r[3]
			for i in kinds.size():
				var k: String = kinds[i]
				var x: float = r[4] + i * r[5] + rng.randf_range(-6, 6)
				var big := {"troll": 1.25, "warlord": 1.3}
				# Weapons up, teeth bared: about to charge.
				var pose := "raise" if k in ["orc", "troll"] else ("strike" if k in ["wolf", "warlord", "goblin"] and rng.randf() < 0.6 else "")
				_dust(Vector2(x + 14, y + 2), s)
				_figure(k, Vector2(x, y + rng.randf_range(-3, 3)), s * float(big.get(k, 1.0)), true, r[2], pose)
		# Wings over the field.
		_figure("wyvern", Vector2(520, 214), 3.4, true, Color(0.72, 0.5, 0.6), "", 1.0)
		for p in [Vector2(430, 252), Vector2(600, 270), Vector2(468, 206), Vector2(580, 168)]:
			_figure("bat", p, 2.4, true, Color(0.55, 0.38, 0.5), "", 1.0)

	## Every troop kind once, in its base look (no upgrades).
	## A kick of dust behind a foe's feet as the horde comes on.
	func _dust(at: Vector2, s: float) -> void:
		for i in 3:
			draw_circle(at + Vector2(i * 5.0 * s / 3.0, -i * 2.0), (3.0 + i * 1.5) * s / 3.0, Color(0.78, 0.6, 0.45, 0.22 - i * 0.05))

	## Every troop kind once, in its base look: the ranged up on the castle's towers
	## (see _castle), the rest on the field before it, ready.
	func _heroes() -> void:
		var lit := Color(1.04, 0.96, 0.9)
		_figure("healer", Vector2(150, GROUND + 44), 3.4, false, lit, "cast")
		_figure("bard", Vector2(214, GROUND + 42), 3.4, false, lit, "strum")
		_figure("assassin", Vector2(96, GROUND + 90), 4.0, false, lit, "twirl")
		_figure("alchemist", Vector2(158, GROUND + 94), 4.0, false, lit, "catch")
		_figure("swordsman", Vector2(224, GROUND + 100), 4.6, false, lit, "swing")
		_figure("pikeman", Vector2(290, GROUND + 94), 4.2, false, lit)
		_figure("martial", Vector2(352, GROUND + 92), 4.2, false, lit, "stance")

	## Arrows, a fire bolt and frost shards flying over to the horde.
	func _shots() -> void:
		for a in [[Vector2(250, 330), Vector2(330, 300)], [Vector2(296, 300), Vector2(372, 276)], [Vector2(352, 286), Vector2(430, 270)]]:
			var p: Vector2 = a[0]
			var q: Vector2 = a[1]
			draw_line(p, q, Color(0.95, 0.9, 0.72), 2.0)
			draw_line(q, q + (q - p).normalized() * -6.0 + Vector2(0, -3), Color(0.95, 0.9, 0.72), 2.0)
		var bolt := Vector2(420, 324)
		for i in 5:
			draw_circle(bolt - Vector2(i * 9, -i * 2), 9.0 - i * 1.4, Color(0.78, 0.5, 1.0, 0.5 - i * 0.08))
		draw_circle(bolt, 6.0, Color(0.95, 0.85, 1.0))
		for s in [Vector2(388, 350), Vector2(404, 340)]:
			draw_colored_polygon(PackedVector2Array([s, s + Vector2(-10, -3), s + Vector2(-10, 3)]), Color(0.65, 0.92, 1.0))
		# A burst where the bolt meets the first rank.
		var hit := Vector2(452, 404)
		draw_circle(hit, 18.0, Color(1.0, 0.7, 0.3, 0.35))
		for i in 8:
			var d := Vector2.from_angle(i * TAU / 8.0) * 16.0
			draw_rect(Rect2(hit + d, Vector2(3, 3)), Color(1.0, 0.9, 0.55))

	func _embers() -> void:
		for i in 46:
			var p := Vector2(rng.randf_range(0, W), rng.randf_range(140, 470)).floor()
			draw_rect(Rect2(p, Vector2(2, 2)), Color(1.0, rng.randf_range(0.5, 0.85), 0.3, rng.randf_range(0.35, 0.85)))

	func _vignette() -> void:
		for i in 10:
			var a := 0.035
			draw_rect(Rect2(0, 0, 10 + i * 6, H), Color(0, 0, 0.05, a))
			draw_rect(Rect2(W - 10 - i * 6, 0, 10 + i * 6, H), Color(0, 0, 0.05, a))
			draw_rect(Rect2(0, H - 6 - i * 4, W, 6 + i * 4), Color(0, 0, 0.05, a))

	# --- Words ------------------------------------------------------------------

	func _title() -> void:
		var title := "HOLD THE LINE"
		var px := 6.0
		var pixels := []
		var col := 0
		for ch in title:
			var glyph: Array = FONT[ch]
			for r in glyph.size():
				for c in (glyph[r] as String).length():
					if glyph[r][c] == "X":
						pixels.append(Vector2i(col + c, r))
			col += (glyph[0] as String).length() + 1
		var width := (col - 1) * px
		var left := roundf((W - width) / 2.0)
		var top := 34.0
		var rib := Rect2(left - 28, top - 15, width + 56, 7 * px + 30)
		for side in [-1, 1]:
			var x: float = rib.position.x if side < 0 else rib.end.x
			var tail := PackedVector2Array([Vector2(x - side * 6, rib.position.y + 12), Vector2(x + side * 40, rib.position.y + 12),
					Vector2(x + side * 26, rib.position.y + rib.size.y / 2.0 + 6), Vector2(x + side * 40, rib.end.y + 12), Vector2(x - side * 6, rib.end.y + 12)])
			draw_colored_polygon(tail, OUTLINE)
			var inner := PackedVector2Array()
			for q in tail:
				inner.append(q + (Vector2(x + side * 18, rib.position.y + rib.size.y / 2.0 + 12) - q) * 0.14)
			draw_colored_polygon(inner, Color(0.5, 0.08, 0.1))
		draw_rect(rib.grow(3), OUTLINE)
		draw_rect(rib, Color(0.68, 0.14, 0.14))
		draw_rect(Rect2(rib.position, Vector2(rib.size.x, 5)), Color(0.82, 0.25, 0.22))
		draw_rect(Rect2(rib.position + Vector2(0, rib.size.y - 5), Vector2(rib.size.x, 5)), Color(0.5, 0.08, 0.1))
		draw_line(rib.position + Vector2(0, 9), Vector2(rib.end.x, rib.position.y + 9), Color(1.0, 0.8, 0.3, 0.7), 2.0)
		draw_line(Vector2(rib.position.x, rib.end.y - 9), rib.end - Vector2(0, 9), Color(1.0, 0.8, 0.3, 0.7), 2.0)
		var lit := {}
		for p in pixels:
			lit[p] = true
		for p in pixels:
			draw_rect(Rect2(left + p.x * px - 3, top + p.y * px + 3, px + 6, px + 6), Color(0.2, 0.05, 0.05, 0.6))
		for p in pixels:
			draw_rect(Rect2(left + p.x * px - 3, top + p.y * px - 3, px + 6, px + 6), Color(0.22, 0.1, 0.04))
		var shades := [Color(1.0, 0.95, 0.62), Color(1.0, 0.88, 0.42), Color(1.0, 0.8, 0.28), Color(0.98, 0.72, 0.2),
				Color(0.94, 0.62, 0.16), Color(0.86, 0.5, 0.12), Color(0.74, 0.4, 0.1)]
		for p in pixels:
			var r := Rect2(left + p.x * px, top + p.y * px, px, px)
			draw_rect(r, shades[p.y])
			if not lit.has(Vector2i(p.x, p.y - 1)):
				draw_rect(Rect2(r.position, Vector2(px, 2)), Color(1, 1, 0.9))
