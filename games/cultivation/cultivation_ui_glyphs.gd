extends "res://scripts/island_hud_glyphs.gd"
## Resolve cultivation skill IDs before using the shared mask and texture cache.

const Data := preload("res://games/cultivation/cultivation_data.gd")

static func get_icon(id: String) -> Texture2D:
	# These skills have individual artwork even when they share an effect.
	if Data.SKILLS.has(id) and id not in ["ember_shot", "scatter_shot", "wisp_orb", "flare_burst", "astral_burst"]:
		return super.get_icon(str(Data.SKILLS[id].effect))
	return super.get_icon(id)
