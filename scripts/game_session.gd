extends "res://scripts/interface.gd"
## Minimal contract shared by all lobby-launched games.
## A session owns its model cache and character seed. No mutable global game state.

signal cosmetic_earned(id: String)
signal exit_requested
signal initial_content_ready

const Models := preload("res://engine/geometry/model_pipeline.gd")
const Characters := preload("res://engine/character/character_factory.gd")
const LoadingScreen := preload("res://scripts/game_loading_screen.gd")

var models := Models.new()
var characters := Characters.new()
var profile_path := "user://character.json"
var exit_text := "返回大厅"
var character_data: Dictionary
var loading_screen: LoadingScreen
var initial_content_built := false

func reveal_loaded_world() -> void:
	pass
