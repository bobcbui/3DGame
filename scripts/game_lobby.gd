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


## Report shared items as {id: {title, count, heal}}. Only the owning game
## decodes and commits its save. Each consuming game applies its own balance.
func medicines(_profile_path: String) -> Dictionary:
	return {}


func consume_medicine(_profile_path: String, _id: String) -> Error:
	return ERR_DOES_NOT_EXIST
