extends RefCounted
## Optional per-game integration. Keep this object cheap to create: never
## preload a world or a game session from a lobby contribution.

func recover_rewards(_profile_path: String) -> Array[String]:
	return []


func populate_bag(_profile_path: String, _bag) -> void:
	pass


## Register preview factories only. Load their scenes on the first click.
func register_previews(_browser) -> void:
	pass
