extends "res://scripts/exploration.gd"

const Field := preload("res://games/cultivation/fantasy_world.gd")

func _create_world() -> Node3D:
	return Field.new()
