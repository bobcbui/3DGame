extends RefCounted
## The city runs in monthly steps. Map edits and inspection also work while paused.

enum Lot { EMPTY, ROAD, HOME, SHOP, WORKSHOP, PARK, SERVICES, REMOVE }

const SIZE := Vector2i(26, 20)
const ENTRY := Vector2i(25, 10)
const CARDINAL := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const COST := [0, 120, 180, 240, 300, 480, 1350, 0]
const TITLES := ["空地", "道路", "住宅", "商业", "工业", "公园", "市政站", "拆除"]
const CITY_CAPACITY := 8
const SERVICE_REACH := 9
const PARK_REACH := 4
const SAVE_FORMAT := "small-town-v1"

var lots := PackedByteArray()
var development := PackedByteArray()
var connected := PackedByteArray()
var services: Array[Vector2i] = []
var parks: Array[Vector2i] = []
var funds := 12600
var month := 1
var residents := 12
var tax := 10
var happiness := 74
var income := 0
var upkeep := 0
var homes := 0
var jobs := 0
var retail := 0
var demand := Vector3i.ZERO
var milestone := 0

func _init() -> void:
	lots.resize(SIZE.x * SIZE.y)
	development.resize(lots.size())
	connected.resize(lots.size())
	for x in range(14, SIZE.x):
		lots[index(Vector2i(x, ENTRY.y))] = Lot.ROAD
	lots[index(Vector2i(21, 9))] = Lot.SERVICES
	lots[index(Vector2i(18, 9))] = Lot.PARK
	for row in [
		[Vector2i(17, 11), Lot.HOME], [Vector2i(18, 11), Lot.HOME],
		[Vector2i(20, 11), Lot.SHOP], [Vector2i(23, 9), Lot.WORKSHOP],
	]:
		var i := index(row[0])
		lots[i] = row[1]
		development[i] = 1
	refresh()

static func inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE.x and cell.y < SIZE.y

static func index(cell: Vector2i) -> int:
	return cell.y * SIZE.x + cell.x

