extends ScrollContainer
## Fixed-height rows keep the native scrollbar for the entire account history.
## Only rows close to the viewport need labels, buttons, and style resources.

const GAP := 6
var _canvas := Control.new()
var _items: Array
var _row_height: int
var _draw_row: Callable
var _style: StyleBox
var _visible_rows := {}

func populate(items: Array, row_height: int, style: StyleBox, draw_row: Callable) -> void:
	_items = items
	_row_height = row_height
	_draw_row = draw_row
	_style = style
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	follow_focus = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size.y = maxf(0, items.size() * (row_height + GAP) - GAP)
	add_child(_canvas)
	get_v_scroll_bar().value_changed.connect(_scroll_changed)
	resized.connect(_refresh)
	_refresh()

func _scroll_changed(_value: float) -> void:
	_refresh()

func _refresh() -> void:
	var pitch := _row_height + GAP
	var first := maxi(0, floori(float(scroll_vertical) / pitch) - 1)
	var end := mini(_items.size(), ceili((scroll_vertical + size.y) / pitch) + 1)
	for index: int in _visible_rows.keys():
		if index < first or index >= end:
			var old: Panel = _visible_rows[index]
			_canvas.remove_child(old)
			old.queue_free()
			_visible_rows.erase(index)
	for index in range(first, end):
		if _visible_rows.has(index):
			continue
		var row := Panel.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_theme_stylebox_override("panel", _style)
		_canvas.add_child(row)
		row.anchor_right = 1.0
		row.offset_right = 0
		row.offset_top = index * pitch
		row.offset_bottom = row.offset_top + _row_height
		_visible_rows[index] = row
		_draw_row.call(row, _items[index])
