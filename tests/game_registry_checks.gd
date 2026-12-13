extends SceneTree
## Descriptors can be read from the project and an exported pack without
## loading every game's models, scripts or audio into the lobby process.

const Registry := preload("res://scripts/game_registry.gd")
const Entry := Registry.Entry

func _initialize() -> void:
	var expected := PackedStringArray(["princess", "town", "shooter", "harbor", "runner", "racing", "defense", "courier"])
	var all := Registry.discover(true)
	var listed := Registry.discover()
	var actual := PackedStringArray()
	var paths := {}
	for entry in listed:
		var folder := entry.resource_path.get_base_dir()
		assert(entry.listed and entry.validation_error(folder).is_empty())
		assert(not paths.has(entry.scene_path))
		paths[entry.scene_path] = true
		assert(not ResourceLoader.has_cached(entry.scene_path), "Loaded a game scene during discovery")
		actual.append(folder.get_file())
	assert(actual == expected, str(actual))
	assert(listed[0].button_name == &"PlayCultivation")
	assert(listed[2].scene_path.ends_with("/ruin_game.tscn"))
	assert(all.size() == listed.size()+1)
	var hidden := all.filter(func(e: Entry): return not e.listed)
	assert(hidden.size() == 1 and hidden[0].button_name == &"PlayLegacyCultivation")
	var bad := listed[0].duplicate() as Entry
	var base := listed[0].resource_path.get_base_dir()
	for path in ["", listed[1].scene_path, base+"/../town/game.tscn", base+"/missing.tscn"]:
		bad.scene_path = path
		assert(not bad.validation_error(base).is_empty())
	bad.scene_path = listed[0].scene_path
	bad.button_name = &"Broken/name"
	assert(not bad.validation_error(base).is_empty())
	bad.button_name = &"Test"
	bad.cover = null
	assert(not bad.validation_error(base).is_empty())
	print("GAME_REGISTRY_OK total=",all.size()," listed=",listed.size()," order=",actual)
	quit()
