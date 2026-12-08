extends ColorRect

const Room := preload("res://games/harbor/harbor_room.gd")
var _address: LineEdit
var _detail: Label
var _members: Label
var _host: Button
var _join: Button
var _leave: Button
var _copy: Button

func setup(game, room: Room) -> void:
	name = "HarborLan"
	color = Color("0b1c25cd")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := VBoxContainer.new()
	panel.custom_minimum_size.x = 405
	panel.add_theme_constant_override("separation", 12)
	panel.add_child(game.label("潮汐港 · 局域网同游", 25, game.IVORY))
	_detail = game.label("", 14, game.MINT)
	panel.add_child(_detail)
	_address = LineEdit.new()
	_address.placeholder_text = "房主分享的地址 · 192.168.1.20:29763"
	_address.max_length = 180
	panel.add_child(_address)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	_host = game.button("创建房间", "", func(): show_status(room.host()), true)
	_join = game.button("加入房间", "", func(): show_status(room.join(_address.text)))
	_copy = game.button("复制地址", "", func(): DisplayServer.clipboard_set(room.address))
	_leave = game.button("离开房间", "", room.leave)
	for control: Button in [_host, _join, _copy, _leave]:
		row.add_child(control)
	panel.add_child(row)
	_members = game.label("", 15, game.FADED)
	panel.add_child(_members)
	panel.add_child(game.button("返回游戏 · F6", "", game.show_room.bind(false)))
	center.add_child(game._card(panel))
	refresh(room)
	hide()

func refresh(room: Room) -> void:
	var solo := room.mode == Room.Mode.SOLO
	_host.visible = solo
	_join.visible = solo
	_copy.visible = room.mode == Room.Mode.HOST
	_leave.visible = not solo
	_address.editable = solo
	if not solo:
		_address.text = room.address
	_detail.text = ["创建房间或输入房主分享的地址", "将地址分享给同网的好友", "正在加入潮汐港…",
		"已加入潮汐港，可在同一地图自由探索"][room.mode]
	var names: PackedStringArray = []
	for peer: int in room.members:
		var name_tag := str(room.members[peer].appearance.name) + (" · 房主" if peer == 1 else "")
		var seat := room.assignment(peer)
		if not seat.is_empty():
			var vehicle := "快艇" if str(seat.vehicle).begins_with("Tidefin") else "汽车"
			name_tag += " · " + vehicle + ("驾驶位" if seat.driver else "副座")
		names.append(name_tag)
	_members.text = "\n".join(names)
	_members.visible = not names.is_empty()

func show_status(text: String) -> void:
	if not text.is_empty():
		_detail.text = text
