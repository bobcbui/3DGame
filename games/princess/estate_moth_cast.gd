extends "res://games/princess/estate_spore_cast.gd"
const Moth:=preload("res://games/princess/estate_moth_pose.gd")

func _init(visual:Node3D) -> void:
	pose=Moth.new(visual)
	_serial_key="spores"
	opening=Moth.OPEN
	flight=preload("res://games/princess/assets/estate_star_seed.gdshader")

func _flight_mesh() -> ArrayMesh:
	return Bloom.moth_seed()
