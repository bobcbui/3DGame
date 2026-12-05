extends RefCounted

const PATH := "res://games/cultivation/assets/models/ornaments.res"
static var _bank: MeshLibrary

static func mesh(id: String) -> ArrayMesh:
	if not _bank:
		_bank = load(PATH)
	var item := _bank.find_item_by_name(id)
	return _bank.get_item_mesh(item) if item >= 0 else null

