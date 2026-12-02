extends RefCounted

const DECK_SIZE := Vector3(18.0, 0.64, 16.0)
const DECK_OFFSET := Vector3.DOWN * (DECK_SIZE.y * 0.5)
const WALL_HEIGHT := 1.56
const WALL_WIDTH := 0.34
const VISIBLE_WALL_HEIGHT := 0.62
const SIDE_WALL_X := 8.8
const END_WALL_Z := 7.8
const SIDE_WALL := Vector3(WALL_WIDTH, VISIBLE_WALL_HEIGHT, DECK_SIZE.z)
const END_WALL := Vector3(DECK_SIZE.x, VISIBLE_WALL_HEIGHT, WALL_WIDTH)

static func build(parent: Node3D, center: Vector3) -> void:
	var trial := StaticBody3D.new()
	trial.name = "TrialCollision"
	trial.position = center
	_add_box(trial, "Deck", DECK_OFFSET, DECK_SIZE)
	var side_size := Vector3(SIDE_WALL.x, WALL_HEIGHT, SIDE_WALL.z)
	var end_size := Vector3(END_WALL.x, WALL_HEIGHT, END_WALL.z)
	var middle := WALL_HEIGHT * 0.5
	_add_box(trial, "WestParapet", Vector3(-SIDE_WALL_X, middle, 0.0), side_size)
	_add_box(trial, "EastParapet", Vector3(SIDE_WALL_X, middle, 0.0), side_size)
	_add_box(trial, "NorthParapet", Vector3(0.0, middle, -END_WALL_Z), end_size)
	_add_box(trial, "SouthParapet", Vector3(0.0, middle, END_WALL_Z), end_size)
	parent.add_child(trial)

static func _add_box(parent: StaticBody3D, label: String, point: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.name = label
	collider.shape = box
	collider.position = point
	parent.add_child(collider)
