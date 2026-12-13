extends SceneTree
## Check binary dependencies using the engine's resource table. Searching
## script text alone misses shaders and textures inside compressed libraries.

var failures: Array[String] = []
var resources := 0
var references := 0


func _initialize() -> void:
	for folder in ["res://games", "res://assets", "res://engine"]:
		_scan(folder)
	for message in failures: push_error(message)
	if failures.is_empty():
		print("ASSET_DEPENDENCIES_OK resources=", resources, " references=", references)
	quit(int(not failures.is_empty()))


func _scan(folder: String) -> void:
	for name in ResourceLoader.list_directory(folder):
		var path := folder.path_join(name.trim_suffix("/"))
		if name.ends_with("/"):
			_scan(path)
			continue
		if name.get_extension() not in ["res", "scn", "tscn", "tres"]: continue
		resources += 1
		for dependency in ResourceLoader.get_dependencies(path):
			references += 1
			# An external resource can carry a UID and a fallback filename.
			var parts := dependency.split("::")
			var target := parts[-1] if parts.size() == 3 else parts[0]
			if not ResourceLoader.exists(target):
				failures.append("%s -> %s" % [path, dependency])
