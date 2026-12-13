extends VBoxContainer
## Library filters are independent of the character save and of game progress.
const Profile := preload("res://scripts/character_profile.gd")
const Album := preload("res://scripts/lobby_album.gd")
const Entry := preload("res://scripts/game_entry.gd")
const PER_PAGE := 3
const GAP := 14
enum Filter { ALL, FAVORITES, RECENT }

class Favorite extends Button:
	var marked: bool
	var game_title: String
	func _draw() -> void:
		var points := PackedVector2Array()
		for i in 10:
			var radius := 11.0 if i % 2 == 0 else 5.5
			points.append(size * 0.5 + Vector2.UP.rotated(i * PI / 5.0) * radius)
		var tint := Color("#ffda80") if marked else Color.WHITE
		if marked:
			draw_colored_polygon(points, tint)
		points.append(points[0])
		draw_polyline(points, tint, 1.7, true)

var _ui: Control
var _games: Array[Entry]
var _history: Dictionary
var _path: String
var _filter := Filter.ALL
var _choices: Array[Button] = []
var _search := LineEdit.new()
var _feature := Control.new()
var _rail := ScrollContainer.new()
var _list := HBoxContainer.new()
var _previous: Button
var _next: Button
var _page: Label
var _status: Label

static func _read(path: String) -> Dictionary:
	var state := Profile.read_record(path) if not path.is_empty() else {}
	for field in ["favorites", "recent"]:
		var clean := []
		if state.get(field) is Array:
			for id in state[field]:
				if id is String and not clean.has(id):
					clean.append(id)
		state[field] = clean
	return state

static func library_path(profile: String) -> String:
	return "" if profile.is_empty() else profile.get_basename() + ".library.json"

static func record_play(profile: String, game: Entry) -> void:
	var path := library_path(profile)
	if path.is_empty(): return
	var state := _read(path)
	var id := str(game.button_name)
	state.recent.erase(id)
	state.recent.push_front(id)
	if Profile.write_record(state, path) != OK:
		push_warning("无法保存最近游玩记录")

func build(hub: Control, games: Array[Entry], profile: String) -> void:
	_ui = hub
	_games = games
	_path = library_path(profile)
	_history = _read(_path)
	add_theme_constant_override("separation", 17)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	add_child(tools)
	for title in ["全部", "收藏", "最近游玩"]:
		var index := _choices.size()
		var choice: Button = _ui.button(title, "", _select.bind(index))
		choice.name = ["AllGames", "FavoriteGames", "RecentGames"][index]
		choice.add_theme_font_size_override("font_size", 16)
		_choices.append(choice)
		tools.add_child(choice)
	_ui.spacer(tools)
	_status = _ui.label("", 13, Color("#ffac99"))
	tools.add_child(_status)
	_search.name = "GameSearch"
	_search.placeholder_text = "搜索游戏或类型"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.x = 222
	_search.max_length = 40
	_search.add_theme_font_size_override("font_size", 15)
	Album.input_skin(_search)
	_search.text_changed.connect(func(_query: String): _refresh())
	_search.text_submitted.connect(func(_query: String): _search.release_focus())
	tools.add_child(_search)

	_feature.size_flags_vertical = SIZE_EXPAND_FILL
	_feature.size_flags_stretch_ratio = 1.65
	add_child(_feature)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.name = "Browse"
	row.add_child(_ui.label("更多游戏", 21, Color.WHITE))
	_ui.spacer(row)
	_previous = _page_button("PreviousGames", "previous", "上一组游戏", -1)
	_next = _page_button("MoreGames", "chevron", "下一组游戏", 1)
	_page = _ui.label("", 15, Album.MUTED)
	_page.name = "GamePage"
	_page.custom_minimum_size.x = 49
	_page.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_previous)
	row.add_child(_page)
	row.add_child(_next)
	add_child(row)
	_rail.name = "OtherGames"
	_rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rail.follow_focus = true
	_rail.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_rail)
	_list.name = "GameList"
	_list.add_theme_constant_override("separation", GAP)
	_list.size_flags_vertical = SIZE_EXPAND_FILL
	_rail.add_child(_list)
	_rail.resized.connect(_resize_cards)
	var scroll := _rail.get_h_scroll_bar()
	scroll.value_changed.connect(func(_value: float): _update_page())
	scroll.changed.connect(_update_page)
	_refresh()

