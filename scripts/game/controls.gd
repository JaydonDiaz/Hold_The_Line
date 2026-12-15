extends RefCounted
## How the player is playing: "mouse" (a mouse and keyboard), "touch" (a touchscreen) or "pad"
## (a game controller). Text that tells the player what to press asks here (`say`), so the
## story's "Click or Space to continue", the tutorial's "(or press 1)" and an order's "(Esc:
## cancel)" read right on every one: taps and no keys on a phone, buttons on a controller.
##
## The scheme starts as the device suggests (setup.gd: a phone is touch) and follows what's
## actually used after that (`notice`, from main.gd's input): a controller's button makes it
## "pad", a touch "touch", the mouse or a key "mouse" again.

static var scheme := "mouse"

## Mouse-and-keys words -> a touchscreen's. In order: longer phrases first.
const TOUCH := [
	["Click or Space to continue  ·  Esc to skip", "Tap to continue"],
	["Click to begin", "Tap to begin"],
	["(Esc: cancel)", "(tap elsewhere to cancel)"],
	[" Press Escape to cancel what you're placing.", " Tap a troop's button again to stop placing it."],
	["right-click to send it somewhere", "tap the ground to send it somewhere"],
	["Right-click to move them together", "Tap the ground to move them together"],
	["select it and right-click where it should go", "select it and tap where it should go"],
	["select her and right-click the Tower", "select her and tap the Tower"],
	[" Hover over any unit to see what it does.", " Touch any unit to see what it does."],
	["Hover it to read what it does", "Touch it to read what it does"],
	["Hover", "Touch"], ["hover", "touch"],
	["right-click", "tap"], ["Right-click", "Tap"],
	["clicking", "tapping"], ["Press Start Wave", "Tap Start Wave"], ["press Next", "tap Next"],
	["Click", "Tap"], ["click", "tap"],
	["  ·  Esc to skip", ""],
]

## Mouse-and-keys words -> a controller's (A: on, B: back/skip, Start: the menu).
const PAD := [
	["Click or Space to continue  ·  Esc to skip", "A to continue  ·  B to skip"],
	["Click to begin", "Press A to begin"],
	["(Esc: cancel)", "(B: cancel)"],
	[" Press Escape to cancel what you're placing.", " B cancels what you're placing."],
	["Esc to skip", "B to skip"],
	["right-click where", "press X where"], ["right-click", "press X on"], ["Right-click", "Press X on"],
	["clicking", "pressing A on"], ["click where", "press A where"],
	["Click", "Press A on"], ["click", "press A on"],
	["Hover over", "Point at"], ["hover over", "point at"], ["Hover", "Point at"], ["hover", "point at"],
]

static var _keys_re: RegEx = null


static func touch() -> bool:
	return scheme == "touch"


static func pad() -> bool:
	return scheme == "pad"


## Text in the words of the scheme in use (unchanged with a mouse and keys).
static func say(t: String) -> String:
	match scheme:
		"touch":
			for pair in TOUCH:
				t = t.replace(pair[0], pair[1])
			return strip_keys(t)
		"pad":
			for pair in PAD:
				t = t.replace(pair[0], pair[1])
			return strip_keys(t)
	return t


## Without keyboard shortcuts: "[S]", "(or press 1)", "(1-6)", "(or Space)", "(V)"...
static func strip_keys(t: String) -> String:
	if _keys_re == null:
		_keys_re = RegEx.create_from_string(
			"[ \\t]*\\n?[ \\t]*\\[[A-Z0-9][^\\]\\n]{0,3}\\]"            # [S], [Shift+1]
			+ "|[ \\t]*\\((?:Q/W/E/R or )?[0-9]-[0-9]\\)"               # (1-6), (Q/W/E/R or 1-4)
			+ "|[ \\t]*\\(or (?:press )?(?:[A-Z0-9]|Space|Escape)(?:, [A-Z0-9])*(?:,? or [A-Z0-9])?\\)"   # (or press 1), (or Space), (or press Q, W, E or R)
			+ "|[ \\t]*\\([A-Z]\\)(?=[ ,.;:])")                         # "Speed (F) " / "Abilities (V)"
	return _keys_re.sub(t, "", true)


## An input event seen: the scheme follows what's used.
static func notice(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		scheme = "pad"
	elif event is InputEventScreenTouch:
		scheme = "touch"
	elif (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed and not _from_touch(event)):
		scheme = "mouse"


## A mouse click the engine made up from a touch (so it doesn't flip a phone back to "mouse").
static func _from_touch(event: InputEvent) -> bool:
	return event.device == InputEvent.DEVICE_ID_EMULATION
