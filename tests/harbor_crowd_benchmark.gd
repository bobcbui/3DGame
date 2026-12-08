extends SceneTree
## Run with --headless --fixed-fps 60 --script res://tests/harbor_crowd_benchmark.gd -- 14

const Citizen := preload("res://games/harbor/harbor_citizen.gd")
const Profile := preload("res://scripts/character_profile.gd")
const STEP := 1.0 / 60.0
const WARMUP := 90
const SAMPLES := 360

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if not args.is_empty() else 14
	var world := Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	world.add_child(ground)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(200.0, 1.0, 200.0)
	collider.shape = shape
	collider.position.y = -0.5
	ground.add_child(collider)
	var profile := Profile.defaults()
	var citizens: Array[Citizen] = []
	for i in count:
		var angle := TAU * i / count
		var radius: float = [7.0, 18.0, 36.0][i % 3]
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var start := direction * radius + Vector3.UP * 0.05
		var side := direction.cross(Vector3.UP) * 3.0
		var outward := direction * 1.5
		var citizen := Citizen.new()
		world.add_child(citizen)
		citizen.setup(profile, PackedVector3Array([start, start + side, start + side + outward, start + outward]), PackedStringArray())
		citizens.append(citizen)
	var times := PackedInt64Array()
	for frame in WARMUP + SAMPLES:
		await physics_frame
		var start := Time.get_ticks_usec()
		for citizen in citizens:
			citizen.tick(STEP, Vector3.ZERO)
		if frame >= WARMUP:
			times.append(Time.get_ticks_usec() - start)
	var total := 0
	for duration in times:
		total += duration
	times.sort()
	var native := 0
	for citizen in citizens:
		native += int(citizen.avatar.motion.outfit.native_enabled)
	print("NPCs=%d zig=%d samples=%d mean_us=%.1f p50_us=%d p95_us=%d" % [
		count, native, SAMPLES, float(total) / SAMPLES, times[SAMPLES / 2], times[ceili(SAMPLES * 0.95) - 1]])
	quit()
