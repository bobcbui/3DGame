extends "res://scripts/game_lobby.gd"

const Collection := preload("res://scripts/cosmetic_collection.gd")

func recover_rewards(profile_path: String) -> Array[String]:
	var record := ConfigFile.new()
	if record.load(profile_path.get_basename() + ".runner.cfg") != OK: return []
	var score: Variant = record.get_value("record", "score", 0)
	if not score is int or score < Collection.RUN_BRONZE: return []
	if score >= Collection.RUN_GOLD: return ["jogger", "amber_shoes", "weapon_skin_runner"]
	return ["jogger"]
