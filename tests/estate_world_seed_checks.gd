extends SceneTree

const Room := preload("res://games/princess/space_room.gd")
const Seed := Room.Seed
const Inventory := Room.Inventory

class ObservedConstruction extends "res://games/princess/space_construction.gd":
	var events := []

	func apply_snapshot(saved: Dictionary) -> void:
		events.append("snapshot")
		super.apply_snapshot(saved)

func _initialize() -> void:
	create_timer(15.0).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	_check_saves()
	await _check_visits()
	print("ESTATE_WORLD_SEED_OK")
	quit()

func _check_saves() -> void:
	var file := "user://seed_check_%s.json" % Inventory.make_id()
	var store := Inventory.new(file)
	var generated := Seed.for_store(store)
	assert(Seed.valid(generated))
	assert(Inventory.new(file).preference(Seed.KEY, null) == generated)
	assert(Seed.for_store(Inventory.new(file)) == generated)
	var old := store.snapshot()
	old.settings = {"unrelated": true}
	assert(store.commit(old) == OK)
	assert(Seed.for_store(Inventory.new(file)) == generated)
	assert(Inventory.new(file).preference("unrelated", false))
	for invalid in [null, false, -1, 0, 0.5, 2.2, "33", INF, NAN, Seed.MAX_SEED + 1]:
		assert(not Seed.valid(invalid))
	assert(store.set_preference(Seed.KEY, -1))
	assert(Seed.for_store(store) == generated)
	assert(store.set_preference(Seed.KEY, Seed.MAX_SEED))
	assert(Seed.for_store(Inventory.new(file)) == Seed.MAX_SEED)
	assert(Room.Profile.write_record({}, store.path) == OK)
	var damaged := Inventory.new(file)
	assert(damaged.storage_error != OK)
	assert(Seed.for_store(damaged) == Seed.FALLBACK)
	assert(Inventory.new(file).storage_error != OK)
	assert(DirAccess.remove_absolute(store.path) == OK)

func _new_room(value: int) -> Room:
	var room := Room.new()
	root.add_child(room)
	var store := Inventory.new()
	assert(store.set_preference(Seed.KEY, value))
	var props := ObservedConstruction.new()
	var estate := Room.Construction.Estate.new()
	room.add_child(estate)
	room.add_child(props)
	estate.clock.open(store)
	props.setup(estate, store)
	props.events.clear()
	room.setup(store, props, Room.Profile.defaults())
	room.world_seed_changed.connect(func(next: int): props.events.append(next))
	return room

func _check_visits() -> void:
	var host := _new_room(12345)
	var guest := _new_room(67890)
	var props := guest._construction as ObservedConstruction
	var port := 34000 + OS.get_process_id() % 10000
	assert(host.host(port).is_empty())
	assert(guest.join("127.0.0.1:%d" % port).is_empty())
	while guest.mode == Room.Mode.CONNECTING:
		await process_frame
	assert(guest.mode == Room.Mode.GUEST)
	assert(guest.world_seed == host.world_seed)
	assert(Seed.for_store(guest._inventory) == 67890)
	assert(not guest.actor_states.has("estate_world"))
	assert(props.events.slice(0, 2) == [12345, "snapshot"])
	props.events.clear()
	guest.leave()
	assert(guest.world_seed == 67890)
	assert(props.events == [67890, "snapshot"])
	var visitor := _new_room(24680)
	assert(visitor.join("127.0.0.1:%d" % port).is_empty())
	while visitor.mode == Room.Mode.CONNECTING:
		await process_frame
	assert(visitor.world_seed == host.world_seed)
	host.leave()
	while visitor.mode == Room.Mode.GUEST:
		await process_frame
	assert(visitor.mode == Room.Mode.SOLO and visitor.world_seed == 24680)
	visitor.free()
	# Simulate a malformed snapshot and an older host without world metadata.
	var owner := host._inventory.player_id()
	guest.mode = Room.Mode.CONNECTING
	guest._receive_world(owner, {}, {}, {}, {"estate_world": {"seed": 3.5}})
	assert(guest.mode == Room.Mode.SOLO and guest.world_seed == 67890)
	guest.mode = Room.Mode.CONNECTING
	guest._receive_world(owner, {}, {}, {}, {})
	assert(guest.mode == Room.Mode.GUEST and guest.world_seed == Seed.FALLBACK)
	guest.leave()
	assert(guest.world_seed == 67890)
	guest.free()
	host.free()
