extends Button
## Shared square frame for skill and food art. Keep the binding visible even
## while cooldowns, combo counters and stack counts change.
const Style:=preload("res://games/princess/estate_ui_style.gd")
var art:Texture2D
var key_label:=""
var accent:=Style.JADE
static var _keycap:=Style.surface(Color("081526f2"),Color("d1eaff7d"),5,Vector2.ZERO)
static var _glow:=_make_glow()

static func _make_glow() -> GradientTexture2D:
	var radial:=GradientTexture2D.new()
	radial.width=64
	radial.height=64
	radial.fill=GradientTexture2D.FILL_RADIAL
	radial.fill_from=Vector2(.5,.5)
	radial.fill_to=Vector2(1.,.5)
	radial.gradient=Gradient.new()
	radial.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	return radial

func setup(key:Key) -> void:
	key_label=OS.get_keycode_string(key)
	focus_mode=FOCUS_NONE
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	custom_minimum_size=Vector2(48,64)
	size_flags_horizontal=SIZE_EXPAND_FILL
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	Style.hud_button_skin(self)

func draw_art(tint:Color=Color.WHITE,extent:float=1.) -> void:
	if not art: return
	var side:=floorf((minf(size.x,size.y)-5.)*extent)
	var center:=(size*.5-Vector2(2,2)).round()
	draw_texture_rect(_glow,Rect2(Vector2.ZERO,size),false,Color(accent,.4*tint.a))
	draw_texture_rect(art,Rect2((center-Vector2.ONE*(side*.5)).round(),Vector2.ONE*side),false,tint)

func draw_key() -> void:
	var cap:=Rect2(size-Vector2(22,22),Vector2(21,21))
	draw_style_box(_keycap,cap)
	draw_string(get_theme_default_font(),cap.position+Vector2(0,16),key_label,HORIZONTAL_ALIGNMENT_CENTER,cap.size.x,15,Style.PAPER)

func draw_value(value:String,offset:Vector2,points:int,tint:Color) -> void:
	var font:=get_theme_default_font()
	draw_string_outline(font,offset,value,HORIZONTAL_ALIGNMENT_LEFT,-1,points,4,Style.INK)
	draw_string(font,offset,value,HORIZONTAL_ALIGNMENT_LEFT,-1,points,tint)
