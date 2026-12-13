extends "res://games/cultivation/cultivation_hud_slot.gd"
## Keep the shared cooldown, icons and click behavior.
const Style := preload("res://games/princess/estate_ui_style.gd")

func setup(key: String, cast: Callable) -> void:
	super.setup(key,cast)
	_key.add_theme_font_size_override("font_size",14)
	_key.add_theme_color_override("font_color",Style.MUTED)
	_key.add_theme_constant_override("outline_size",0)
	_caption.add_theme_color_override("font_color",Style.PAPER)
	_caption.add_theme_constant_override("outline_size",0)
	_cooldown.add_theme_color_override("font_outline_color",Style.INK)
	_glow.self_modulate.a = .56

func _apply_skin() -> void:
	var base := Style.HUD_GLASS.lerp(_tint,.06)
	for state: String in ["normal","hover","pressed"]:
		var fill := base if state=="normal" else base.lightened(.15) if state=="hover" else base.darkened(.24)
		var edge := Color(_tint,.50) if state=="normal" else _tint
		var box := Style.surface(fill,edge,13,Vector2.ZERO)
		box.shadow_color = Color("02081f40")
		box.shadow_size = 4
		add_theme_stylebox_override(state,box)

func _draw() -> void:
	var ready := _remaining <= 0.0 and _glow.visible
	var ratio := clampf(1.0 - _remaining/maxf(_duration,.001),0.0,1.0)
	var a := Vector2(15,size.y-2.5)
	var b := Vector2(size.x-15,a.y)
	draw_line(a,b,Color(Style.ACCENT,.16),2.0)
	if ready or _remaining > 0.0:
		draw_line(a,a.lerp(b,ratio),_tint,2.0,true)
