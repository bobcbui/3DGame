extends "res://games/princess/estate_charge_cast.gd"
const Fox:=preload("res://games/princess/estate_fox_pose.gd")
const Petals:=preload("res://games/princess/estate_fox_petals.gd")

func _init(visual:Node3D) -> void:
	pose=Fox.new(visual)
	_serial_key="rushes"

func _contact() -> Node3D:
	return Petals.play(self,origin,target,_heading,_vault)
