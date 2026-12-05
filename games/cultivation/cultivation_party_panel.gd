extends "res://scripts/interface.gd"

const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")

signal host_requested(port: int)
signal join_requested(address: String)
signal leave_requested
signal copy_requested(address: String)

const Address := preload("res://games/cultivation/cultivation_party_address.gd")
const DEFAULT_PORT := Address.DEFAULT_PORT
const GOLD := Color("e7c68d")
const PAPER := Color("f1e6cd")
const SAGE := Color("b2cdc2")
const SURFACE := Color("172f26")
const EDGE := Color("756c50")
const CAPTIONS := {
	"offline": "未连接",
	"connecting": "正在连接",
	"host": "已创建房间",
	"guest": "已加入房间",
}
const LEAVE_CAPTIONS := {"connecting": "取消连接", "host": "关闭房间", "guest": "离开房间"}

var _mode := "offline"
var _tab := "队伍"
var _tab_buttons: Dictionary = {}
var _guidance: Label
var _last_port := DEFAULT_PORT
var _last_address := ""
var _shown_endpoints: Array[String] = []
var _shown_members: Array = []
var _links: Array[Dictionary] = []
var _status: Label
var _message: Label
var _endpoint: Label
var _leave: Button
var _forms: HBoxContainer
var _port: LineEdit
var _address: LineEdit
var _interface_row: HBoxContainer
var _interface: OptionButton
var _port_hint: Label
var _host: Button
var _join: Button
var _room: HBoxContainer
var _address_card: PanelContainer
var _addresses: VBoxContainer
var _roster_card: PanelContainer
var _roster_title: Label
var _members: VBoxContainer

func setup(info: Dictionary) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	add_child(body)
	var tabs := HBoxContainer.new()
	body.add_child(tabs)
	for title: String in ["队伍", "邀请"]:
		var pick := button(title, "", func():
			_tab = title
			_show_tab())
		pick.toggle_mode = true
		tabs.add_child(pick)
		_tab_buttons[title] = pick
	_build_status(body)
	_guidance = _paragraph("", 13)
	body.add_child(_guidance)
	_build_forms(body)
	_build_room(body)
	body.minimum_size_changed.connect(_resize_body.bind(body))
	body.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_port.text = str(DEFAULT_PORT)
	set_state(info)
	_resize_body(body)

func set_state(info: Dictionary) -> void:
	var mode: String = info.get("mode", "offline")
	_mode = mode if CAPTIONS.has(mode) else "offline"
	var port := int(info.get("port", DEFAULT_PORT))
	var address := str(info.get("address", ""))
	if port >= 1 and port <= 65535 and port != _last_port:
		_last_port = port
		_port.text = str(port)
	if address != _last_address:
		_last_address = address
		_address.text = address
	_status.text = CAPTIONS[_mode]
	_message.text = str(info.get("message", ""))
	_message.visible = not _message.text.is_empty()
	_forms.visible = _mode == "offline"
	_leave.visible = _mode != "offline"
	_leave.disabled = not _leave.visible
	_leave.text = LEAVE_CAPTIONS.get(_mode, "")
	_endpoint.text = ""
	if _mode == "host":
		_endpoint.text = "UDP 端口 %d" % _last_port
	elif not address.is_empty() and _mode in ["connecting", "guest"]:
		_endpoint.text = "房主地址 · " + address
	_endpoint.visible = not _endpoint.text.is_empty()
	_room.visible = _mode in ["host", "guest"]
	_update_endpoints(info.get("endpoints", []))
	_update_members(info.get("members", []))
	_update_forms()
	_show_tab()

func _show_tab() -> void:
	for title: String in _tab_buttons:
		_tab_buttons[title].set_pressed_no_signal(title == _tab)
	var invites := _tab == "邀请"
	_guidance.text = "创建房间后可复制邀请地址发送给队友；收到地址后点击加入房间。" if invites else "同房可探索野外、共战秘境。房主开启房间后，队友可通过邀请地址加入。"
	_forms.visible = _mode == "offline"
	_room.visible = _mode in ["host", "guest"]
	_roster_card.visible = _room.visible and not invites
	_address_card.visible = _mode == "host" and invites and not _shown_endpoints.is_empty()
	if invites and _mode == "guest":
		_guidance.text = "请房主从邀请页复制房间地址。"

