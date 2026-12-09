extends RefCounted
## Shared wearable unlocks, independent of the character's currently equipped outfit.
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const STARTER := ["field_hat", "forest_pack", "cream_knit", "denim", "cream_shoes"]
const RUN_BRONZE := 100
const RUN_GOLD := 400
const TARGET_GOLD := 10
const SOURCES := {
	"pine_water_hat": "我的空间 · 猎场战利品 / 萝莉修仙传 · 绯蓼染娘染制",
	"pine_bamboo_hat": "萝莉修仙传 · 断松岭守林人赠予",
	"herb_lilac": "萝莉修仙传 · 萝莉宗织衣阁获得",
	"herb_mugwort": "萝莉修仙传 · 萝莉宗织衣阁获得",
	"navy_cap": "巨人废墟 · 击倒首只怪物",
	"night_jacket": "巨人废墟 · 单局击倒 %d 只怪物" % TARGET_GOLD,
	"cargo": "潮汐港 · 坐进驾驶座",
	"oval_teal": "潮汐港 · 进入深水游泳",
	"jogger": "萝莉快跑 · 单局结算达到 %d 分" % RUN_BRONZE,
	"amber_shoes": "萝莉快跑 · 单局结算达到 %d 分" % RUN_GOLD,
	"mint_jacket": "速度与萝莉 · 完成比赛",
	"round_gold": "速度与萝莉 · 获得第一名",
	"berry_beanie": "保卫萝莉 · 守住第一波",
	"violet_pack": "保卫萝莉 · 守住全部波次",
	"sand_pack": "超级小妹 · 送达一单",
	"ink_shoes": "超级小妹 · 达标收工",
	"square_ink": "萝莉修仙传 · 通关秘境",
	"weapon_skin_rally": "速度与萝莉 · 完成三圈赛事",
	"weapon_skin_ruins": "巨人废墟 · 通关全部 20 关",
	"weapon_skin_runner": "萝莉快跑 · 单局达到 %d 分" % RUN_GOLD,
}

static func directory(profile_path: String) -> String:
	return profile_path.get_basename() + ".cosmetics"

static func source(id: String) -> String:
	return "初始装扮" if id in STARTER else str(SOURCES.get(id, ""))

static func owned(profile_path: String, outfit: Dictionary) -> Dictionary:
	var result := {}
	for id: String in STARTER:
		result[id] = true
	# Earlier character saves stored only the worn pieces.
	for id: String in Wardrobe.clean(outfit).values():
		result[id] = true
	if not profile_path.is_empty() and DirAccess.dir_exists_absolute(directory(profile_path)):
		for file in DirAccess.get_files_at(directory(profile_path)):
			var id := file.get_basename()
			if file.get_extension() == "owned" and SOURCES.has(id):
				result[id] = true
	return result

# Each marker represents one permanent unlock. Concurrent rewards for different
# pieces and appearance saves never overwrite one another.
static func grant(profile_path: String, id: String) -> Error:
	if profile_path.is_empty() or not SOURCES.has(id):
		return ERR_INVALID_PARAMETER
	var folder := directory(profile_path)
	var path := folder.path_join(id + ".owned")
	if FileAccess.file_exists(path):
		return ERR_ALREADY_EXISTS
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error != OK:
		return error
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.close()
	return OK

