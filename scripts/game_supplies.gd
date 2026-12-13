extends RefCounted
## Shared inventory view. A consumer never has to import another game's
## world or edit its file format. Keep the owning provider with each offer.

const Registry := preload("res://scripts/game_registry.gd")


static func medicines(profile_path: String) -> Dictionary:
	var rows := {}
	if profile_path.is_empty(): return rows
	for entry in Registry.discover(true):
		var provider := entry.lobby()
		if not provider: continue
		var items := provider.medicines(profile_path)
		for id: String in items:
			if rows.has(id):
				push_warning("重复的共享物品 %s · %s" % [id, entry.title])
				continue
			rows[id] = items[id].merged({"provider":provider})
	return rows
