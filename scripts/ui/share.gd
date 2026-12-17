extends RefCounted
## A battle's result as a few lines to send to friends: a Daily Siege's (the same siege for
## everyone that day, so the scores compare), a challenge's, or how many waves a Classic or
## Battle Modes run held; and sending them: by a phone's own sharing, or the clipboard.

const CH = preload("res://scripts/mission/challenges.gd")
const URL := "https://koaladontkare.itch.io/hold-the-line"


## The lines for a scored challenge `def`: its day and rule, the waves held out of all of
## them (a square each), the score, and where to play.
static func text(def: Dictionary, held: int, won: bool, score: int, medal: int) -> String:
	return "Hold the Line: Daily Siege %s\nRule: %s\n%s\nScore %d\n%s" % [def["daily"], def["rule"], _waves(def, held, won, medal), score, URL]


## The lines for a challenge that isn't scored: the waves held, the medal, how long a win took.
static func challenge_text(def: Dictionary, held: int, won: bool, seconds: float, medal: int) -> String:
	return "Hold the Line: %s\n%s%s\n%s" % [def["name"], _waves(def, held, won, medal), " in %d:%02d" % [int(seconds) / 60, int(seconds) % 60] if won else "", URL]


## A square for each wave of a battle with a last one, and how it ended in words.
static func _waves(def: Dictionary, held: int, won: bool, medal: int) -> String:
	var waves := int(def["waves"])
	held = clampi(held, 0, waves)
	var squares := "🟩".repeat(held)
	if not won and held < waves:
		squares += "🟥" + "⬛".repeat(waves - held - 1)
	var end := "Held all %d waves" % waves if won else "Fell after %d of %d waves" % [held, waves]
	return "%s\n%s" % [squares, end + (" (%s)" % CH.MEDALS[medal] if medal > 0 else "")]


## The lines for a run that goes on until it's lost (Classic, the Battle Modes): where it was
## fought and how hard, the waves held, and whether that's the player's best.
static func run_text(name: String, difficulty: String, held: int, best: bool) -> String:
	return "Hold the Line: %s (%s)\nI held %d wave%s%s\nCan you hold longer?\n%s" % [name, difficulty, held, "" if held == 1 else "s", ", my best yet!" if best else ".", URL]


## Sends `t`: with `native`, through the phone's own sharing where the browser has it (and
## allows it: an embedded page may not be), else onto the clipboard. `done` is called with
## how it went: "shared", "copied", "box" (a browser that refuses the clipboard too, as an
## embedded page's often does, without Godot's own call saying so: a box opens over the page
## with the text selected, to copy by hand) or "" (the player thought better of it).
static func send(t: String, native: bool, done: Callable) -> void:
	if not OS.has_feature("web"):
		DisplayServer.clipboard_set(t)
		done.call("copied")
		return
	_reply = JavaScriptBridge.create_callback(func(args: Array): done.call(str(args[0])))
	var window = JavaScriptBridge.get_interface("window")
	window.holdTheLineCopied = _reply
	JavaScriptBridge.eval(JS % [JSON.stringify(t), "true" if native else "false"], true)


static var _reply = null   # (kept: a callback nothing holds is freed before it's called)

const JS := """
(function (text, native) {
	var byCommand = function (box) {
		box.focus(); box.select(); box.setSelectionRange(0, text.length);
		try { return document.execCommand('copy'); } catch (e) { return false; }
	};
	var byHand = function () {
		var back = document.createElement('div');
		back.style.cssText = 'position:fixed;inset:0;z-index:9999;background:rgba(0,0,0,.7);display:flex;align-items:center;justify-content:center';
		var card = document.createElement('div');
		card.style.cssText = 'background:#33251a;color:#eee;padding:16px;width:min(88vw,360px);font:16px sans-serif;box-sizing:border-box';
		var box = document.createElement('textarea');
		box.readOnly = true; box.value = text; box.rows = 7;
		box.style.cssText = 'width:100%%;font:16px sans-serif;box-sizing:border-box;user-select:text;-webkit-user-select:text';
		var copy = document.createElement('button'), close = document.createElement('button');
		copy.textContent = 'Copy'; close.textContent = 'Close';
		[copy, close].forEach(function (b) { b.style.cssText = 'font:16px sans-serif;padding:10px 18px;margin:10px 10px 0 0'; });
		copy.onclick = function () {
			if (byCommand(box)) { back.remove(); window.holdTheLineCopied('copied'); }
			else { copy.textContent = 'Select the text and copy it'; }
		};
		close.onclick = function () { back.remove(); };
		['keydown', 'keyup', 'mousedown', 'mouseup', 'touchstart', 'touchend', 'pointerdown', 'pointerup'].forEach(function (n) {
			back.addEventListener(n, function (e) { e.stopPropagation(); });
		});
		card.append(box, copy, close); back.append(card); document.body.append(back);
		box.focus(); box.select();
	};
	var fallback = function () {
		var box = document.createElement('textarea');
		box.value = text; box.style.cssText = 'position:fixed;top:0;opacity:0';
		document.body.append(box);
		var ok = byCommand(box);
		box.remove();
		var canvas = document.querySelector('canvas');
		if (canvas) { canvas.focus(); }
		if (ok) { window.holdTheLineCopied('copied'); } else { window.holdTheLineCopied('box'); byHand(); }
	};
	var copyIt = function () {
		if (navigator.clipboard && navigator.clipboard.writeText) {
			navigator.clipboard.writeText(text).then(function () { window.holdTheLineCopied('copied'); }, fallback);
		} else { fallback(); }
	};
	if (native && navigator.share) {
		navigator.share({ text: text }).then(function () { window.holdTheLineCopied('shared'); }, function (e) {
			if (e && e.name === 'AbortError') { window.holdTheLineCopied(''); } else { copyIt(); }
		});
	} else { copyIt(); }
})(%s, %s);
"""
