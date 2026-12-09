extends StaticBody3D

var _figure: Node3D
var _recoil: Tween

func _ready() -> void:
	collision_layer = preload("res://games/shooter/shooter_target.gd").COLLISION_LAYER
	collision_mask = 0
	_figure = preload("res://games/princess/assets/lakeside_sparring_post.glb").instantiate()
	add_child(_figure)
	var shape := CylinderShape3D.new()
	shape.radius = .36
	shape.height = 1.55
	var hitbox := CollisionShape3D.new()
	hitbox.shape = shape
	hitbox.position.y = .94
	add_child(hitbox)

func hit(direction: Vector3) -> void:
	if _recoil: _recoil.kill()
	_figure.rotation = Vector3(-direction.z,0,direction.x)*.16
	_recoil = create_tween()
	_recoil.tween_property(_figure,"rotation",Vector3.ZERO,.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

