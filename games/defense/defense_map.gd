extends Control

signal pad_selected(index: int)

const Board := preload("res://games/defense/defense_board.gd")
const Rule := preload("res://games/defense/defense_rules.gd")
const WORLD_BOUNDS := Rect2(-22, -18, 44, 38)
const PAD_SIZE := Vector2(31, 25)
const PAD_OFFSETS := {0: Vector2(-4, -2), 2: Vector2(4, 0), 1: Vector2(-4, -1),
	3: Vector2(3, 3), 7: Vector2(-4, 1), 8: Vector2(4, -1)}
const CORAL := Color("#fa9c81")
const GOLD := Color("#dbb084")
const MINT := Color("#a3edcb")
const FONT := preload("res://assets/ui_font.ttc")
const RELAY_CAPTION_OFFSETS := [Vector2(12, -8), Vector2(12, 19), Vector2(-48, 17)]

var _pads: Array[Button] = []
var _player := Vector2.ZERO
var _forward := Vector2.UP
var _active_relay := 0
var _enemies := PackedVector2Array()

func _ready() -> void:
	custom_minimum_size = Vector2(620, 476)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in Board.PADS.size():
		var pad := Button.new()
		pad.name = "DefenseMapPad%d" % (i + 1)
		pad.text = "%02d" % (i + 1)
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
		var trap = traps.get(i)
		var occupied := trap != null
		var contents := "%s · %d 阶" % [Rule.TRAPS[trap.kind].title, trap.tier] if occupied else "空闲"
		pad.tooltip_text = "建造位 %02d · %s" % [i + 1, contents]
		var state := (2 if i == selected else 0) + int(occupied)
		if pad.get_meta("pad_state", -1) == state:
			continue
		pad.set_meta("pad_state", state)
		var tint := MINT if occupied else (GOLD if i == selected else Color("#294b53"))
		var skin := StyleBoxFlat.new()
		skin.bg_color = tint
		skin.border_color = Color("#ffe2a1") if i == selected else (MINT if occupied else Color("#678482"))
		skin.set_border_width_all(3 if i == selected else 1)
		skin.set_corner_radius_all(6)
		skin.set_content_margin_all(2)
		var hover: StyleBoxFlat = skin.duplicate()
		hover.bg_color = tint.lightened(0.18)
		pad.add_theme_stylebox_override("normal", skin)
		pad.add_theme_stylebox_override("hover", hover)
		pad.add_theme_stylebox_override("pressed", hover)
		var ink := Color("#172e31") if i == selected or occupied else Color("#f2ecdc")
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			pad.add_theme_color_override(color_name, ink)
	_layout()

func track_enemies(positions: PackedVector2Array) -> void:
	if positions != _enemies:
		_enemies = positions
		queue_redraw()

func _plot() -> Rect2:
	var available := size - Vector2(48, 45)
	var scale_factor := minf(available.x / WORLD_BOUNDS.size.x, available.y / WORLD_BOUNDS.size.y)
	var extent := WORLD_BOUNDS.size * scale_factor
	return Rect2((size - extent) * 0.5, extent)

func _project(point: Vector2) -> Vector2:
	var plot := _plot()
	return plot.position + (point - WORLD_BOUNDS.position) / WORLD_BOUNDS.size * plot.size

func _layout() -> void:
	for i in _pads.size():
		var pad := _pads[i]
		pad.size = PAD_SIZE
		pad.position = _project(Board.PADS[i]) + Vector2(PAD_OFFSETS.get(i, Vector2.ZERO)) - pad.size * 0.5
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
	draw_polyline(road, Color("#1a3038"), 12.0, true)
	draw_polyline(road, Color("#bb9e72"), 5.0, true)
	for i in range(1, road.size()):
		var forward := road[i-1].direction_to(road[i])
		var center := (road[i-1] + road[i]) * 0.5
		var side := forward.orthogonal() * 3.7
		draw_polyline(PackedVector2Array([center - forward*2.6 + side, center + forward*2.6,
			center - forward*2.6 - side]), Color("#fff0cb"), 1.8, true)
	var entry := road[0]
	_diamond(entry, 8.0, CORAL)
	draw_string(FONT, entry + Vector2(14, 2), "军团入口", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, CORAL)
	for i in Board.RELAY_STEPS.size():
		var point := road[Board.RELAY_STEPS[i]]
		var active := i == _active_relay
		var tint := MINT if active else (Color("#aa8080") if i < _active_relay else Color("#acc3ca"))
		draw_circle(point, 8.0, Color("#14272c"), true, -1, true)
		draw_arc(point, 7.0, 0, TAU, 24, tint, 2.4, true)
		if active:
			draw_circle(point, 3.6, MINT, true, -1, true)
		elif i < _active_relay:
			draw_line(point-Vector2(3,3), point+Vector2(3,3), tint, 2)
		draw_string(FONT, point + RELAY_CAPTION_OFFSETS[i], Board.RELAY_LABELS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)
	for target in _enemies:
		var center := _project(target)
		_diamond(center, 5.8, Color("#402d33"))
		_diamond(center, 4.0, CORAL)
	var position_on_map := _project(_player.clamp(WORLD_BOUNDS.position, WORLD_BOUNDS.end))
	var side := _forward.orthogonal() * 5.5
	draw_colored_polygon(PackedVector2Array([position_on_map + _forward * 10.0,
		position_on_map - _forward * 5.0 + side, position_on_map - _forward * 5.0 - side]), Color("#eafff7"))

func _diamond(center: Vector2, radius: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center + Vector2.UP * radius, center + Vector2.RIGHT * radius,
		center + Vector2.DOWN * radius, center + Vector2.LEFT * radius]), tint)