func _page_button(id: String, symbol: String, caption: String, direction: int) -> Button:
	var btn: Button = _ui.button("")
	btn.name = id
	btn.icon = _ui.workshop_symbol(symbol)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.add_theme_constant_override("icon_max_width", 18)
	btn.tooltip_text = caption
	btn.accessibility_name = caption
	btn.custom_minimum_size = Vector2(36, 32)
	Album.night_button(btn, false, Vector2(5, 4))
	btn.pressed.connect(func(): _rail.scroll_horizontal += direction * (roundi(_rail.size.x) + GAP))
	return btn

func _resize_cards() -> void:
	var width := floorf((_rail.size.x - (PER_PAGE - 1) * GAP) / PER_PAGE)
	for card: Control in _list.get_children():
		card.custom_minimum_size.x = maxf(width, 145.0)

func _update_page() -> void:
	var bar := _rail.get_h_scroll_bar()
	_previous.disabled = bar.value < 4
	_next.disabled = bar.value + bar.page >= bar.max_value - 4
	var pages := maxi(1, ceili(float(_list.get_child_count()) / PER_PAGE))
	var current := 1 + roundi(bar.value / maxf(1, _rail.size.x + GAP))
	if _next.disabled: current = pages
	_page.text = "%d / %d" % [clampi(current, 1, pages), pages]

func _select(index: int) -> void:
	_filter = index
	_refresh()

func _refresh() -> void:
	for i in _choices.size():
		Album.night_button(_choices[i], _filter == i, Vector2(16, 6))
	_choices[0].text = "全部  %d" % _games.size()
	_choices[1].text = "收藏  %d" % _history.favorites.size()
	for host in [_feature, _list]:
		for old in host.get_children():
			host.remove_child(old)
			old.queue_free()
	var matches: Array[Entry] = []
	var query := _search.text.strip_edges()
	for entry in _games:
		if _filter == Filter.FAVORITES and not str(entry.button_name) in _history.favorites: continue
		if _filter == Filter.RECENT and not str(entry.button_name) in _history.recent: continue
		if not query.is_empty() and (entry.title + " " + entry.genre).findn(query) < 0: continue
		matches.append(entry)
	if _filter == Filter.RECENT:
		matches.sort_custom(func(a: Entry, b: Entry):
			return _history.recent.find(str(a.button_name)) < _history.recent.find(str(b.button_name)))
	_rail.visible = matches.size() > 1
	get_node("Browse").visible = _rail.visible
	_rail.scroll_horizontal = 0
	if matches.is_empty():
		var message := "没有找到相关游戏，换个关键词试试"
		if query.is_empty():
			message = "点击封面上的星标收藏游戏" if _filter == Filter.FAVORITES else "游玩过的游戏会显示在这里"
		var empty: Label = _ui.label(message, 21, Album.MUTED)
		empty.name = "EmptyLibrary"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_ui.workshop_place(_feature, empty)
		return
	_ui.workshop_place(_feature, _card(matches[0], true))
	for entry in matches.slice(1):
		_list.add_child(_card(entry, false))
	_resize_cards()
	_update_page()

func _favorite(star: Favorite, id: String) -> void:
	var before: Array = _history.favorites.duplicate()
	if star.marked:
		_history.favorites.erase(id)
	else:
		_history.favorites.append(id)
	if not _path.is_empty() and Profile.write_record(_history, _path) != OK:
		_history.favorites = before
		_status.text = "收藏保存失败"
		return
	_status.text = ""
	if _filter == Filter.FAVORITES:
		_refresh()
	else:
		_choices[1].text = "收藏  %d" % _history.favorites.size()
		_mark(star, id)

func _mark(star: Favorite, id: String) -> void:
	star.marked = id in _history.favorites
	star.tooltip_text = "取消收藏" if star.marked else "收藏"
	star.accessibility_name = star.tooltip_text + " · " + star.game_title
	star.queue_redraw()

