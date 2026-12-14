extends "res://games/princess/estate_spore_cast.gd"
## One bright, curved spore, carried on the crown until it springs open.
const Parasol:=preload("res://games/princess/estate_parasol_pose.gd")
const WarningPaint:=preload("res://games/princess/assets/estate_parasol_gills.gdshader")

func _init(visual:Node3D) -> void:
	pose=Parasol.new(visual)
	_serial_key="spores"
	opening=Parasol.RELEASE
	flight=preload("res://games/princess/assets/estate_parasol_seed.gdshader")
	spray=preload("res://games/princess/assets/estate_parasol_puff.gdshader")

func _area_shader() -> Shader:
	return WarningPaint

func _source() -> Vector3:
	return pose.launch()

func _flight_mesh() -> ArrayMesh:
	return Bloom.parasol_seed()
