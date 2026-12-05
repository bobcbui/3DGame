extends RefCounted

static func clear(profile_path: String) -> void:
	var collection := preload("res://scripts/cosmetic_collection.gd")
	var folder := collection.directory(profile_path)
	if DirAccess.dir_exists_absolute(folder):
		for id: String in collection.SOURCES:
			var marker := folder.path_join(id + ".owned")
			if FileAccess.file_exists(marker):
				DirAccess.remove_absolute(marker)
		DirAccess.remove_absolute(folder)

