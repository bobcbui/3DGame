extends RefCounted
## Mesh is authoritative for joints, UVs, expressions and animation.
## Hybrid detail adds the sculpt, curve locks, SDF fitting and NPR overrides.

const Rig := preload("res://scripts/rigged_avatar.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
const DNA := Hybrid.DNA
const Profile := DNA.Profile

var player_seed := Hybrid.DEFAULT_SEED


static func decode(appearance: Dictionary) -> Dictionary:
	return DNA.decode(appearance) if appearance.has("version") else Profile.validate(appearance)


func player_profile(appearance: Dictionary, path: String) -> Dictionary:
	player_seed = Hybrid.DEFAULT_SEED
	if not appearance.is_empty():
		var profile := decode(appearance)
		if not profile.is_empty():
			player_seed = int(appearance.get("seed", Hybrid.DEFAULT_SEED))
			return profile
	var saved := Profile.read(path) if not path.is_empty() else {}
	return saved if not saved.is_empty() else Profile.defaults()


static func detailed(seed_value := Hybrid.DEFAULT_SEED) -> Hybrid:
	var rig := Hybrid.new()
	rig.appearance_seed = seed_value
	return rig


func spawn(parent: Node3D, data: Dictionary, facing := 0.0, layer := 1,
		hybrid := true, local := false) -> Rig:
	var seed_value := player_seed if local else Hybrid.DEFAULT_SEED
	if data.has("version"):
		var packet := data
		data = DNA.decode(packet)
		if data.is_empty(): return null
		seed_value = int(packet.seed)
	var actor := detailed(seed_value) if hybrid else null
	if actor: actor.outdoor_fabric = true
	return Rig.spawn_in_world(parent, data, facing, layer, actor)