func is_typing() -> bool:
	return _forms.visible and (_port.has_focus() or _address.has_focus())

func _build_status(body: VBoxContainer) -> void:
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	body.add_child(_card(content))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	_status = label("", 19, GOLD)
	_status.name = "PartyStatus"
	row.add_child(_status)
	spacer(row)
	_leave = button("", "", _request_leave)
	_leave.name = "PartyLeaveButton"
	row.add_child(_leave)
	_endpoint = _paragraph("", 14)
	content.add_child(_endpoint)
	_message = _paragraph("", 15, PAPER)
	_message.name = "PartyMessage"
	content.add_child(_message)

func _build_forms(body: VBoxContainer) -> void:
	_forms = HBoxContainer.new()
	_forms.add_theme_constant_override("separation", 14)
	body.add_child(_forms)
	var create := _form()
	create.add_child(label("房间端口", 15, GOLD))
	_port = _field("PartyPort", str(DEFAULT_PORT), 5)
	_port.text_changed.connect(func(_text: String): _update_forms())
	_port.text_submitted.connect(func(_text: String): _request_host())
	create.add_child(_port)
	_port_hint = _paragraph("请输入 1–65535 的端口。", 13)
	create.add_child(_port_hint)
	_host = button("创建房间", "", _request_host, true)
	_host.name = "PartyHostButton"
	create.add_child(_host)
	var enter := _form()
	enter.add_child(label("房主地址", 15, GOLD))
	_address = _field("PartyAddress", "192.168.1.20:29741", 0)
	_address.text_changed.connect(func(_text: String): _update_forms())
	_address.text_submitted.connect(func(_text: String): _request_join())
	enter.add_child(_address)
	_interface_row = HBoxContainer.new()
	_interface_row.add_theme_constant_override("separation", 8)
	_interface_row.add_child(label("本机接口", 14, SAGE))
	_interface = OptionButton.new()
	_interface.name = "PartyInterface"
	_interface.fit_to_longest_item = false
	_interface.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_interface.custom_minimum_size.y = 35
	_interface.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_interface.item_selected.connect(_select_interface)
	_interface_row.add_child(_interface)
	_interface_row.hide()
	enter.add_child(_interface_row)
	_join = button("加入房间", "", _request_join, true)
	_join.name = "PartyJoinButton"
	enter.add_child(_join)

func _build_room(body: VBoxContainer) -> void:
	_room = HBoxContainer.new()
	_room.add_theme_constant_override("separation", 14)
	body.add_child(_room)
	var invites := VBoxContainer.new()
	invites.add_theme_constant_override("separation", 8)
	invites.add_child(label("邀请地址", 17, GOLD))
	_addresses = VBoxContainer.new()
	_addresses.add_theme_constant_override("separation", 6)
	invites.add_child(_addresses)
	_address_card = _card(invites)
	_address_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_address_card.size_flags_stretch_ratio = 1.65
	_address_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_room.add_child(_address_card)
	var roster := VBoxContainer.new()
	roster.add_theme_constant_override("separation", 6)
	_roster_title = label("", 17, GOLD)
	roster.add_child(_roster_title)
	_members = VBoxContainer.new()
	_members.add_theme_constant_override("separation", 4)
	roster.add_child(_members)
	_roster_card = _card(roster)
	_roster_card.custom_minimum_size.x = 213
	_roster_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_room.add_child(_roster_card)

func _update_endpoints(endpoints: Variant) -> void:
	var addresses: Array[String] = []
	for address: String in endpoints:
		if not address.is_empty():
			addresses.append(address)
	_address_card.visible = _mode == "host" and not addresses.is_empty()
	if addresses == _shown_endpoints:
		return
	_shown_endpoints = addresses
	_clear_rows(_addresses)
	for index in addresses.size():
		var address := addresses[index]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var value := _field("PartyEndpoint_%d" % index, "", 0)
		value.text = address
		value.editable = false
		value.add_theme_color_override("font_uneditable_color", PAPER)
		value.tooltip_text = address
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(value)
		var copy := button("复制地址", "", copy_requested.emit.bind(address))
		copy.name = "PartyCopyAddress_%d" % index
		copy.tooltip_text = address
		copy.add_theme_stylebox_override("normal", box(Color("1b3032"), 6, EDGE))
		row.add_child(copy)
		_addresses.add_child(row)

