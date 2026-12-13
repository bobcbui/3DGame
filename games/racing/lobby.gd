extends "res://scripts/game_lobby.gd"

const Inventory := preload("res://scripts/space_inventory.gd")

func recover_rewards(profile_path: String) -> Array[String]:
	var record := ConfigFile.new()
	if record.load(profile_path.get_basename() + ".racing.cfg") != OK: return []
	var seconds: Variant = record.get_value("record", "seconds", 0)
	if not (seconds is int or seconds is float) or not is_finite(seconds) or seconds <= 0: return []
	Inventory.new(profile_path).award_once("racing_finished", {Inventory.SPRINT: 1})
	return ["mint_jacket", "weapon_skin_rally"]
