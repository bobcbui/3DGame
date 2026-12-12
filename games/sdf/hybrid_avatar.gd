extends Node3D
## Island adapter. The shared lobby rig faces +Z. Keep this root facing -Z
## so locomotion, the camera and the interaction code retain their axes.

const Rig := preload("res://engine/character/hybrid_rig.gd")
const Profile := preload("res://scripts/character_profile.gd")

const CHARACTER_LAYER := 2

var rig: Rig
var settings: Dictionary
var locks: Rig.Locks:
	get: return rig.locks

func build(appearance: Dictionary) -> bool:
	var appearance_seed := Rig.DEFAULT_SEED
	if appearance.has("version"):
		var decoded := Rig.DNA.decode(appearance)
		if decoded.is_empty(): return false
		appearance_seed = int(appearance.seed)
		settings = decoded
	else:
		settings = Profile.validate(appearance)
	if not is_instance_valid(rig):
		rig = Rig.new()
		rig.name = "CharacterRig"
		rig.rotation.y = PI
		rig.render_layer = CHARACTER_LAYER
		rig.direct_light_gain = 0.65
		rig.sunlit_skin_limit = 0.40
		rig.outdoor_fabric = true
		add_child(rig)
	rig.appearance_seed = appearance_seed
	rig.build(settings)
	# Normalize the template by its rest skull, never by an animated AABB,
	# ponytail, hat, or backpack. The lobby applies the DNA height in model.scale.
	var stature := 1.90 / (rig.head_y + 0.215)
	rig.scale = Vector3.ONE * (stature * Profile.height_factor(settings) / rig.model.scale.y)
	return true

func export_dna() -> Dictionary:
	return rig.export_dna()

func animate(delta: float, speed := 0.0, grounded := true, vertical_speed := 0.0,
		turn_rate := 0.0, floor_normal := Vector3.UP) -> void:
	rig.animate(delta, speed, grounded, vertical_speed, turn_rate, 0.0, floor_normal)
