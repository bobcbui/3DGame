extends Button
## One control shared by the in-world belt and the assignment row in the bag.
const Style := preload("res://games/princess/estate_ui_style.gd")
const Craft := preload("res://games/princess/estate_crafting.gd")
var item := ""
var amount := -1
var selected := false
var _key := ""
var _art: Texture2D

func setup(index: int, action: Callable) -> void:
	_key = str(index + 1)
	name = "Slot" + _key
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	size_flags_horizontal = SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(47, 60)
	pressed.connect(action)
	for state: String in ["normal", "hover", "pressed"]:
		var bg := Style.HUD_GLASS if state == "normal" else Color("2b4164")
		var edge := Style.EDGE if state == "normal" else Style.HUD_LIGHT
		add_theme_stylebox_override(state, Style.surface(bg, edge, 11, Vector2.ZERO))

func show_item(id: String, quantity: int, active: bool) -> void:
	if id == item and quantity == amount and selected == active: return
	item = id
	amount = quantity
	selected = active
	_art = art(id)
	tooltip_text = "%s  ·  %s" % [_key, Craft.NAMES[id]]
	if not id.is_empty(): tooltip_text += "  × %d" % quantity
	queue_redraw()

func _draw() -> void:
	if not _art: return
	if selected:
		draw_style_box(_selected_skin, Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	var available := item.is_empty() or amount > 0
	var center := size * .5
	draw_texture_rect(_art, Rect2(center - Vector2(16, 16), Vector2(32, 32)), false,
		Color.WHITE if available else Color("9daac096"))
	draw_string(font, Vector2(6, 16), _key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.JADE if selected else Style.MUTED)
	if not item.is_empty():
		var value := str(amount) if amount <= 9999 else "%d万+" % (amount / 10000)
		var baseline := Vector2(size.x - 5 - font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, size.y - 5)
		draw_string_outline(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Style.INK)
		draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.PAPER if available else Style.MUTED)

static var _selected_skin := _selection()
static var _icons: Dictionary[String, Texture2D] = {}

static func _selection() -> StyleBoxFlat:
	var style := Style.surface(Color("225959ed"), Style.JADE, 11, Vector2.ZERO)
	style.set_border_width_all(2)
	style.shadow_color = Color("75f8d24a")
	style.shadow_size = 4
	return style

