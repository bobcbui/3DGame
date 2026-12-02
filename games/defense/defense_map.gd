extends Control

signal pad_selected(index: int)

const Board := preload("res://games/defense/defense_board.gd")
const WORLD_BOUNDS := Rect2(-22, -18, 44, 38)
const PAD_SIZE := Vector2(28, 25)
const GOLD := Color("#dbb084")
const MINT := Color("#a3edcb")
const FONT := preload("res://assets/ui_font.ttc")
const RELAY_CAPTION_OFFSETS := [Vector2(12, -8), Vector2(12, 19), Vector2(-48, 17)]

var _pads: Array[Button] = []
var _player := Vector2.ZERO
var _forward := Vector2.UP
var _active_relay := 0

func _ready() -> void:
	custom_minimum_size = Vector2(510, 382)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in Board.PADS.size():
		var pad := Button.new()
		pad.name = "DefenseMapPad%d" % (i + 1)
		pad.text = str(i + 1)
		pad.add_theme_font_override("font", FONT)
		pad.add_theme_font_size_override("font_size", 13)
		pad.pressed.connect(pad_selected.emit.bind(i))
		add_child(pad)
		_pads.append(pad)
	resized.connect(_layout)
	_layout()

func show_board(selected: int, traps: Dictionary, player: Vector3, yaw: float, active_relay: int) -> void:
	_player = Vector2(player.x, player.z)
	_forward = Vector2(-sin(yaw), -cos(yaw))
	_active_relay = active_relay
	for i in _pads.size():
		var pad := _pads[i]
		var tint := MINT if i == selected else (GOLD.darkened(0.43) if traps.has(i) else Color("#285052"))
		var skin := StyleBoxFlat.new()
		skin.bg_color = tint
		skin.border_color = MINT if i == selected else Color("#678482")
		skin.set_border_width_all(1)
		skin.set_corner_radius_all(6)
		skin.set_content_margin_all(2)
		var hover: StyleBoxFlat = skin.duplicate()
		hover.bg_color = tint.lightened(0.18)
		pad.add_theme_stylebox_override("normal", skin)
		pad.add_theme_stylebox_override("hover", hover)
		pad.add_theme_stylebox_override("pressed", hover)
		var ink := Color("#132e2b") if i == selected else Color("#fff3df")
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			pad.add_theme_color_override(state, ink)
		pad.tooltip_text = "建造位 %02d · %s" % [i + 1, "已有机关" if traps.has(i) else "空闲"]
	_layout()

func _plot() -> Rect2:
	return Rect2(Vector2(22, 21), size - Vector2(44, 43))

func _project(point: Vector2) -> Vector2:
	var plot := _plot()
	return plot.position + (point - WORLD_BOUNDS.position) / WORLD_BOUNDS.size * plot.size

func _layout() -> void:
	for i in _pads.size():
		_pads[i].position = _project(Board.PADS[i]) - PAD_SIZE * 0.5
		_pads[i].size = PAD_SIZE
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#12232c"))
	var plot := _plot()
	draw_rect(plot, Color("#213c43"))
	for i in range(1, 8):
		var offset := plot.size * (float(i) / 8.0)
		draw_line(plot.position + Vector2(offset.x, 0), Vector2(plot.position.x + offset.x, plot.end.y), Color("#365358"), 1.0)
		draw_line(plot.position + Vector2(0, offset.y), Vector2(plot.end.x, plot.position.y + offset.y), Color("#365358"), 1.0)
	var road := PackedVector2Array()
	for point: Vector2 in Board.PATH:
		road.append(_project(point))
	draw_polyline(road, Color("#543f39"), 14.0, true)
	draw_polyline(road, GOLD, 6.0, true)
	for i in Board.RELAY_STEPS.size():
		var point := _project(Board.PATH[Board.RELAY_STEPS[i]])
		var tint := MINT if i == _active_relay else Color("#849fa7")
		draw_circle(point, 8.0, tint)
		draw_circle(point, 4.5, Color("#183038"))
		draw_string(FONT, point + RELAY_CAPTION_OFFSETS[i], Board.RELAY_LABELS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)
	var position_on_map := _project(_player.clamp(WORLD_BOUNDS.position, WORLD_BOUNDS.end))
	var side := _forward.orthogonal() * 5.5
	draw_colored_polygon(PackedVector2Array([position_on_map + _forward * 10.0,
		position_on_map - _forward * 5.0 + side, position_on_map - _forward * 5.0 - side]), Color("#eafff7"))
