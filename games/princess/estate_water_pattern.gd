extends RefCounted
## One seamless 96 KiB mip chain for the lake and open water. Red holds
## broad wind faceting, green holds the distance to a refracted cell edge.
const SIZE:=192
static var _sheet:ImageTexture

static func bind(water:ShaderMaterial) -> void:
	if not _sheet: _sheet=_make_sheet()
	water.set_shader_parameter("water_pattern",_sheet)

static func _make_sheet() -> ImageTexture:
	var field:=FastNoiseLite.new()
	field.seed=3817
	field.frequency=.071
	field.fractal_type=FastNoiseLite.FRACTAL_NONE
	field.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var waves:=field.get_seamless_image(SIZE,SIZE).get_data()
	field.noise_type=FastNoiseLite.TYPE_CELLULAR
	field.cellular_distance_function=FastNoiseLite.DISTANCE_EUCLIDEAN
	field.cellular_return_type=FastNoiseLite.RETURN_DISTANCE2_SUB
	var cells:=field.get_seamless_image(SIZE,SIZE).get_data()
	var channels:=PackedByteArray()
	channels.resize(SIZE*SIZE*2)
	for i in waves.size():
		channels[i*2]=waves[i]
		channels[i*2+1]=cells[i]
	var image:=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RG8,channels)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
