extends Node3D
## The resident at the current delivery stop uses the common character rig.

const Rig := preload("res://scripts/rigged_avatar.gd")
const Profile := preload("res://scripts/character_profile.gd")
const APRONS := ["#a34938", "#377572", "#865348", "#505f76"]
const SWEATERS := ["#9085a6", "#c07851", "#6b8b74", "#568194"]

var avatar: MorphAvatar

func _ready() -> void:
	hide()

func show_at(stop: Dictionary, pickup: bool, index: int) -> void:
	var at: Vector3 = stop["pos"]
	var road: Vector2 = stop["road"]
	var side := signf(at.z - road.y)
	var along := 1.65 if index % 2 == 0 else -1.65
	position = at + Vector3(along, 0.012, side * 1.0)
	rotation.y = 0.0 if side < 0.0 else PI
	var variant := posmod(index, 4)
	var role := "商家" if pickup else "住户"
	var outfit: String = APRONS[variant] if pickup else SWEATERS[variant]
	var identity := Profile.seeded_character("courier_%s_%d" % [role, index],
		{"name": str(stop.name) + " · " + role, "outfit_color": outfit})
	if avatar:
		avatar.build(identity)
	else:
		avatar = Rig.spawn_in_world(self, identity)
	show()

func _process(delta: float) -> void:
	if visible and avatar:
		avatar.animate(delta)
