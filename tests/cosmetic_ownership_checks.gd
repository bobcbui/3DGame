extends SceneTree

const Profile := preload("res://scripts/character_profile.gd")
const Collection := Profile.Collection
const Inventory := preload("res://scripts/lobby_inventory.gd")
const Hub := preload("res://game.tscn")
var path := "user://cosmetic_ownership_%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var look := Profile.defaults()
	assert(Collection.owned(path, {}).size() == 5)
	for slot: String in Profile.Wardrobe.SLOTS:
		for item: Array in Profile.Wardrobe.ITEMS[slot]:
			assert((item[0] in Collection.STARTER) != Collection.SOURCES.has(item[0]))
	assert(Collection.grant(path, "blade") == ERR_INVALID_PARAMETER)
	look.wardrobe = {"hat": "navy_cap"}
	assert(Profile.write(look, path) == ERR_UNAUTHORIZED)
	assert(Profile.write_record({"format": Profile.FORMAT, "version": 1, "character": look}, path) == OK)
	look.wardrobe = {}
	assert(Profile.write(look, path) == OK and Collection.owned(path, {}).has("navy_cap"))
	assert(Collection.grant(path, "navy_cap") == ERR_ALREADY_EXISTS)
	var former_run := ConfigFile.new()
	former_run.set_value("record", "score", 435)
	assert(former_run.save(path.get_basename() + ".runner.cfg") == OK)
	Inventory.restore_game_rewards(path)
	assert(Collection.owned(path, {}).has_all(["jogger", "amber_shoes"]))

	var hub := Hub.instantiate()
	hub.profile_path = path
	root.add_child(hub)
	hub.screen.find_child("PlayCultivation", true, false).pressed.emit()
	await hub.game_entered
	await process_frame
	assert(not Collection.owned(path, {}).has("square_ink"))
	# The hub now launches the princess estate in this slot; exercise the shared
	# cosmetic reward signal instead of calling the removed cultivation method.
	hub.screen.cosmetic_earned.emit("square_ink")
	assert(Collection.owned(path, {}).has("square_ink"))
	hub.screen.exit_requested.emit()
	var tabs := hub.screen.find_child("LobbyTabs", true, false) as TabBar
	tabs.current_tab = 1
	var bag := hub.screen.find_child("Inventory", true, false) as Inventory
	var item := bag.find_child("BagItem_square_ink", true, false) as Button
	assert(item != null and bag.find_child("BagItem_blade", true, false) == null)
	item.pressed.emit()
	bag.action.pressed.emit()
	tabs.current_tab = 0
	hub.queue_free()
	await process_frame
	await process_frame
	assert(Profile.read(path).wardrobe.glasses == "square_ink")
	var unlocked := Collection.owned(path, {})
	var earned := ["navy_cap", "jogger", "amber_shoes", "weapon_skin_runner", "square_ink"]
	assert(unlocked.has_all(earned) and unlocked.size() == Collection.STARTER.size() + earned.size())
	preload("res://tests/cosmetic_fixture.gd").clear(path)
	for suffix in [".json", ".cultivation.json", ".runner.cfg", ".cultivation.settings.cfg"]:
		DirAccess.remove_absolute(path.get_basename() + suffix)
	print("MORPH_COSMETIC_OWNERSHIP_OK")
	quit()

