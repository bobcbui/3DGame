extends RefCounted
## A right drag borrows the native cursor. Keep the anchor in viewport
## coordinates so stretch, desktop offset and DPI are applied only once.
var _anchor:=Vector2.INF
var _bounds:Rect2i
var _checks:=0

func begin(point:Vector2) -> void:
	_anchor=point
	_checks=0

func cancel() -> void:
	_anchor=Vector2.INF
	_checks=0

func _window_rect(view:Viewport) -> Rect2i:
	var window:=view.get_window()
	if DisplayServer.get_name()=="headless" or not window.has_focus(): return Rect2i()
	var id:=window.get_window_id()
	return Rect2i(DisplayServer.window_get_position(id),DisplayServer.window_get_size(id))

func _native_position() -> Vector2i:
	return DisplayServer.mouse_get_position()

func _place(view:Viewport,point:Vector2,hidden:bool) -> void:
	# Captured mode consumes warps on Windows. Leave capture first, but
	# keep the hand invisible until it is back at the press point.
	if hidden: Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	view.warp_mouse(point)

func release(view:Viewport) -> Vector2:
	var point:=_anchor
	if not point.is_finite(): return point
	_bounds=_window_rect(view)
	if _bounds.has_area():
		_checks=2 # the release frame and the next window event pump
		_place(view,point,true)
	else:
		cancel()
	return point

func accept(view:Viewport,event:InputEventMouse) -> bool:
	if _checks==0: return true
	if event is InputEventMouseMotion:
		# A buffered capture packet can arrive after release. It must not
		# replace the restored skill cursor or steer a just-opened preview.
		if event.position.distance_squared_to(view.get_visible_rect().get_center())<=4.: return false
		if event.position.distance_squared_to(_anchor)<=4.: return true
	# Any new click or genuine movement wins over a pending correction.
	cancel()
	return true

func check(view:Viewport) -> void:
	if _checks==0: return
	if _window_rect(view)!=_bounds:
		cancel()
		return
	# Only correct an actual native snap to the centre. Viewport input
	# alone can still report the old centre after a successful OS warp.
	if _native_position().distance_squared_to(_bounds.get_center())<=2 \
			and _anchor.distance_squared_to(view.get_visible_rect().get_center())>4.:
		_place(view,_anchor,false)
	_checks-=1
	if _checks==0: cancel()
