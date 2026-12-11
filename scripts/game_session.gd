extends "res://scripts/interface.gd"
## Minimal contract shared by all lobby-launched games.
## Keeping this layer free of avatar/model dependencies lets model-free game
## variants (such as the SDF prototype) enter through the same lobby flow.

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