# 32-unit pictograms, rendered once at twice the HUD display resolution.
const HANDLE := '<path d="M5 28L23 10" stroke="#9a5933" stroke-width="5"/><path d="M5 27L23 9" stroke="#fac37e" stroke-width="2.8"/>'
const SYMBOLS := {
	"": '<path fill="#f5d3b0" d="M9 26L4 16Q3 12 7 14L11 18L8 7Q8 4 11 5L15 14L14 4Q15 1 18 4L19 14L21 6Q23 3 25 7L23 16L26 12Q29 10 29 14L24 25L19 29L12 29Z"/><path d="M11 18Q17 16 18 22" stroke="#ba7a58" fill="none"/>',
	"wood": '<path fill="#ae673b" d="M3 17L19 3Q27 2 30 12L14 28Z"/><path d="M7 18L22 5M14 22L28 10" stroke="#f6bb66"/><ellipse fill="#ffd48b" cx="9" cy="22" rx="7" ry="7"/><circle cx="9" cy="22" r="3.6" fill="none" stroke="#bd7c46"/>',
	"plank": '<path fill="#c98146" d="M2 20L21 5L30 9V15L11 29L2 26Z"/><path fill="#ffd998" d="M2 20L21 5L30 9L11 24Z"/><path d="M11 24V29M9 19L20 11" stroke="#ad6738"/>',
	"iron_ore": '<path fill="#837280" d="M2 23L6 13L17 4L26 9L30 22L18 28L6 27Z"/><path fill="#ffb57e" d="M6 13L17 4L21 11L12 18ZM14 26L17 19L26 14L27 21Z"/><path d="M9 12L16 7" stroke="#ffe5bf"/>',
	"fruit": '<path fill="#f05b52" stroke="#671f40" d="M15 11C-1 4 1 25 12 29L16 28Q24 32 28 18Q29 6 15 11Z"/><path fill="#b83048" d="M5 20Q10 26 17 24Q25 23 28 15Q27 25 21 28L16 27L12 28Q8 27 5 20Z"/><path d="M15 13Q15 6 11 4" stroke="#b56f32" stroke-width="2.4" fill="none"/><path fill="#84dc77" d="M15 10Q16 1 28 3Q24 12 15 10Z"/><path d="M16 9L24 5M11 13Q8 13 8 17" stroke="#ffefba" fill="none" stroke-width="1.8"/>',
	"bread": '<path fill="#cd732c" stroke="#633324" d="M3 19C4 12 14 4 22 5Q30 6 30 14C28 23 14 31 6 27Q1 25 3 19Z"/><path fill="#ffc265" d="M3 18Q12 4 23 6Q29 7 27 13C24 20 13 26 6 24Q2 23 3 18Z"/><path d="M8 13Q12 13 14 19M14 9Q18 9 20 15M20 7Q24 7 25 11" stroke="#b8642c" fill="none" stroke-width="2.6"/><path d="M8 14Q11 15 12 19M14 10Q17 11 18 15M20 8Q23 9 23 11" stroke="#fff2b9" fill="none" stroke-width="2.1"/>',
	"pie": '<path fill="#d58338" stroke="#703545" d="M2 14L30 14L27 23Q16 31 5 23Z"/><ellipse cx="16" cy="14" rx="14" ry="9" fill="#ffcc6b"/><ellipse cx="16" cy="14" rx="11.7" ry="6.8" fill="#c83258"/><path d="M7 10L22 20M15 7L27 15M5 15L17 7M10 20L25 10" stroke="#ffdc8b" stroke-width="2.5"/><path d="M5 18Q15 26 27 18" stroke="#fff1bc" stroke-width="1.4" fill="none"/><path fill="#5bd88b" d="M16 8Q8 9 8 2Q15 1 16 8ZM16 8Q17 2 24 3Q24 8 16 8Z"/>',
	"sapling": '<path fill="#79c879" d="M17 20Q4 22 2 8Q15 6 17 20Z"/><path fill="#bcef70" d="M16 15Q15 2 29 3Q30 16 16 15Z"/><path d="M16 28V17L23 10M16 20L9 14" fill="none" stroke="#63bb7c" stroke-width="2.6"/>',
	"glass": '<path fill="#61b9cf" d="M4 10L17 3L28 10L28 23L16 29L4 22Z"/><path fill="#adf5ff" d="M4 10L17 3L28 10L16 17Z"/><path d="M16 17V28M8 15L13 23M19 22L23 17" stroke="#d5ffff"/>',
	"pickaxe": HANDLE + '<path fill="#e6aa68" d="M8 5Q25 1 28 24L20 15L16 11Z"/><path d="M15 6L21 9L25 15" fill="none" stroke="#ffda8d"/>',
	"axe": HANDLE + '<path fill="#9dcbe1" d="M14 7L22 3L29 11L25 23Q15 20 12 14Z"/><path d="M14 15Q17 19 25 22" stroke="#e6f8ff" stroke-width="3" fill="none"/>',
	"spade": HANDLE + '<path fill="#87c8c0" d="M15 12Q20 4 30 3Q29 13 21 18Z"/><path d="M18 15L26 7" stroke="#bff9dc"/>',
	"shovel": HANDLE + '<path fill="#a5c8de" d="M11 11L22 2Q32 3 30 12L22 21Z"/><path d="M17 14L25 6" stroke="#f4f7ff" stroke-width="3"/>',
	"torch": '<path fill="#c38848" d="M9 14H23L18 30H14Z"/><path fill="#ff974c" d="M10 16Q4 9 13 5L12 9L17 1Q25 9 22 16Z"/><path fill="#fff690" d="M13 15L17 7L20 15Z"/><path d="M10 18H22" stroke="#fbe198" stroke-width="3"/>',
	"bow": '<path d="M6 4L27 25" stroke="#c1efff"/><path d="M6 4Q11 19 13 18Q13 21 27 25" fill="none" stroke="#eeb65c" stroke-width="4"/><path d="M8 24L24 8L23 14M24 8L18 9" fill="none" stroke="#99f1fc" stroke-width="2.4"/>',
	"arrow": '<path d="M5 28L25 8" stroke="#fbd690" stroke-width="2.5"/><path fill="#9ff4ff" d="M15 9L30 2L24 17L21 12ZM4 22L11 17L14 21L10 28Z"/>',
	"knife": HANDLE + '<path fill="#b9e8ff" d="M10 16L29 3L26 13L16 22Z"/><path d="M8 14L18 24" stroke="#ffcf76" stroke-width="3"/>',
}
const STONES := {"soil":"c9905d", "stone":"9caab4", "coal":"526080", "brick":"ca7159"}

static func art(id: String) -> Texture2D:
	if _icons.has(id): return _icons[id]
	var shape: String = SYMBOLS.get(id, "")
	if id in ["coin","seed","grain","hen","egg","flour"]:
		var tint: String = {"coin":"ffd655","seed":"98c656","grain":"eeb454","hen":"cb7134","egg":"fff6de","flour":"e9d3aa"}[id]
		shape = '<ellipse cx="16" cy="17" rx="12" ry="10" fill="#%s"/><path d="M10 16L13 12M16 16L19 12M22 16L25 12" stroke="#fff5cd" stroke-width="2"/>' % tint
		if id in ["seed","grain"]: shape += SYMBOLS.sapling
		if id=="hen": shape += '<circle cx="20" cy="9" r="6" fill="#fff1d3"/><circle cx="22" cy="8" r="1.5"/><path d="M25 8L31 11L25 12" fill="orange"/>'
		if id=="egg": shape = '<ellipse cx="16" cy="16" rx="9" ry="13" fill="#fff6de"/>'
	if STONES.has(id):
		var tint := Color(STONES[id])
		shape = '<path fill="#%s" d="M3 11L15 4L29 10V23L17 29L3 23Z"/><path fill="#%s" d="M3 11L15 4L29 10L17 17Z"/><path fill="#%s" d="M17 17L29 10V23L17 29Z"/>' % [
			tint.to_html(false), tint.lightened(.36).to_html(false), tint.darkened(.26).to_html(false)]
		if id == "brick": shape += '<path d="M3 17L17 23L29 17M10 14V20M22 20V26" stroke="#ffd9ba" fill="none"/>'
		if id == "soil": shape += '<path fill="#a3d774" d="M3 11L15 4L29 10L17 17Z"/>'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 32 32"><g stroke="#17253a" stroke-width="1.25" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % shape
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	_icons[id] = ImageTexture.create_from_image(image)
	return _icons[id]
