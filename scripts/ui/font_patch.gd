extends RefCounted
## Rewrites which characters a TrueType font says it has (its character map, "cmap"), in
## memory, so one font can draw a line's letters and another its digits: the game's font,
## Pixelify Sans, draws a "5" like an "S" and, small (a phone), a "3" like an "8" ("25g"
## read "28g", "+30%" "+80%"); Silkscreen's digits stay clear at any size. Godot draws a
## character a font doesn't have with the font's fallback, character by character.
## Only the map changes: the glyphs, metrics and variations are the font's own, and no
## changed font file is written anywhere.


## A copy of font `src` (its bytes, as FontFile.data) that maps only the characters
## `keep` says to keep (keep(code) -> bool), each kept one's advance (the room it takes,
## in font units) `narrower` less. Returns an empty array if the font's map isn't one
## this reads (no format 4 Unicode table), so callers can fall back to the font as it is.
static func filtered(src: PackedByteArray, keep: Callable, narrower := 0) -> PackedByteArray:
	var tables := _tables(src)
	if not tables.has("cmap"):
		return PackedByteArray()
	var map := _read_cmap(src, tables["cmap"][0])
	if map.is_empty():
		return PackedByteArray()
	var kept := {}
	for code in map:
		if keep.call(code):
			kept[code] = map[code]
	var out := _with_table(src, "cmap", _cmap(kept))
	if narrower != 0 and tables.has("hmtx") and tables.has("hhea"):
		var metrics := _u16(src, tables["hhea"][0] + 34)   # (glyphs with an advance of their own)
		var hmtx: int = tables["hmtx"][0]
		for code in kept:
			var g: int = kept[code]
			if g < metrics:
				var at := hmtx + 4 * g
				var adv := maxi(0, _u16(out, at) - narrower)
				out[at] = (adv >> 8) & 0xFF
				out[at + 1] = adv & 0xFF
	return out


## A copy of font `src` whose line is `ascent` above the baseline and `descent` below it
## (font units; descent negative), as the line of the font it stands in for: a fallback's
## taller line made every line with a digit in it taller (Silkscreen's 1030/-250 under
## Pixelify's 920/-280: 14 tall at size 10, not 12, and a phone's three lines of a troop's
## info no longer fitted at that size).
static func with_line(src: PackedByteArray, ascent: int, descent: int) -> PackedByteArray:
	var tables := _tables(src)
	var out := src.duplicate()
	if tables.has("hhea"):
		var h: int = tables["hhea"][0]
		_set16(out, h + 4, ascent)
		_set16(out, h + 6, descent)
		_set16(out, h + 8, 0)   # (line gap)
	if tables.has("OS/2"):
		var o: int = tables["OS/2"][0]
		_set16(out, o + 68, ascent)    # sTypoAscender
		_set16(out, o + 70, descent)   # sTypoDescender
		_set16(out, o + 72, 0)         # sTypoLineGap
		_set16(out, o + 74, ascent)    # usWinAscent
		_set16(out, o + 76, -descent)  # usWinDescent
	return out


## The line font `src` has: [ascent, descent] (hhea, font units).
static func line_of(src: PackedByteArray) -> Array:
	var tables := _tables(src)
	if not tables.has("hhea"):
		return []
	var h: int = tables["hhea"][0]
	return [_s16(src, h + 4), _s16(src, h + 6)]


## Every table's [offset, length], by tag.
static func _tables(d: PackedByteArray) -> Dictionary:
	var out := {}
	var n := _u16(d, 4)
	for i in n:
		var at := 12 + 16 * i
		out[d.slice(at, at + 4).get_string_from_ascii()] = [_u32(d, at + 8), _u32(d, at + 12)]
	return out


