extends RefCounted
## Both maps use the walking surfaces and contour intervals from the same survey.

const Geo := preload("res://games/cultivation/cultivation_yunling.gd")
const Meadow := preload("res://games/cultivation/fantasy_world.gd")
const Journey := Geo.Journey
const PIXEL := 0.5
const STEP := 1.4
const CELLS := 160
const SEA := Color("365d63")
const SHOAL := Color("77a6a0")
const SHORE := Color("c6bd8b")
const MEADOW := Color("899b70")
const FOREST := Color("68896c")
const RIDGE := Color("a6ab87")
const SNOW := Color("d6dbcc")

static var _cached: Texture2D
static var _seed: int

static func texture() -> Texture2D:
	var seed := Geo.Frontier.Landform.world_seed
	if seed == Geo.Frontier.Landform.DEFAULT_SEED:
		return Geo.RELIEF
	if not _cached or seed != _seed:
		_cached = ImageTexture.create_from_image(render(1.0))
		_seed = seed
	return _cached

static func render(pixel := PIXEL) -> Image:
	var count := Vector2i(Geo.CHART_BOUNDS.size / pixel)
	var south := PackedFloat32Array()
	south.resize((CELLS + 1) * (CELLS + 1))
	for z in CELLS + 1:
		for x in CELLS + 1:
			var at := (Vector2(x,z) - Vector2.ONE * CELLS * 0.5) * STEP
			south[z * (CELLS + 1) + x] = Journey.carve_height(at.x, at.y, Meadow.height_at(at.x, at.y))
	var heights := PackedFloat32Array()
	heights.resize(count.x * count.y)
	for y in count.y:
		for x in count.x:
			var at := Geo.CHART_BOUNDS.position + (Vector2(x,y) + Vector2.ONE * 0.5) * pixel
			heights[y * count.x + x] = maxf(_south_height(south, at), Geo.floor_at(at))
	var map := Image.create_empty(count.x, count.y, false, Image.FORMAT_RGB8)
	for y in count.y:
		for x in count.x:
			var at := Geo.CHART_BOUNDS.position + (Vector2(x,y) + Vector2.ONE * 0.5) * pixel
			var h := heights[y * count.x + x]
			var dx := heights[y * count.x + mini(x+1,count.x-1)] - heights[y * count.x + maxi(x-1,0)]
			var dz := heights[mini(y+1,count.y-1) * count.x+x] - heights[maxi(y-1,0) * count.x+x]
			dx *= PIXEL / pixel
			dz *= PIXEL / pixel
			var water := Journey.water_level(at)
			var color: Color
			if h < water:
				color = SHOAL.lerp(SEA, smoothstep(0.0, 4.5, water - h))
			else:
				var slope := Vector2(dx,dz).length()
				color = MEADOW.lerp(FOREST, 0.20 + 0.50 * smoothstep(0,22,h))
				color = color.lerp(RIDGE, smoothstep(18,70,h) * 0.72 + 0.24 * smoothstep(0.3,1.5,slope))
				color = color.lerp(SNOW, smoothstep(74,90,h) * (1.0 - 0.65*smoothstep(0.85,2.8,slope)))
				var period := 6.0 if h > 3.0 else 1.0
				var line := absf(fposmod(h + period * 0.5, period) - period * 0.5)
				var contour := (1.0 - smoothstep(0.0, minf(period * 0.25, 0.025 + slope * 0.45), line)) * smoothstep(0.03,0.25,slope)
				var light := Vector3(-dx,1.0,-dz).normalized().dot(Vector3(-0.55,0.70,-0.45).normalized())
				var steep := smoothstep(.26,1.05,slope)*smoothstep(5,20,h)
				var index_line := absf(fposmod(h+12,24)-12)
				var index_ink := (1-smoothstep(.08,minf(1.65,.28+slope*.84),index_line))*steep
				var minor_ink := (.11+.115*steep)*(1.0-.52*smoothstep(1.4,3.2,slope))
				color *= .90+.24*light-minor_ink*contour-.11*index_ink
				color = color.lerp(SHORE, (1.0 - smoothstep(0.0,0.72,h-water)) * 0.76)
			map.set_pixel(x, y, color)
	return map

static func _south_height(grid: PackedFloat32Array, at: Vector2) -> float:
	var local := at / STEP + Vector2.ONE * CELLS * 0.5
	var cell := Vector2i(local.floor())
	if cell.x < 0 or cell.y < 0 or cell.x >= CELLS or cell.y >= CELLS:
		return -7.0
	var i := cell.y * (CELLS+1) + cell.x
	var uv := local - Vector2(cell)
	var b := grid[i+1]
	var c := grid[i+CELLS+1]
	if uv.x + uv.y <= 1.0:
		return grid[i] + uv.x * (b-grid[i]) + uv.y * (c-grid[i])
	var d := grid[i+CELLS+2]
	return d + (1.0-uv.y) * (b-d) + (1.0-uv.x) * (c-d)
