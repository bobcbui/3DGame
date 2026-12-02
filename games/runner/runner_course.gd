extends RefCounted

enum Hazard { CLEAR, HURDLE, ARCH, GAP }

const LANES := 3
const STRIDE := 2.62
const ROW_LENGTH := 10.0
const CHUNK_ROWS := 3
const CHUNK_LENGTH := ROW_LENGTH * CHUNK_ROWS
const GAP_HALF := 1.45
const HURDLE_CLEARANCE := 0.57
const ARCH_CLEARANCE := 1.04
const INTRO_LAYOUTS := [
	[Hazard.CLEAR, Hazard.CLEAR, Hazard.CLEAR],
	[Hazard.CLEAR, Hazard.HURDLE, Hazard.CLEAR],
	[Hazard.CLEAR, Hazard.ARCH, Hazard.CLEAR],
	[Hazard.HURDLE, Hazard.GAP, Hazard.CLEAR],
	[Hazard.CLEAR, Hazard.CLEAR, Hazard.ARCH],
	[Hazard.GAP, Hazard.CLEAR, Hazard.HURDLE],
]

static func row_location(row: int) -> float:
	return float(row) * ROW_LENGTH + 5.0

static func lane_center(lane: int) -> float:
	return float(lane - 1) * STRIDE

static func curve(distance: float) -> float:
	return sin(distance * 0.023) * 3.30 + sin(distance * 0.047) * 1.28

static func facing(distance: float) -> float:
	return atan2(curve(distance + 0.6) - curve(distance - 0.6), 1.2)

static func layout(row: int) -> PackedInt32Array:
	if row < 0:
		return PackedInt32Array([0, 0, 0])
	if row < INTRO_LAYOUTS.size():
		return PackedInt32Array(INTRO_LAYOUTS[row])
	var random := RandomNumberGenerator.new()
	random.seed = row * 16127 + 7
	var result := PackedInt32Array([0, 0, 0])
	var primary := random.randi_range(0, LANES - 1)
	result[primary] = random.randi_range(Hazard.HURDLE, Hazard.GAP)
	if row >= 8 and random.randf() < 0.78:
		var secondary := (primary + random.randi_range(1, LANES - 1)) % LANES
		result[secondary] = random.randi_range(Hazard.HURDLE, Hazard.GAP)
	return result

static func coin_lane(row: int, hazards: PackedInt32Array) -> int:
	if 0 <= row and row <= 2:
		return 1
	var first := posmod(row * 7 + 1, LANES)
	for i in LANES:
		var lane := (i + first) % LANES
		if hazards[lane] == Hazard.CLEAR:
			return lane
	return 1
