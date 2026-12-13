extends RefCounted
## Each direct child of games/ supplies one GameEntry. Only descriptors load
## here. The game scene and all its resources stay lazy until a player starts it.

const Entry := preload("res://scripts/game_entry.gd")
const ROOT := "res://games"

static func discover(include_hidden := false) -> Array[Entry]:
	var entries: Array[Entry] = []
	var names := {}
	var folders := ResourceLoader.list_directory(ROOT)
	# Choose a deterministic winner even when authors accidentally reuse a button.
	folders.sort()
	for folder in folders:
		if not folder.ends_with("/"): continue
		var path := ROOT.path_join(folder.trim_suffix("/")).path_join("game.tres")
		if not ResourceLoader.exists(path): continue
		var entry := ResourceLoader.load(path) as Entry
		if not entry:
			push_warning("无法读取游戏卡片 %s" % path)
			continue
		if not include_hidden and not entry.listed: continue
		var reason := entry.validation_error(path.get_base_dir())
		if reason.is_empty() and names.has(entry.button_name):
			reason = "与 %s 使用相同的按钮标识" % names[entry.button_name]
		if not reason.is_empty():
			push_warning("已跳过 %s · %s" % [path, reason])
			continue
		names[entry.button_name] = path
		entries.append(entry)
	entries.sort_custom(_comes_before)
	return entries


static func _comes_before(a: Entry, b: Entry) -> bool:
	if a.lobby_order == b.lobby_order:
		return a.resource_path < b.resource_path
	return a.lobby_order < b.lobby_order
