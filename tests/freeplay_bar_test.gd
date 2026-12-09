extends SceneTree
## Freeplay's bar along the top: the foes' spawn buttons a page at a time, each big enough
## to tell apart, with arrows to the next and previous pages.
##   A  every foe is on exactly one page, and each button is large and square
##   B  the arrows turn the pages (wrapping round), and a page fits inside the bar
##   C  on a narrow (phone) screen the buttons stay large: fewer to a page, more pages
##   D  the Army/View/Sandbox buttons sit under the bar, not on it
## Run from the project folder:
##   Godot --headless --path . --fixed-fps 60 -s tests/freeplay_bar_test.gd
## Exits 1 if anything failed.

const Data = preload("res://scripts/data/data.gd")

var main
var fails := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if ok:
		print("ok   ", what)
	else:
		fails += 1
		print("FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(3)
	main.hud.hide_mode_select()
	main.records_path = ""
	main.setup.choose_mode("freeplay")
	await _frames(3)
	var hud = main.hud
	_pages(hud, "A/B")
	# C: a phone-narrow screen.
	var wide: float = hud.ui_w
	hud.ui_w = 390.0
	hud.freeplay_page = 0
	hud._layout_freeplay()
	check(hud._freeplay_two_rows() and hud._freeplay_per_page() >= 6,
			"C  narrow: the foes get a row of their own, %d to a page" % hud._freeplay_per_page())
	_pages(hud, "C")
	hud.army.refresh(main)
	check(hud.army.army_btn.position.y >= hud.freeplay_bar.size.y + 2.0, "C  ...and Army sits under the taller bar")
	hud.ui_w = wide
	hud._layout_freeplay()
	# D
	var army = hud.army
	army.refresh(main)
	await _frames(2)
	var bottom: float = hud.freeplay_bar.position.y + hud.freeplay_bar.size.y
	check(army.army_btn.position.y >= bottom and army.view_btn.position.y >= bottom,
			"D  Army and View sit under the bar (%.0f, bar ends %.0f)" % [army.army_btn.position.y, bottom])
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


func _per_at(hud, w: float) -> int:
	var keep: float = hud.ui_w
	hud.ui_w = w
	var n: int = hud._freeplay_per_page()
	hud.ui_w = keep
	return n


## Walks every page with the next arrow: each foe seen once, buttons big, inside the bar.
func _pages(hud, tag: String) -> void:
	var btns: Dictionary = hud.freeplay_spawn_buttons
	var pages: int = hud._freeplay_pages()
	check(pages > 1 and hud.freeplay_next.visible and hud.freeplay_prev.visible,
			"%s  more foes than fit: %d pages, with arrows" % [tag, pages])
	var seen := {}
	var big := true
	var inside := true
	var bar_w: float = hud.freeplay_bar.size.x
	for p in pages:
		check(hud.freeplay_page == p, "%s  page %d of %d showing" % [tag, p + 1, pages])
		for kind in btns:
			var b: Button = btns[kind]
			if not b.visible:
				continue
			seen[kind] = int(seen.get(kind, 0)) + 1
			big = big and b.size.x >= 40.0 and is_equal_approx(b.size.x, b.size.y)
			inside = inside and b.position.x + b.size.x <= hud.freeplay_next.position.x \
					and b.position.x >= hud.freeplay_prev.position.x + hud.freeplay_prev.size.x
		var clear_ok: bool = hud.freeplay_next.position.x + hud.freeplay_next.size.x <= hud.freeplay_clear.position.x \
				or hud.freeplay_next.position.y >= hud.freeplay_clear.position.y + hud.freeplay_clear.size.y
		inside = inside and clear_ok and hud.freeplay_next.position.x + hud.freeplay_next.size.x <= bar_w + 2.0 \
				and hud.freeplay_next.position.y + hud.freeplay_next.size.y <= hud.freeplay_bar.size.y
		hud.freeplay_next.pressed.emit()
	check(seen.size() == btns.size() and seen.values().all(func(c): return c == 1),
			"%s  every foe on exactly one page (%d of %d)" % [tag, seen.size(), btns.size()])
	check(big, "%s  each button square and at least 40 wide" % tag)
	check(inside, "%s  a page fits between the arrows, inside the bar and clear of Clear field" % tag)
	check(hud.freeplay_page == 0, "%s  the last page's next arrow wraps to the first" % tag)
	hud.freeplay_prev.pressed.emit()
	check(hud.freeplay_page == pages - 1, "%s  the first page's back arrow goes to the last" % tag)
	hud.freeplay_prev.pressed.emit()
	hud.freeplay_page = 0
	hud._layout_freeplay()
