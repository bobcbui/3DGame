extends "res://scripts/interface.gd"
## Minimal contract shared by all lobby-launched games.
## Each game chooses its own scene and character dependencies.

signal cosmetic_earned(id: String)
signal exit_requested
signal initial_content_ready

const LoadingScreen := preload("res://scripts/game_loading_screen.gd")

var profile_path := "user://character.json"
var exit_text := "返回大厅"
var character_data: Dictionary
var loading_screen: LoadingScreen
var initial_content_built := false

func reveal_loaded_world() -> void:
	pass
