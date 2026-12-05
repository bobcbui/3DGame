extends RefCounted
enum Stage { UNKNOWN, SLUICE, CAVE, PLAN, RESTORED }
const REALM := "huawu_water_archive"
const TITLE := "松涛水工洞"
const HAT := "pine_water_hat"
const TERRACE := Vector2(358.35,-110.7)
const DITCH := Vector2(321,-88)
const GATE := Vector2(378,-90)
const WHEEL := Vector2(375,-96)
const DYER := Vector2(310,-102)
const RACK := Vector2(336,-87.9)
const DOOR := Vector2(854.2,-80.8)
const POND := Vector2(835,-73)
const RADII := Vector2(8.5,8)
const WATER := 7.25
const DAM := Vector2(1,-2.7)
const LEVER := Vector2(-5.9,-3.8)
const SCROLL := Vector2(1,-5.9)
const HINTS := ["从望桥客栈的露台望向水车，或沿新栈道到花田察看干沟。","从花田循木渠到河边，用引藤诀逐档提闸。观察水从哪道槽流出。","水已经打在轮叶上，旧轴仍会打滑。去断松岭松涛瀑侧面的石门找水车图纸。","带旧水车图纸回花坞水车旁，交给木匠复装轮轴。","渠水已入花田。带松枝纹斗笠去栈道晾布架找染娘，可染水纹。"]

static func basin(p: Vector2) -> float:
	return ((p-POND)/RADII).length()

static func seep(p: Vector2,h: float) -> float:
	var r:=basin(p)
	return lerpf(WATER-4.8,h,smoothstep(.30,1.18,r)) if r<1.18 else h

static func photo_path(path: String, after: bool) -> String:
	return "" if path.is_empty() else path.get_basename()+(".water-after.png" if after else ".water-before.png")

static func add_notes(parent: Control, stage: int, path: String) -> void:
	var title:=Label.new()
	title.text="山河志 · 花坞修渠手记"
	parent.add_child(title)
	var info:=Label.new()
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info.text=HINTS[stage]
	parent.add_child(info)
	var row:=HBoxContainer.new()
	parent.add_child(row)
	for after: bool in [false,true]:
		var column:=VBoxContainer.new()
		column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(column)
		var label:=Label.new()
		label.text="渠通花开" if after else "旧轮停水"
		column.add_child(label)
		var file:=photo_path(path,after)
		var img: Image
		if not file.is_empty() and FileAccess.file_exists(file): img=Image.load_from_file(file)
		if img!=null and not img.is_empty():
			var photo:=TextureRect.new()
			photo.name="WaterAfter" if after else "WaterBefore"
			photo.texture=ImageTexture.create_from_image(img)
			photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			photo.custom_minimum_size=Vector2(120,116)
			column.add_child(photo)
			var expand:=Button.new()
			expand.text="查看大图"
			expand.name="OpenWaterAfter" if after else "OpenWaterBefore"
			expand.pressed.connect(show_photo.bind(parent,path,after))
			column.add_child(expand)
		else:
			var note:=Label.new()
			note.text="未留影" if not after and stage==Stage.RESTORED else "可在客栈露台留影"
			column.add_child(note)

static func show_photo(parent: Control,path: String,after: bool) -> void:
	var dialog:=AcceptDialog.new()
	dialog.name="WaterworksPhoto"
	parent.add_child(dialog)
	var column:=VBoxContainer.new()
	dialog.add_child(column)
	var photo:=TextureRect.new()
	photo.name="FullPhoto"
	photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.size_flags_vertical=Control.SIZE_EXPAND_FILL
	column.add_child(photo)
	var tabs:=HBoxContainer.new()
	column.add_child(tabs)
	for phase: bool in [false,true]:
		var source:=photo_path(path,phase)
		if not FileAccess.file_exists(source): continue
		var choose:=Button.new()
		choose.text="修复后" if phase else "修复前"
		var present:=func():
			var img:=Image.load_from_file(source)
			if img!=null and not img.is_empty(): photo.texture=ImageTexture.create_from_image(img)
			dialog.title="花坞修渠 · "+choose.text
		choose.pressed.connect(present)
		tabs.add_child(choose)
		if phase==after: present.call()
	dialog.confirmed.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(860,565).min(parent.get_window().size-Vector2i(32,32)))
