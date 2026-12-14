extends SceneTree
## Exercise actual input dispatch and frame boundaries with a private pointer.
## No real mouse capture, cursor warps, focus requests or map initialization.
const Session:=preload("res://games/princess/princess_session.gd")
const OrbitCursor:=preload("res://games/princess/estate_orbit_cursor.gd")

class Pointer extends OrbitCursor:
	# Deliberately offset the client rectangle and scale the canvas.
	var bounds:=Rect2i(-1780,97,1234,784)
	var native:=Vector2i.ZERO
	var warps:Array[Vector2]=[]
	var hidden:=false

	func _window_rect(_view:Viewport) -> Rect2i: return bounds
	func _native_position() -> Vector2i: return native
	func pixel(view:Viewport,point:Vector2) -> Vector2i:
		return bounds.position+Vector2i(point*Vector2(bounds.size)/view.get_visible_rect().size)
	func _place(view:Viewport,point:Vector2,before_show:bool) -> void:
		hidden=before_show
		native=pixel(view,point)
		warps.append(point)

class Look extends Session.WindowMouseLook:
	var visible:=true
	func set_released(released:bool) -> void:
		visible=released

class CameraOnly extends Session:
	signal advanced
	var clicks:=0

	func _enter_tree() -> void: pass
	func _ready() -> void:
		set_process_input(false)
		set_physics_process(false)
		hud=HUD.new()
		sandbox.game=self
		sandbox.home.game=self
		_mouse_look=Look.new()
		_orbit_cursor=Pointer.new()
		_sync_lock()
	func _exit_tree() -> void:
		hud._modules.free()
		hud.free()
		cues.free()
		combat_audio.free()
		sandbox.visuals.free()
	func _refresh() -> void: pass
	func _pick(_point:Vector2,_attack:bool) -> void: clicks+=1
	func _process(delta:float) -> void:
		super._process(delta)
		advanced.emit()

var game:=CameraOnly.new()
var pointer:Pointer
var center:Vector2
var start:Vector2

func _initialize() -> void:
	create_timer(8.).timeout.connect(func():quit(1))
	run.call_deferred()

func button(id:MouseButton,down:bool,point:Vector2) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=id
	event.pressed=down
	event.position=point
	game._input(event)

func motion(point:Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=point
	event.relative=Vector2(-13,4)
	game._input(event)

func right_drag() -> void:
	button(MOUSE_BUTTON_RIGHT,true,start)
	motion(start+Vector2(20,2))
	assert(game._camera_grabbed and not game._mouse_look.visible)
	pointer.native=pointer.bounds.get_center()
	motion(center)
	button(MOUSE_BUTTON_RIGHT,false,center)
	assert(not game._camera_grabbed and game._mouse_look.visible and game._orbit_button==0)
	assert(pointer.warps==[start] and pointer.hidden and pointer.native==pointer.pixel(root,start))
	assert(game._skill_cursor==start)

func run() -> void:
	root.add_child(game)
	pointer=game._orbit_cursor
	center=root.get_visible_rect().get_center()
	start=center*Vector2(.63,.7)
	# The last motion packet may precede button-up by several pixels.
	button(MOUSE_BUTTON_LEFT,true,center)
	motion(start)
	var end:=start+Vector2(9,7)
	pointer.native=pointer.pixel(root,end)
	button(MOUSE_BUTTON_LEFT,false,end)
	await game.advanced
	await game.advanced
	assert(game._skill_cursor==end and pointer.native==pointer.pixel(root,end))
	assert(pointer.warps.is_empty() and not game._camera_grabbed)
	# Ordinary clicks below the orbit threshold still select only once.
	button(MOUSE_BUTTON_RIGHT,true,start)
	motion(start+Vector2(3,2))
	button(MOUSE_BUTTON_RIGHT,false,start)
	assert(game.clicks==1 and pointer.warps.is_empty())
	for creating in [false,true]:
		game.building=creating
		game._sync_lock()
		pointer.warps.clear()
		right_drag()
		var yaw:=game.yaw
		# A stale event alone must not trigger an extra physical warp.
		motion(center)
		await game.advanced
		assert(game._skill_cursor==start and pointer.warps==[start])
		# Simulate a native recenter in the next pump *after* button-up.
		pointer.native=pointer.bounds.get_center()
		motion(center)
		await game.advanced
		assert(pointer.warps==[start,start] and not pointer.hidden)
		assert(pointer.native==pointer.pixel(root,start) and game._skill_cursor==start and game.yaw==yaw)
		assert(game.clicks==1)
		# New movement takes priority and disarms the pending correction.
		pointer.warps.clear()
		right_drag()
		motion(end)
		pointer.native=pointer.bounds.get_center()
		motion(center)
		await game.advanced
		assert(pointer.warps==[start] and game._skill_cursor==center)
	# No delayed cursor operation may act on a newly focused window.
	pointer.warps.clear()
	right_drag()
	game._focused=false
	game._sync_lock()
	pointer.native=pointer.bounds.get_center()
	await game.advanced
	assert(pointer.warps==[start])
	game.queue_free()
	await process_frame
	print("ESTATE_ORBIT_CURSOR_OK left, right, creation, next-frame recenter, live motion and focus")
	quit()
