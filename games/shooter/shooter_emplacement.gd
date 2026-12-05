extends Node3D

const WeaponModel := preload("res://games/shooter/shooter_weapon_model.gd")
const Stand := preload("res://games/shooter/assets/models/pve_emplacement.glb")
const CENTER_YAW := PI*.5
const TRAVERSE := deg_to_rad(78.0)
const MIN_PITCH := -.77
const MAX_PITCH := .39
var pedestal: StaticBody3D
var cannon: Node3D
var sign: Label3D

func _ready() -> void:
	pedestal=StaticBody3D.new()
	pedestal.name="FixedPedestal"
	var collision:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=.47
	shape.height=1.18
	collision.shape=shape
	collision.position.y=.59
	pedestal.add_child(collision)
	add_child(pedestal)
	add_child(Stand.instantiate())
	cannon=WeaponModel.make(WeaponModel.Arsenal.EMPLACEMENT)
	cannon.position=Vector3(0,1.19,0)
	cannon.rotation.y=CENTER_YAW
	cannon.scale=Vector3.ONE*1.34
	add_child(cannon)
	sign=Label3D.new()
	sign.text="固定加特林  F"
	sign.font=preload("res://assets/ui_font.ttc")
	sign.font_size=36
	sign.pixel_size=.007
	sign.position.y=2.02
	sign.outline_size=7
	sign.modulate=Color("ffe7a8")
	sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sign.visibility_range_end=36
	add_child(sign)

func operator_position() -> Vector3:
	return position+Vector3(1.18,.035,0)

func near_operator(point: Vector3) -> bool:
	return absf(point.y-position.y)<.70 and point.distance_to(operator_position())<2.4

func occupy(enabled: bool) -> void:
	cannon.visible=not enabled
	sign.visible=not enabled
