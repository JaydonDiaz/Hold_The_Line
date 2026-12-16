extends RefCounted
## A Daily Siege's result as a few lines to paste anywhere (the same siege for everyone that
## day, so the scores compare), and getting them onto the clipboard, in a browser too.

const CH = preload("res://scripts/mission/challenges.gd")
const URL := "https://koaladontkare.itch.io/hold-the-line"


## The lines for a scored challenge `def`: its day and rule, the waves held out of all of
## them (a square each), the score, and where to play.
static func text(def: Dictionary, held: int, won: bool, score: int, medal: int) -> String:
	var waves := int(def["waves"])
	held = clampi(held, 0, waves)
	var squares := "🟩".repeat(held)
	if not won and held < waves:
		squares += "🟥" + "⬛".repeat(waves - held - 1)
	var end := "Held all %d waves" % waves if won else "Fell after %d of %d waves" % [held, waves]
	if medal > 0:
		end += " (%s)" % CH.MEDALS[medal]
	return "Hold the Line: Daily Siege %s\nRule: %s\n%s\n%s\nScore %d\n%s" % [def["daily"], def["rule"], squares, end, score, URL]


## Puts `t` on the clipboard; `done` is called with whether it's there. A browser may refuse
## (an embedded page often isn't allowed the clipboard, and Godot's own call doesn't say
## so): then a box opens over the page with the text selected, to copy by hand.
static func copy(t: String, done: Callable) -> void:
	if not OS.has_feature("web"):
		DisplayServer.clipboard_set(t)
		done.call(true)
		return
	_reply = JavaScriptBridge.create_callback(func(args: Array): done.call(bool(args[0])))
	var window = JavaScriptBridge.get_interface("window")
	window.holdTheLineCopied = _reply
	JavaScriptBridge.eval(JS % JSON.stringify(t), true)


static var _reply = null   # (kept: a callback nothing holds is freed before it's called)

const JS := """
(function (text) {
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
			if (byCommand(box)) { back.remove(); window.holdTheLineCopied(true); }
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
		if (ok) { window.holdTheLineCopied(true); } else { window.holdTheLineCopied(false); byHand(); }
	};
	if (navigator.clipboard && navigator.clipboard.writeText) {
		navigator.clipboard.writeText(text).then(function () { window.holdTheLineCopied(true); }, fallback);
	} else { fallback(); }
})(%s);
"""
