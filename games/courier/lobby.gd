extends "res://scripts/game_lobby.gd"

func recover_rewards(profile_path: String) -> Array[String]:
	var record := ConfigFile.new()
	if record.load(profile_path.get_basename() + ".courier.cfg") != OK: return []
	var day: Variant = record.get_value("rider", "day", 1)
	if day is int and day > 1: return ["sand_pack", "ink_shoes"]
	return []
