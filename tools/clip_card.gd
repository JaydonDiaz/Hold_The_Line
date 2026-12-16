extends SceneTree
## The frame round a vertical clip (1080 x 1920, clear in the middle where the battle goes):
## a caption above, the game's name and where to play it below. Needs a window:
##   godot --path . -s tools/clip_card.gd -- <out.png> "<caption>" "<where to play>"
## Used by tools/make_clips.sh.

const TOP := 270       # the battle's top edge in the clip
const FIELD := 1296    # ...and its height

var vp: SubViewport
var out := ""
var frames := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	vp = SubViewport.new()
	vp.size = Vector2i(1080, 1920)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for r in [Rect2(0, 0, 1080, TOP), Rect2(0, TOP + FIELD, 1080, 1920 - TOP - FIELD)]:
		var c := ColorRect.new()
		c.color = Color(0.13, 0.09, 0.07)
		c.position = r.position
		c.size = r.size
		vp.add_child(c)
	for y in [TOP - 8, TOP + FIELD]:
		var line := ColorRect.new()
		line.color = Color(0.62, 0.45, 0.22)
		line.position = Vector2(0, y)
		line.size = Vector2(1080, 8)
		vp.add_child(line)
	_text(args[1], Rect2(40, 70, 1000, TOP - 90), 62, Color(1, 0.93, 0.78))
	_text("HOLD THE LINE", Rect2(0, TOP + FIELD + 20, 1080, 130), 112, Color(1, 0.8, 0.28))
	_text(args[2], Rect2(40, TOP + FIELD + 146, 1000, 60), 42, Color(1, 0.93, 0.78))


func _text(t: String, r: Rect2, size: int, color: Color) -> void:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = load("res://fonts/PixelifySans.ttf")
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = 14
	ls.outline_color = Color(0.1, 0.04, 0.03)
	l.label_settings = ls
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = r.position
	l.size = r.size
	vp.add_child(l)


func _process(_d: float) -> bool:
	frames += 1
	if frames < 8:
		return false
	vp.get_texture().get_image().save_png(out)
	return true
