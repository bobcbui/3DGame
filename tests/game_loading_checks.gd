extends SceneTree
## Exercise one cold read, a cancelled switch, a cache hit and shutdown
## without depending on the size or composition of a particular game.
const GameHub := preload("res://scripts/game_hub.gd")
const Session := preload("res://scripts/game_session.gd")
const Entry := preload("res://scripts/game_entry.gd")

class Hub extends GameHub:
	func _ready() -> void:
		profile_path = ""
		lobby()

	func lobby() -> void:
		var page := Control.new()
		page.name = "Lobby"
		_mount(page)

class Demo extends Session:
	func _ready() -> void:
		assert(not loading_screen._meter.indeterminate and loading_screen._meter.value == 26)
		initial_content_built = true

	func reveal_loaded_world() -> void:
		await loading_screen.stage(100, "Ready")
		loading_screen.queue_free()

# Hold a file read open until the main thread switches screens.
class Reader extends ResourceFormatLoader:
	var started := Semaphore.new()
	var resume := Semaphore.new()
	var data: PackedScene

	func _get_recognized_extensions() -> PackedStringArray:
		return PackedStringArray(["testscene"])

	func _handles_type(kind: StringName) -> bool:
		return kind == &"PackedScene"

	func _exists(path: String) -> bool:
		return path.ends_with(".testscene")

	func _load(_path: String, _original: String, _subthreads: bool, _mode: int) -> Variant:
		assert(not Thread.is_main_thread())
		started.post()
		# A failed assertion or external quit must still allow the worker to join.
		var deadline := Time.get_ticks_msec() + 5000
		while not resume.try_wait():
			if Time.get_ticks_msec() >= deadline:
				return ERR_TIMEOUT
			OS.delay_msec(1)
		return data

var entered := 0
var reader := Reader.new()

func _initialize() -> void:
	ResourceLoader.add_resource_format_loader(reader)
	create_timer(12).timeout.connect(func():
		reader.resume.post()
		push_error("Loading checks timed out")
		quit(1))
	_run.call_deferred()

func _finalize() -> void:
	ResourceLoader.remove_resource_format_loader(reader)

func _entry(id: String) -> Entry:
	var entry := Entry.new()
	entry.title = id
	entry.scene_path = "user://" + id + ".testscene"
	return entry

func _scene(id: String) -> PackedScene:
	var packed := PackedScene.new()
	var game := Demo.new()
	game.name = id
	var result := packed.pack(game)
	assert(result == OK)
	game.free()
	return packed

func _run() -> void:
	var hub := Hub.new()
	root.add_child(hub)
	hub.game_entered.connect(func(): entered += 1)
	hub._launch(Entry.new())
	var failure := hub._loading_screen
	while not failure._failed:
		await process_frame
	assert(not failure._meter.indeterminate)
	failure.dismissed.emit()
	await process_frame
	assert(not hub._loading_screen and hub.screen.name == "Lobby")

	reader.data = _scene("Discarded")
	hub._launch(_entry("First"))
	while not reader.started.try_wait():
		await process_frame
	var task := hub._scene_worker
	assert(task.is_alive() and hub._loading_screen._meter.indeterminate)
	hub.lobby()
	var retry := _entry("Retry")
	var cached := _scene("Winner")
	cached.take_over_path(retry.scene_path)
	hub._launch(retry)
	hub._launch(_entry("Duplicate"))
	await process_frame
	assert(hub._scene_worker == task and entered == 0)
	reader.resume.post()
	await hub.game_entered
	assert(entered == 1 and hub.screen.name == "Winner")
	assert(not task.is_started() and not hub._scene_worker and not hub._loading_screen)

	hub.lobby()
	reader.data = _scene("Shutdown")
	hub._launch(_entry("Last"))
	while not reader.started.try_wait():
		await process_frame
	task = hub._scene_worker
	reader.resume.post()
	root.remove_child(hub)
	assert(not task.is_started() and not hub._scene_worker)
	hub.free()
	await process_frame
	await process_frame
	assert(entered == 1)
	print("GAME_LOADING_OK failed_retry=1 cancelled=1 cached=1 joined=1")
	quit()