## The format 4 (Unicode, the Basic Multilingual Plane) subtable as code -> glyph.
static func _read_cmap(d: PackedByteArray, o: int) -> Dictionary:
	var map := {}
	for i in _u16(d, o + 2):
		var rec := o + 4 + 8 * i
		var platform := _u16(d, rec)
		var encoding := _u16(d, rec + 2)
		var s := o + _u32(d, rec + 4)
		if _u16(d, s) != 4 or not ((platform == 3 and encoding == 1) or platform == 0):
			continue
		var segs := _u16(d, s + 6) / 2
		var ends := s + 14
		var starts := ends + 2 * segs + 2
		var deltas := starts + 2 * segs
		var ranges := deltas + 2 * segs
		for k in segs:
			var first := _u16(d, starts + 2 * k)
			var last := _u16(d, ends + 2 * k)
			var delta := _u16(d, deltas + 2 * k)
			var ro := _u16(d, ranges + 2 * k)
			for code in range(first, last + 1):
				if code == 0xFFFF:
					continue
				var g := 0
				if ro == 0:
					g = (code + delta) & 0xFFFF
				else:
					g = _u16(d, ranges + 2 * k + ro + 2 * (code - first))
					if g != 0:
						g = (g + delta) & 0xFFFF
				if g != 0:
					map[code] = g
		return map
	return map


## A cmap table holding one format 4 subtable for `map`, listed for Unicode (0, 3) and
## Windows Unicode (3, 1). Runs of codes whose glyphs run on too share a segment.
static func _cmap(map: Dictionary) -> PackedByteArray:
	var codes := map.keys()
	codes.sort()
	var segs := []   # [first, last, delta]
	for code in codes:
		var g: int = map[code]
		if not segs.is_empty():
			var last: Array = segs[-1]
			if code == last[1] + 1 and ((code + last[2]) & 0xFFFF) == g:
				last[1] = code
				continue
		segs.append([code, code, (g - code) & 0xFFFF])
	segs.append([0xFFFF, 0xFFFF, 1])   # (the map's required last segment)
	var n := segs.size()
	var sub := PackedByteArray()
	var search := 1
	var sel := 0
	while search * 2 <= n:
		search *= 2
		sel += 1
	for v in [4, 16 + 8 * n, 0, 2 * n, 2 * search, sel, 2 * n - 2 * search]:
		_put16(sub, v)
	for s in segs:
		_put16(sub, s[1])
	_put16(sub, 0)
	for s in segs:
		_put16(sub, s[0])
	for s in segs:
		_put16(sub, s[2])
	for s in segs:
		_put16(sub, 0)
	var out := PackedByteArray()
	for v in [0, 2, 0, 3]:
		_put16(out, v)
	_put32(out, 20)
	for v in [3, 1]:
		_put16(out, v)
	_put32(out, 20)
	out.append_array(sub)
	return out


## `d` with table `tag` replaced by `table` (added at the end, the directory pointed at it).
static func _with_table(d: PackedByteArray, tag: String, table: PackedByteArray) -> PackedByteArray:
	var out := d.duplicate()
	while out.size() % 4 != 0:
		out.append(0)
	var at := out.size()
	out.append_array(table)
	while out.size() % 4 != 0:
		out.append(0)
	for i in _u16(d, 4):
		var rec := 12 + 16 * i
		if d.slice(rec, rec + 4).get_string_from_ascii() == tag:
			out.encode_u32(rec + 4, 0)   # (checksum: not checked by the font engine)
			_set32(out, rec + 8, at)
			_set32(out, rec + 12, table.size())
	return out


static func _u16(d: PackedByteArray, at: int) -> int:
	return (d[at] << 8) | d[at + 1]


static func _s16(d: PackedByteArray, at: int) -> int:
	var v := _u16(d, at)
	return v - 0x10000 if v >= 0x8000 else v


static func _set16(d: PackedByteArray, at: int, v: int) -> void:
	d[at] = (v >> 8) & 0xFF
	d[at + 1] = v & 0xFF


static func _u32(d: PackedByteArray, at: int) -> int:
	return (d[at] << 24) | (d[at + 1] << 16) | (d[at + 2] << 8) | d[at + 3]


static func _put16(d: PackedByteArray, v: int) -> void:
	d.append((v >> 8) & 0xFF)
	d.append(v & 0xFF)


static func _put32(d: PackedByteArray, v: int) -> void:
	_put16(d, (v >> 16) & 0xFFFF)
	_put16(d, v & 0xFFFF)


static func _set32(d: PackedByteArray, at: int, v: int) -> void:
	d[at] = (v >> 24) & 0xFF
	d[at + 1] = (v >> 16) & 0xFF
	d[at + 2] = (v >> 8) & 0xFF
	d[at + 3] = v & 0xFF
