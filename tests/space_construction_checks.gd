extends SceneTree

const Space := preload("res://games/princess/princess_session.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const Ruin := preload("res://games/shooter/ruin_session.gd")
var fixture := "user://space-place-check-%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(40.0).timeout.connect(func(): quit(1))
	check.call_deferred()

func check() -> void:
	var source := preload("res://games/shooter/ruin_game.tscn").instantiate() as Ruin
	source.profile_path = fixture
	root.add_child(source)
	source.wave = 1
	source._clear_wave()
	source._clear_wave()
	assert(source.space_inventory.count(Inventory.AID_KIT) == 3)
	assert(source.space_inventory.count(Inventory.LAMP) == 1)
	var player_id := source.space_inventory.player_id()
	source.free()
	var game := preload("res://games/princess/game.tscn").instantiate() as Space
	game.profile_path = fixture
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	assert(game.inventory.player_id() == player_id)
	for i in 3:
		await physics_frame
	game.set_physics_process(false)
	game.health = 45
	game._show("bag")
	var kit := game.hud.find_child("UseSharedAidKit", true, false) as Button
	assert((kit.find_child("Caption", true, false) as Label).text.contains("3"))
	kit.pressed.emit()
	assert(game.health == 77 and game.inventory.count(Inventory.AID_KIT) == 2)
	game._show("")
	game._toggle_build()
	assert(game.building and game.hud.build_catalog.visible and game.hud.build_help.visible)
	var point := Space.Estate.GATE
	var offset := Vector2(0, Space.Construction.placement_reach(Inventory.LAMP))
	game._walk_to(game.estate.ground(point + offset))
	assert(game._preview_position(Inventory.LAMP).is_equal_approx(point))
	var lamp := game.hud.find_child("Place_" + Inventory.LAMP, true, false) as Button
	lamp.pressed.emit()
	assert(game.inventory.count(Inventory.LAMP) == 1 and game.construction.rows.is_empty())
	assert(not game.hud.notice.text.is_empty())
	for x in range(33,47):
		for z in range(34,45):
			var candidate := Vector2(x, z)
			if game.construction.error_at(Inventory.LAMP, candidate).is_empty():
				point = candidate
				break
		if point != Space.Estate.GATE:
			break
	assert(point != Space.Estate.GATE)
	game._walk_to(game.estate.ground(point + offset))
	lamp.pressed.emit()
	assert(game.inventory.count(Inventory.LAMP) == 0 and game.construction.rows.size() == 1, game.hud.notice.text)
	var id: String = game.construction.rows.keys()[0]
	assert(game.construction.position_of(game.construction.rows[id]).is_equal_approx(point))
	var placed := game.construction.models[id].position
	game.free()
	game = preload("res://games/princess/game.tscn").instantiate() as Space
	game.profile_path = fixture
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
		# Let the ready signal finish before this instance is freed below.
		await process_frame
	assert(game.construction.models.has(id))
	assert(game.construction.models[id].position.is_equal_approx(placed))
	assert(game.construction.models[id].position.is_equal_approx(game.estate.ground(point)+Vector3.UP*.04))
	assert(game.construction.rows[id].owner == player_id)
	game.free()
	source = preload("res://games/shooter/ruin_game.tscn").instantiate() as Ruin
	source.profile_path = fixture
	root.add_child(source)
	source._refresh_round()
	assert(source._aid_stock.text.contains("× 2"))
	source.free()
	DirAccess.remove_absolute(Inventory.new(fixture).path)
	print("SPACE_CONSTRUCTION_OK award, HUD consume, blocked door, click to place and reload")
	quit()
