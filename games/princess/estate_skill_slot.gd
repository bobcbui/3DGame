extends "res://games/princess/estate_bar_button.gd"
## Icons use combat IDs, so swapping two keys also moves their cooldowns.
const Combat:=preload("res://games/princess/princess_combat.gd")
const ICON_ROOT:="res://games/princess/assets/skill_icons/"
const SETS:=["sword","staff","bow"]
const COLORS:=[Color("ffca74"),Color("a98aff"),Color("41eac9")]
static var _icons:Dictionary[String,Texture2D]={}
var _weapon:=-1
var _slot:=-1
var _seconds:=0.
var _duration:=1.
var _auto:=false
var _repeating:=false
var aiming:=false
static var _aim_frame:=_aim_skin()

static func _aim_skin() -> StyleBoxFlat:
	var frame:=Style.surface(Color.TRANSPARENT,Style.JADE,10,Vector2.ZERO)
	frame.set_border_width_all(3)
	frame.shadow_color=Color("5cf7db76")
	frame.shadow_size=5
	return frame
var _step:=0

static func icon_for(weapon:int,slot:int) -> Texture2D:
	var family:String="support" if slot>=5 and slot<10 else SETS[weapon]
	var path:="%s%s_%d.svg"%[ICON_ROOT,family,slot]
	if not _icons.has(path):
		if ResourceLoader.exists(path):
			_icons[path]=load(path)
		else:
			# Also allow running a fresh source checkout before its first editor import.
			var svg:=Image.new()
			if svg.load_svg_from_string(FileAccess.get_file_as_string(path))!=OK:
				push_error("Invalid skill icon: "+path)
				return null
			_icons[path]=ImageTexture.create_from_image(svg)
	return _icons[path]

func setup(key:Key) -> void:
	super.setup(key)
	name="Skill"+key_label

func show_skill(combat:Combat,slot:int,preview:=-1) -> void:
	var changed:=_weapon!=combat.equipped or _slot!=slot
	if changed:
		_weapon=combat.equipped
		_slot=slot
		art=icon_for(_weapon,slot)
		accent=COLORS[_weapon]
		if slot>=5 and slot<10: accent=Style.JADE
		if Combat.is_fire(_weapon,slot): accent=Color("ff7438")
		var entry:=combat.skill(slot)
		_duration=entry[1]
		tooltip_text="%s · %s　冷却 %.1f 秒"%[key_label,entry[0],_duration]
		if slot==Combat.Skill.NORMAL:
			tooltip_text+="\n普攻 · 可对空释放，锁定后切换自动攻击"
			if _weapon==Combat.Weapon.SWORD: tooltip_text+="\n连续三击，第三击同时斩中前方扇形内的敌人"
		if slot>=10: tooltip_text+="\n"+Combat.EXTRA_TIPS[_weapon][slot-10]
		if Combat.is_fire(_weapon,slot): tooltip_text+="\n命中后灼烧 3 秒，每秒追加一次伤害"
		if Combat.AreaPreview.PATTERNS[_weapon].has(slot): tooltip_text+="\n松开释放 · 按住半秒连放 · 右键取消"
		else: tooltip_text+="\n长按连放 · 松开停止"
	var basic:=slot==Combat.Skill.NORMAL
	var left:=0. if basic else combat.remaining(slot)
	var running:=basic and combat.automatic
	var held:=combat.held_slot==slot and combat.repeating()
	var step:=combat.blade_step if basic and _weapon==Combat.Weapon.SWORD else 0
	if not changed and aiming==(slot==preview) and left==_seconds and running==_auto and step==_step and held==_repeating: return
	aiming=slot==preview
	_seconds=left
	_auto=running
	_repeating=held
	_step=step
	queue_redraw()

func _draw() -> void:
	if not art: return
	draw_art(Color("8294a9b0") if _seconds>0 else Color.WHITE)
	var center:=(size*.5).floor()
	if _seconds>0:
		var radius:=minf(size.x,size.y)*.41
		draw_circle(center,radius,Color("081526a6"),true,-1.,true)
		draw_arc(center,radius,-PI*.5,TAU*(_seconds/_duration)-PI*.5,44,accent,2.5,true)
		var timer:="%.1f"%_seconds if _seconds<10. else str(ceili(_seconds))
		var width:=get_theme_default_font().get_string_size(timer,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
		draw_value(timer,center+Vector2(-width*.5,5).round(),19,Color.WHITE)
	if _repeating: draw_value("连放",Vector2(5,16),12,Style.JADE)
	elif _auto: draw_value("自动",Vector2(5,16),12,Style.JADE)
	if _step>0:
		var count:=Combat.SWORD_CHAIN.size()
		var width:=(size.x-30.-(count-1)*2.)/count
		for i in count:
			draw_rect(Rect2(5.+(width+2.)*i,size.y-8.,width,4.),Style.GOLD if i<_step else Color("507183"))
	if aiming: draw_style_box(_aim_frame,Rect2(Vector2.ZERO,size))
	draw_key()
