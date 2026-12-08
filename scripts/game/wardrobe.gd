extends RefCounted
## The Wardrobe: which costume each troop wears, its own outfits ("Default") or a skin
## (Sprites.SKINS), in every mode. The player's choice, kept in user://settings.cfg beside
## the volumes; never in a campaign save, so no save changes with it.

const Sprites = preload("res://scripts/art/sprites.gd")
const SECTION := "wardrobe"

static var path := "user://settings.cfg"   # ("" keeps a choice only for this run)


## Whether this run is the game itself (a test runs its own SceneTree script, and its
## troops wear their own outfits unless it says otherwise).
static func for_player() -> bool:
	var tree = Engine.get_main_loop()
	return tree != null and tree.get_script() == null


## The saved choices, put on (a skin that no longer exists is ignored).
static func load_choice() -> void:
	Sprites.skin.clear()
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK:
		return
	for kind in Sprites.SKINS:
		var sk := str(cfg.get_value(SECTION, kind, ""))
		if (Sprites.SKINS[kind] as Dictionary).has(sk):
			Sprites.skin[kind] = sk


## Dresses `kind` in skin `sk` ("" for its own outfits) and saves the choice.
static func choose(kind: String, sk: String) -> void:
	if sk == "" or not (Sprites.SKINS.get(kind, {}) as Dictionary).has(sk):
		Sprites.skin.erase(kind)
	else:
		Sprites.skin[kind] = sk
	if path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(path)   # (keeps the volumes)
	cfg.set_value(SECTION, kind, Sprites.skin.get(kind, ""))
	cfg.save(path)


## The skin `kind` wears, or "" for its own outfits.
static func wearing(kind: String) -> String:
	return Sprites.skin.get(kind, "")
