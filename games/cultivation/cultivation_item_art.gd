extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const BAG_MARK_PREFIX := "RealmMark_"
const PORTRAITS: SpriteFrames = preload("res://games/cultivation/assets/journal/equipment_portraits.res")
const EMPTY_SLOT := preload("res://assets/terrace/icons/circle-off.svg")
const ITEM_ART := {
	"sword": preload("res://games/cultivation/assets/journal/sword.webp"),
	"pill": preload("res://games/cultivation/assets/journal/pill.webp"),
	"herb": preload("res://games/cultivation/assets/journal/herb.webp"),
	"crystal": preload("res://games/cultivation/assets/journal/crystal.webp"),
	"mantle": preload("res://games/cultivation/assets/journal/mantle.webp"),
	"scroll": preload("res://games/cultivation/assets/journal/scroll.webp"),
	"compass": preload("res://games/cultivation/assets/journal/compass.webp"),
	"pouch": preload("res://games/cultivation/assets/journal/pouch.webp"),
}

static func for_item(id: String) -> Texture2D:
	if id == "no_hat":
		return EMPTY_SLOT
	if PORTRAITS.has_animation(id):
		return PORTRAITS.get_frame_texture(id, 0)
	var kind := "compass"
	if Data.Equipment.WEAPONS.has(id):
		kind = "sword"
	elif id in ["sage", "dew", "herb"]:
		kind = "herb"
	elif id in ["stone", Data.Equipment.ORE] or id.begins_with(BAG_MARK_PREFIX):
		kind = "crystal"
	elif Data.MANTLES.has(id):
		kind = "mantle"
	elif Data.Equipment.CONSUMABLES.has(id):
		kind = "pouch" if "散" in str(Data.ITEMS[id][0]) else "pill"
	elif id in ["manual", "letter", "rubbing", "route_rubbing"] or Data.READING_MANUALS.has(id):
		kind = "scroll"
	return ITEM_ART[kind]
