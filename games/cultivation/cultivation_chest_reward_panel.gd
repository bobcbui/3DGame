extends PanelContainer
## Compact, non-interactive receipt for the latest boss chest drop.

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Glyphs := preload("res://games/cultivation/cultivation_ui_glyphs.gd")
const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const DISPLAY_SECONDS := 6.5

var _icon_frame: PanelContainer
var _icon: TextureRect
var _title: Label
var _quality_frame: PanelContainer
var _quality: Label
var _result: Label
var _marks: Label
var _comparison: Label
var _timer: Timer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_icon_frame = PanelContainer.new()
	_icon_frame.custom_minimum_size = Vector2(44, 44)
	_icon_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_icon_frame)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_frame.add_child(_icon)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 3)
	row.add_child(body)
	var caption := _line("", 12, UiStyle.MUTED)
	caption.text = "宝匣战利品"
	body.add_child(caption)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 7)
	body.add_child(heading)
	_quality_frame = PanelContainer.new()
	_quality_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(_quality_frame)
	_quality = _line("ChestRewardQuality", 13, UiStyle.GOLD)
	_quality.autowrap_mode = TextServer.AUTOWRAP_OFF
	_quality_frame.add_child(_quality)
	_title = _line("ChestRewardTitle", 18, UiStyle.PAPER)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	_result = _line("ChestRewardResult", 14, UiStyle.PAPER)
	body.add_child(_result)
	_marks = _line("ChestRewardMarks", 14, UiStyle.JADE)
	body.add_child(_marks)
	_comparison = _line("ChestRewardComparison", 12, UiStyle.MUTED)
	body.add_child(_comparison)
	_timer = Timer.new()
	_timer.name = "ChestRewardTimer"
	_timer.one_shot = true
	_timer.ignore_time_scale = true
	_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.timeout.connect(hide)
	add_child(_timer)
	hide()

func show_receipt(realm: String, receipt: Dictionary, held_weapon: String) -> void:
	var id := str(receipt.get("item", ""))
	if not Data.Wishes.TOKEN_NAMES.has(realm) or not Data.ITEMS.has(id):
		return
	var entry: Array = Data.ITEMS[id]
	var weapon := Data.Equipment.WEAPONS.has(id)
	var duplicate := bool(receipt.get("duplicate", false))
	var quality := Data.Equipment.quality(id) if weapon else {"name": "外观", "color": UiStyle.JADE}
	var tint: Color = quality.color
	add_theme_stylebox_override("panel", UiStyle.panel(Color("152522f5"), Color(tint, 0.48), Vector2(10, 8)))
	_icon_frame.add_theme_stylebox_override("panel", UiStyle.surface(Color(tint, 0.12), Color(tint, 0.65), 6, Vector2(7, 7)))
	_icon.texture = Glyphs.get_icon("weapon" if weapon else "wardrobe")
	_icon.modulate = tint
	_quality_frame.add_theme_stylebox_override("panel", UiStyle.surface(Color(tint, 0.12), Color(tint, 0.49), 4, Vector2(5, 1)))
	_quality.text = quality.name
	_quality.add_theme_color_override("font_color", tint)
	_title.text = str(entry[0])
	_title.add_theme_color_override("font_color", tint)
	if duplicate:
		_result.text = "重复掉落折为 %d 灵石" % int(receipt.get("stones", 0))
	else:
		_result.text = "已收入背包 · B" if weapon else "已收入衣橱 · Y"
	_marks.text = "%s +1 · 现有 %d 枚" % [Data.Wishes.TOKEN_NAMES[realm], int(receipt.get("balance", 0))]
	_comparison.visible = weapon and not duplicate and held_weapon != id and Data.Equipment.WEAPONS.has(held_weapon)
	if _comparison.visible:
		var held := Data.Equipment.weapon(held_weapon)
		var found := Data.Equipment.weapon(id)
		var damage := roundi(float(found.damage) - float(held.damage))
		var interval := float(found.interval) - float(held.interval)
		_comparison.text = "较手持 · 普攻 %+d · 间隔 %+.2f 秒" % [damage, interval]
	show()
	_timer.start(DISPLAY_SECONDS)

func _line(id: String, points: int, tint: Color) -> Label:
	var text := Label.new()
	if not id.is_empty():
		text.name = id
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_color_override("font_color", tint)
	text.add_theme_font_size_override("font_size", points)
	return text
