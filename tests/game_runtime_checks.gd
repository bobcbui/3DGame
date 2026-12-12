extends SceneTree

const Hub := preload("res://scripts/game_hub.gd")
const Session := preload("res://scripts/game_session.gd")
const Characters := Session.Characters

func _initialize() -> void:
	# Verify the complete lobby registry without running every game's _ready.
	for entry in Hub.GAMES:
		var scene := load(entry.scene_path) as PackedScene
		assert(scene != null)
		var state := scene.get_state()
		var script: Script
		for i in state.get_node_property_count(0):
			if state.get_node_property_name(0, i) == &"script":
				script = state.get_node_property_value(0, i)
				break
		while script != null and script != Session:
			script = script.get_base_script()
		assert(script == Session, entry.scene_path)
	var first := Session.new()
	var second := Session.new()
	assert(first.models != second.models and first.characters != second.characters)
	var male := Characters.Profile.defaults("male")
	var packet := Characters.DNA.encode(male, 503)
	var appearance := first.characters.player_profile(packet, "")
	assert(appearance == male and first.characters.player_seed == 503)
	assert(second.characters.player_seed == Characters.Hybrid.DEFAULT_SEED)
	assert(first.characters.player_profile({"version": 999}, "") == Characters.Profile.defaults())
	assert(first.characters.player_seed == Characters.Hybrid.DEFAULT_SEED)
	first.free()
	second.free()
	print("GAME_RUNTIME_OK sessions=", Hub.GAMES.size())
	quit()