func _update_members(members: Array) -> void:
	_roster_card.visible = _mode in ["host", "guest"]
	_roster_title.text = "房间成员 · %d 人" % members.size()
	if members == _shown_members:
		return
	_shown_members = members.duplicate(true)
	_clear_rows(_members)
	for member: Dictionary in members:
		var row := HBoxContainer.new()
		row.name = "PartyMember_%s" % member.id
		var nickname := label(str(member.name), 15, PAPER)
		nickname.tooltip_text = nickname.text
		nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nickname)
		if member.host:
			row.add_child(label("房主", 14, SAGE))
		_members.add_child(row)

func _update_forms() -> void:
	var port := _valid_port()
	_host.disabled = _mode != "offline" or port == 0
	_join.disabled = _mode != "offline" or _address.text.strip_edges().is_empty()
	_port_hint.visible = not _port.text.is_empty() and port == 0
	_update_interface()

func _update_interface() -> void:
	var endpoint := Address.parse(_address.text)
	var usable := _mode == "offline" and not endpoint.is_empty() and Address.is_link_local(endpoint.host)
	if usable and not _interface_row.visible:
		_links = Address.link_interfaces()
	_interface_row.visible = usable
	if not usable:
		return
	_interface.clear()
	_interface.add_item("自动选择")
	_interface.set_item_metadata(0, 0)
	var selected := 0
	for link: Dictionary in _links:
		var index := _interface.item_count
		var caption: String = link.name
		if caption.is_empty():
			caption = "接口"
		_interface.add_item("%s · %d" % [caption, link.index])
		_interface.set_item_metadata(index, link.index)
		if link.index == endpoint.scope:
			selected = index
	if selected == 0 and endpoint.scope != 0:
		selected = _interface.item_count
		_interface.add_item("接口 · %d" % endpoint.scope)
		_interface.set_item_metadata(selected, endpoint.scope)
	_interface.select(selected)

func _select_interface(index: int) -> void:
	var endpoint := Address.parse(_address.text)
	if endpoint.is_empty() or not Address.is_link_local(endpoint.host):
		return
	var host: String = endpoint.host
	var scope := int(_interface.get_item_metadata(index))
	if scope != 0:
		host += "%" + str(scope)
	_address.text = Address.format(host, endpoint.port)
	_update_forms()

func _valid_port() -> int:
	var value := _port.text.strip_edges()
	if not value.is_valid_int():
		return 0
	var port := value.to_int()
	return port if port >= 1 and port <= 65535 else 0

func _request_host() -> void:
	if not _host.disabled:
		host_requested.emit(_valid_port())

func _request_join() -> void:
	if not _join.disabled:
		join_requested.emit(_address.text.strip_edges())

func _request_leave() -> void:
	if not _leave.disabled:
		leave_requested.emit()

func button(text: String, kind: String = "", action: Callable = Callable(), filled := false) -> Button:
	var control := super.button(text, kind, action, filled)
	UiStyle.button_skin(control, filled)
	control.custom_minimum_size.y = 32
	return control

func _form() -> VBoxContainer:
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	var card := _card(content)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forms.add_child(card)
	return content

func _field(id: String, placeholder: String, limit: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = id
	field.placeholder_text = placeholder
	field.max_length = limit
	field.custom_minimum_size.y = 41
	return field

func _resize_body(body: VBoxContainer) -> void:
	custom_minimum_size.y = body.get_combined_minimum_size().y

func _clear_rows(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _paragraph(value: String, points: int, tint := SAGE) -> Label:
	var copy := label(value, points, tint)
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return copy

func _card(content: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box(SURFACE, 9, EDGE))
	panel.add_child(content)
	return panel