func _card(entry: Entry, large: bool) -> Button:
	var id := str(entry.button_name)
	var card: Button = _ui.button("", "", _ui._launch.bind(entry))
	card.name = entry.button_name
	card.accessibility_name = entry.title
	card.accessibility_description = entry.description
	card.tooltip_text = entry.description
	card.clip_contents = true
	card.size_flags_vertical = SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed", "focus"]:
		card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var scene: TextureRect = _ui.workshop_picture(entry.cover, 17, true)
	scene.material.set_shader_parameter("library", true)
	_ui.workshop_place(card, scene)
	var star := Favorite.new()
	star.name = "Star" + id
	star.game_title = entry.title
	star.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	star.add_theme_stylebox_override("normal", Album.paper(Color("#12162bd4"), Color("#ffffff35"), 20))
	star.add_theme_stylebox_override("hover", Album.paper(Album.INDIGO, Color.WHITE, 20))
	star.add_theme_stylebox_override("pressed", Album.paper(Album.INDIGO, Album.MINT, 20))
	star.pressed.connect(_favorite.bind(star, id))
	_mark(star, id)
	_ui.workshop_place(card, star, Rect2(1,0,0,0), Vector4(-52, 12, -12, 52))
	var copy := VBoxContainer.new()
	copy.mouse_filter = MOUSE_FILTER_IGNORE
	copy.add_theme_constant_override("separation", 3)
	var title: Label = _ui.label(entry.title, 42 if large else 23, Color.WHITE)
	title.mouse_filter = MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", _ui._brand_font)
	var genre: Label = _ui.label(entry.genre, 16 if large else 14, Color("#bce8ee"))
	genre.mouse_filter = MOUSE_FILTER_IGNORE
	if large:
		copy.add_child(genre)
		copy.add_child(title)
		var caption: Label = _ui.label(entry.description, 16, Color("#eef4ff"))
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.max_lines_visible = 2
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.mouse_filter = MOUSE_FILTER_IGNORE
		copy.add_child(caption)
		var launch: Button = _ui.button("进入游戏")
		launch.icon = _ui.workshop_symbol("play")
		launch.add_theme_constant_override("icon_max_width", 20)
		launch.add_theme_font_size_override("font_size", 18)
		launch.mouse_filter = MOUSE_FILTER_IGNORE
		launch.focus_mode = FOCUS_NONE
		Album.night_button(launch, true)
		_ui.workshop_place(card, launch, Rect2(1,1,0,0), Vector4(-190,-83,-27,-28))
		var badge := Label.new()
		badge.text = ["精选游戏", "我的收藏", "最近游玩"][_filter]
		if not _search.text.strip_edges().is_empty():
			badge.text = "搜索结果"
		elif _filter == Filter.ALL and not _history.recent.is_empty() and _history.recent.front() == id:
			badge.text = "最近游玩"
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		badge.add_theme_font_size_override("font_size", 14)
		badge.add_theme_color_override("font_color", Color.WHITE)
		badge.add_theme_stylebox_override("normal", Album.paper(Color("#171a35df"), Color("#ffffff4a"), 9, Vector2(14,7)))
		_ui.workshop_place(card, badge, Rect2(), Vector4(23,19,23,19))
	else:
		copy.add_child(title)
		copy.add_child(genre)
	copy.grow_vertical = GROW_DIRECTION_BEGIN
	_ui.workshop_place(card, copy, Rect2(0,1,1,0), Vector4(28,-26,-248,-26) if large else Vector4(17,-16,-10,-16))
	var edge := Panel.new()
	edge.mouse_filter = MOUSE_FILTER_IGNORE
	var border := Album.paper(Color.TRANSPARENT, Album.MINT, 17)
	border.set_border_width_all(2)
	edge.add_theme_stylebox_override("panel", border)
	_ui.workshop_place(card, edge)
	edge.hide()
	var highlight := func(): edge.visible = card.is_hovered() or card.has_focus()
	card.mouse_entered.connect(highlight)
	card.mouse_exited.connect(highlight)
	card.focus_entered.connect(highlight)
	card.focus_exited.connect(highlight)
	return card
