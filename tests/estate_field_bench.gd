extends "res://tests/estate_combat_playtest.gd"
## Timed, rendered solo replay. Use --disable-vsync without --fixed-fps or video capture.
## godot --resolution 1280x720 --disable-vsync --script res://tests/estate_field_bench.gd -- res://build/estate-bench timed fieldcasts staged
## Append "cold" in a second process to compare the same route without combat warmup.
const ROUTE:="F2 30 +A +W V 12 -A -W 41 +S +D V 08 -S -D 19 ~unit1 E 110 ~pack +4 20 -4 104 @combat"
const Warmup:=preload("res://games/princess/estate_combat_warmup.gd")
var _stamp:int
var _physics_start:=0
var _physics_us:=0
var _intervals:=PackedFloat64Array()
var _work:=PackedFloat64Array()
var _calls:=0
var _triangles:=0
var _drawing:=0
var _trace:=PackedStringArray()
var _pack:Array
var _round:=0
var _cold:="cold" in OS.get_cmdline_user_args()

func _initialize() -> void:
	Engine.max_fps=0
	if _cold: Warmup._primed=true
	super._initialize()

func start() -> void:
	if not "staged" in OS.get_cmdline_user_args():
		await super.start()
		return
	var cover:=Game.LoadingScreen.new()
	cover.build("我的空间")
	root.add_child(cover)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=file
	game.loading_screen=cover
	root.add_child(game)
	if not game.initial_content_built: await game.initial_content_ready
	await game.reveal_loaded_world()
	print("FIELD_BENCH reveal=",Time.get_ticks_msec()," warm=",not _cold and Warmup._primed," audio=",Warmup.Audio._clips.size())
	if not _cold:
		assert(Warmup._primed and Warmup.Audio._clips.size()==Warmup.Audio.CUES.size())
		assert(Warmup.Slot._icons.size()>=game.combat.bar_order.size()*3)
		assert(game.combat_audio._voices.is_empty() and game.combat_audio._fields.is_empty())
	game._focused=true
	game._sync_lock()

func before_encounter() -> void:
	physics_frame.connect(_on_step)
	process_frame.connect(_on_idle)
	RenderingServer.frame_pre_draw.connect(_pre_draw)
	RenderingServer.frame_post_draw.connect(_sample)
	print("FIELD_BENCH ready ms=",Time.get_ticks_msec()," window=",root.size," viewport=",game.viewport.size," queue=",game.estate.stream.queue.size())
	await RenderingServer.frame_post_draw
	_reset()
	var deadline:=Time.get_ticks_msec()+30000
	while not game.estate.stream.queue.is_empty() and Time.get_ticks_msec()<deadline:
		await RenderingServer.frame_post_draw
	_summary("stream")
	assert(Warmup._primed and not game.has_node("CombatShaderWarmup"))
	for i in 15: await RenderingServer.frame_post_draw
	_reset()
	for i in 180: await physics_frame
	_summary("idle")
	var origin:=game.player.position
	game._focused=true
	game._sync_lock()
	press("W",true)
	_reset()
	for i in 180: await physics_frame
	press("W",false)
	print("FIELD_BENCH travel=",game.player.position.distance_to(origin))
	_summary("run")
	game._walk_to(game.estate.ground(FIELD)+Vector3.UP*.08,0.)
	game._update_camera(1.)
	for i in 28: await physics_frame
	_reset()

func spawn_pack(base:Vector2,facing:float,group:Array,offsets:Array) -> void:
	_pack=[base,facing,group,offsets]
	_round=1 if frame==0 else 2
	var stamp:=Time.get_ticks_usec()
	super.spawn_pack(base,facing,group,offsets)
	print("FIELD_BENCH spawn_ms=",(Time.get_ticks_usec()-stamp)*.001)

func press(token:String,down:bool) -> void:
	var stamp:=Time.get_ticks_usec()
	super.press(token,down)
	var elapsed:=Time.get_ticks_usec()-stamp
	if elapsed>2000: print("PRESS ",frame," ",token," ",down," ",elapsed*.001)

func replay_inputs(_args:PackedStringArray) -> void:
	assert(pack_size==4,"Use fieldcasts")
	await super.replay_inputs(PackedStringArray([folder,ROUTE+" "+ROUTE.replace("@combat","@repeat")]))

func shot(label:String) -> void:
	await RenderingServer.frame_post_draw
	_round=0
	_summary(label)
	print("FIELD_BENCH hp=",game.health," left=",game.activities.hunt_left)
	assert(game.health>0 and game.activities.hunt_left<pack_size and game.combat.equipped==Game.Weapon.STAFF)
	if label=="repeat":
		var csv:=FileAccess.open(folder.path_join("frames.csv"),FileAccess.WRITE)
		csv.store_line("tick,ms,physics_ms,draw_ms,calls,round")
		csv.store_line("\n".join(_trace))
		print("ESTATE_FIELD_BENCH_OK")
		return
	game.activities.hunt_active=false
	for i in pack_size:
		if game.activities.animal(ID+i): game.activities._remove_wolf(game,ID+i)
	game.combat.clear()
	game.combat.advance_timers(45.)
	game.health=100
	game._walk_to(game.estate.ground(FIELD)+Vector3.UP*.08,0.)
	game._update_camera(1.)
	press("F1",true)
	press("F1",false)
	for i in 100: await physics_frame
	_reset()
	spawn_pack.callv(_pack)

func _on_step() -> void:
	if not _physics_start: _physics_start=Time.get_ticks_usec()

func _on_idle() -> void:
	if _physics_start:
		_physics_us+=Time.get_ticks_usec()-_physics_start
		_physics_start=0

func _reset() -> void:
	_intervals.clear()
	_work.clear()
	_calls=0
	_triangles=0
	_physics_us=0
	_stamp=Time.get_ticks_usec()
	if _physics_start: _physics_start=_stamp

func _pre_draw() -> void:
	_drawing=Time.get_ticks_usec()

func _sample() -> void:
	var now:=Time.get_ticks_usec()
	if _stamp:
		_intervals.append((now-_stamp)*.001)
		_work.append(_physics_us*.001)
		var calls:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		_calls+=calls
		if _round:
			_trace.append("%d,%.2f,%.2f,%.2f,%d,%d"%[frame,_intervals[-1],_work[-1],(now-_drawing)*.001,calls,_round])
		_triangles+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	_stamp=now
	_physics_us=0

func _summary(label:String) -> void:
	var n:=_intervals.size()
	if not n: return
	var total:=0.
	var stalls:=0
	for duration in _intervals:
		total+=duration
		if duration>=50.: stalls+=1
	_intervals.sort()
	_work.sort()
	var tail:=ceili(n*.95)-1
	print("FIELD_BENCH %s n=%d fps=%.1f ms median=%.2f p95=%.2f max=%.2f stalls50=%d physics_p95=%.2f calls=%.0f primitives=%.0f static=%.0fMiB queue=%d" % [
		label,n,n*1000./total,_intervals[n>>1],_intervals[tail],_intervals[-1],stalls,_work[tail],
		float(_calls)/n,float(_triangles)/n,Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.,game.estate.stream.queue.size()])
