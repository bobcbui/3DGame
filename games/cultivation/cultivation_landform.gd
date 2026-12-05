extends RefCounted
## Fixed world-space coordinates keep biome and elevation continuous across chunk boundaries.
const DEFAULT_SEED := 108071
static var world_seed: int = int(ProjectSettings.get_setting("cultivation/world_seed",DEFAULT_SEED))
static var _continent := _noise(world_seed,.0061,3)
static var _ridge := _noise(world_seed ^ 0x1673,.017,3)
static var _moisture := _noise(world_seed ^ 0x5d21,.0084,2)

static func _noise(value: int, frequency: float, layers: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = layers
	noise.frequency = frequency
	return noise

static func creation_seed(arguments: PackedStringArray) -> int:
	for argument in arguments:
		if argument.begins_with("--terrain-seed="):
			var value := argument.trim_prefix("--terrain-seed=")
			if value.is_valid_int() and value.length() <= 11:
				return clampi(int(value), -2147483648, 2147483647)
	return int(ProjectSettings.get_setting("cultivation/world_seed", DEFAULT_SEED))

static func configure(value: int) -> void:
	world_seed = value
	_continent.seed = value
	_ridge.seed = value ^ 0x1673
	_moisture.seed = value ^ 0x5d21

static func relief(x: float, z: float) -> float:
	var continent := _continent.get_noise_2d(x,z)
	var crest := 1.0-absf(_ridge.get_noise_2d(x,z))
	return 24.0*continent + 29.0*(crest*crest-.48)*smoothstep(-.52,.42,continent)

static func moisture(point: Vector2) -> float:
	return smoothstep(-.43,.44,_moisture.get_noise_2dv(point))
