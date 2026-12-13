extends SceneTree
## Headless regression for the shared HUD masks and the cultivation adapter.

const Glyphs := preload("res://scripts/island_hud_glyphs.gd")
const COMMON := ["map", "journal", "bag", "help", "guard", "weapon", "medicine", "party", "interact", "skills", "ferry"]
const ALIASES := {
	"quest": "journal", "chapters": "journal", "commissions": "journal",
	"inventory": "bag", "wardrobe": "bag", "controls": "help", "city_travel": "map", "": "empty",
}
const CUSTOM := ["ember_shot", "scatter_shot", "wisp_orb", "flare_burst", "astral_burst"]


func _initialize() -> void:
	create_timer(10.0, true, false, true).timeout.connect(func(): quit(1))
	_check.call_deferred()


func _check() -> void:
	var masks := {}
	var shapes := {}
	for key: String in COMMON:
		var texture := Glyphs.get_icon(key)
		assert(texture.get_size() == Vector2(56,56) and Glyphs.get_icon(key) == texture)
		var ink := Glyphs.Ink.new()
		Glyphs._draw(ink,key)
		var bytes := ink.render(false).get_data()
		assert(not shapes.has(hash(bytes)), "Duplicate HUD glyph: "+key)
		shapes[hash(bytes)] = true
		masks[key] = bytes
	for id: String in ALIASES:
		assert(Glyphs.get_icon(id) == Glyphs.get_icon(ALIASES[id]), "HUD alias changed: "+id)
	assert(not ResourceLoader.has_cached("res://games/cultivation/cultivation_data.gd"),
		"Common HUD glyphs loaded cultivation gameplay data")

	# Load the adapter only after proving that the shared HUD works in isolation.
	var legacy: Script = load("res://games/cultivation/cultivation_ui_glyphs.gd")
	for id: String in ALIASES:
		assert(legacy.get_icon(id) == Glyphs.get_icon(ALIASES[id]))
	for id: String in legacy.Data.SKILLS:
		var key := id if id in CUSTOM else str(legacy.Data.SKILLS[id].effect)
		assert(legacy.get_icon(id) == Glyphs.get_icon(key), "Skill glyph changed: "+id)
		if not masks.has(key):
			var ink := Glyphs.Ink.new()
			Glyphs._draw(ink,key)
			masks[key] = ink.render(false).get_data()
	for key: String in masks:
		var ink = legacy.Ink.new()
		legacy._draw(ink,key)
		assert(ink.render().get_data() == masks[key], "HUD raster changed: "+key)
	print("ISLAND_HUD_GLYPHS_OK masks=",masks.size()," skills=",legacy.Data.SKILLS.size())
	quit()