static func cell_at(i: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(i % SIZE.x, i / SIZE.x)

static func river_bank(row: float) -> float:
	return 4.3 + sin(row * .23 + .2) * 1.7 + cos(row * .47) * .55

static func is_water(cell: Vector2i) -> bool:
	return cell.x + .5 < river_bank(cell.y + .5)

func lot_at(cell: Vector2i) -> int:
	return lots[index(cell)] if inside(cell) else Lot.EMPTY

func road_access(cell: Vector2i) -> bool:
	for offset: Vector2i in CARDINAL:
		var neighbor := cell + offset
		if inside(neighbor) and connected[index(neighbor)] != 0:
			return true
	return false

func served(cell: Vector2i) -> bool:
	return _within(cell, services, SERVICE_REACH)

func _within(cell: Vector2i, sources: Array[Vector2i], reach: int) -> bool:
	for source in sources:
		var offset := (cell - source).abs()
		if offset.x + offset.y <= reach:
			return true
	return false

func _polluted(cell: Vector2i) -> bool:
	for y in range(maxi(0, cell.y - 2), mini(SIZE.y, cell.y + 3)):
		for x in range(maxi(0, cell.x - 2), mini(SIZE.x, cell.x + 3)):
			var i := index(Vector2i(x, y))
			if lots[i] == Lot.WORKSHOP and development[i] > 0:
				return true
	return false

func lot_status(cell: Vector2i) -> String:
	if not inside(cell):
		return ""
	if is_water(cell):
		return "河道"
	var kind := lot_at(cell)
	if cell == ENTRY:
		return "对外公路入口"
	if kind == Lot.EMPTY:
		return "可建空地" if road_access(cell) else "空地 · 毗邻道路后可划区"
	if kind == Lot.ROAD:
		return "道路 · 已通车" if connected[index(cell)] != 0 else "道路 · 等待连接对外公路"
	if not road_access(cell):
		return TITLES[kind] + " · 等待接入对外道路"
	if kind == Lot.PARK:
		return "公园 · 提升附近住户满意度"
	if kind == Lot.SERVICES:
		return "市政站 · 为周围街区供水供电"
	if not served(cell):
		return TITLES[kind] + " · 缺少供水供电"
	var level := development[index(cell)]
	return TITLES[kind] + (" · 等待开发" if level == 0 else " · %d 级" % level)

func edit_error(cell: Vector2i, tool: int) -> String:
	if not inside(cell) or is_water(cell):
		return "选择陆地上的地块"
	if cell == ENTRY:
		return "对外公路入口需要保留"
	var old := lot_at(cell)
	if tool == Lot.REMOVE:
		return "这里没有可拆除的设施" if old == Lot.EMPTY else ""
	if old != Lot.EMPTY and old != tool:
		return "先拆除原有设施"
	return ""

func edit(cells: Array[Vector2i], tool: int) -> Dictionary:
	if tool < Lot.ROAD or tool > Lot.REMOVE:
		return {"error": "请选择建设工具"}
	var changes: Array[Vector2i] = []
	var visited := {}
	var amount := 0
	for cell in cells:
		if visited.has(cell):
			continue
		visited[cell] = true
		var error := edit_error(cell, tool)
		if lot_at(cell) == tool and inside(cell) and not is_water(cell):
			continue
		if not error.is_empty():
			return {"error": error}
		changes.append(cell)
		amount += -floori(COST[lot_at(cell)] * .25) if tool == Lot.REMOVE else COST[tool]
	if changes.is_empty():
		return {"error": ""}
	if amount > 0 and amount > funds:
		return {"error": "预算不足，需要 $%d" % amount}
	funds -= amount
	for cell in changes:
		var i := index(cell)
		lots[i] = Lot.EMPTY if tool == Lot.REMOVE else tool
		development[i] = 0
	refresh()
	return {"error": "", "amount": amount, "cells": changes}

func _find_connected_roads() -> void:
	connected.fill(0)
	var queue: Array[Vector2i] = [ENTRY]
	connected[index(ENTRY)] = 1
	var cursor := 0
	while cursor < queue.size():
		var point := queue[cursor]
		cursor += 1
		for offset: Vector2i in CARDINAL:
			var neighbor := point + offset
			if lot_at(neighbor) != Lot.ROAD:
				continue
			var i := index(neighbor)
			if connected[i] == 0:
				connected[i] = 1
				queue.append(neighbor)

func refresh() -> void:
	_find_connected_roads()
	services.clear()
	parks.clear()
	for i in lots.size():
		var kind := lots[i]
		if kind == Lot.PARK or kind == Lot.SERVICES:
			var point := cell_at(i)
			if road_access(point):
				(services if kind == Lot.SERVICES else parks).append(point)
	homes = 0
	jobs = 0
	retail = 0
	upkeep = 0
	var comfort := 0.0
	var occupied_homes := 0
	for i in lots.size():
		var kind := lots[i]
		match kind:
			Lot.ROAD: upkeep += 4
			Lot.PARK: upkeep += 24
			Lot.SERVICES: upkeep += 95
		var level := development[i]
		if level == 0:
			continue
		var point := cell_at(i)
		if not road_access(point) or not served(point):
			continue
		match kind:
			Lot.HOME:
				homes += CITY_CAPACITY * level
				occupied_homes += 1
				comfort += (12.0 if _within(point, parks, PARK_REACH) else 0.0)
				comfort -= (18.0 if _polluted(point) else 0.0)
			Lot.SHOP:
				retail += level * 8
				jobs += level * 5
			Lot.WORKSHOP:
				jobs += level * 13
	var workers := residents * .55
	var employment := minf(1.0, jobs / maxf(1.0, workers))
	happiness = clampi(roundi(70 + comfort / maxi(1, occupied_homes) + 13 * employment - (tax - 10) * 3.4), 12, 99)
	income = roundi((residents * 13 + minf(workers, jobs) * 17 + mini(retail, residents) * 11) * tax / 10.0)
	demand.x = clampi(roundi(64 + (jobs - workers) * 2.1 + (happiness - 70) * .8 - (homes - residents) * 1.7), 8, 100)
	demand.y = clampi(39 + residents * 3 - retail * 4, 0, 100)
	demand.z = clampi(roundi(49 + workers * 2.3 - jobs * 1.7), 0, 100)

func advance_month() -> Array[Vector2i]:
	var changes: Array[Vector2i] = []
	var growth := Vector3i.ZERO
	for n in lots.size():
		var i := (n + month * 31) % lots.size()
		var kind := lots[i]
		if kind < Lot.HOME or kind > Lot.WORKSHOP:
			continue
		var point := cell_at(i)
		var category := kind - Lot.HOME
		var level := development[i]
		if level < 3 and demand[category] >= 28 and growth[category] < 2:
			if level > 0 and (residents < 32 * level or (month + i) % 4 != 0):
				continue
			if road_access(point) and served(point):
				development[i] += 1
				growth[category] += 1
				changes.append(point)
	refresh()
	var occupancy := minf(1.0, .65 + float(jobs) / maxf(12.0, homes) * .52)
	var population_target := roundi(homes * occupancy * clampf((happiness + 10) / 80.0, .45, 1.0))
	residents = maxi(0, roundi(move_toward(residents, population_target, maxf(2.0, homes * .15))))
	refresh()
	funds += income - upkeep
	month += 1
	for target in [80, 180, 320]:
		if residents >= target and milestone < target:
			milestone = target
			funds += target * 25
	return changes

func next_milestone() -> int:
	for target in [80, 180, 320]:
		if milestone < target:
			return target
	return 0

func snapshot() -> Dictionary:
	return {"format": SAVE_FORMAT, "lots": Array(lots), "development": Array(development),
		"funds": funds, "month": month, "residents": residents, "tax": tax, "milestone": milestone}

func restore(data: Dictionary) -> bool:
	var saved_lots: Variant = data.get("lots")
	var saved_levels: Variant = data.get("development")
	if data.get("format") != SAVE_FORMAT or not saved_lots is Array or not saved_levels is Array:
		return false
	if saved_lots.size() != lots.size() or saved_levels.size() != development.size():
		return false
	for field in [saved_lots, saved_levels]:
		for value: Variant in field:
			if not (value is int or value is float):
				return false
	for key in ["funds", "month", "residents", "tax", "milestone"]:
		var value: Variant = data.get(key, 0)
		if not (value is int or value is float):
			return false
	for i in lots.size():
		var kind := clampi(int(saved_lots[i]), Lot.EMPTY, Lot.SERVICES)
		lots[i] = Lot.EMPTY if is_water(cell_at(i)) else kind
		development[i] = clampi(int(saved_levels[i]), 0, 3) if kind >= Lot.HOME and kind <= Lot.WORKSHOP and lots[i] != Lot.EMPTY else 0
	lots[index(ENTRY)] = Lot.ROAD
	development[index(ENTRY)] = 0
	funds = clampi(int(data.get("funds", funds)), -10000000, 100000000)
	month = clampi(int(data.get("month", 1)), 1, 100000)
	residents = clampi(int(data.get("residents", 0)), 0, lots.size() * CITY_CAPACITY * 3)
	tax = clampi(int(data.get("tax", 10)), 6, 16)
	milestone = clampi(int(data.get("milestone", 0)), 0, 320)
	refresh()
	return true
