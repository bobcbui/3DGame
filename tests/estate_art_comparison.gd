extends SceneTree
## Visual regression aid. Compare screen regions, not asset identity or walkability.
## Optional argument after -- is a directory with NNN.jpg overrides for local QA.
const MAP := "res://games/princess/world-map/"
const TILES := Vector2i(4,3)
const SIZE := 16
const BINS := 8
const C := .03*.03

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var output := FileAccess.open(args[1] if args.size()>1 else "res://build/estate-art.csv",FileAccess.WRITE)
	output.store_csv_line(["location","colour","contrast","edge_direction","mean"])
	var total := Vector4.ZERO
	var count := 0
	var over := 0
	for district in DirAccess.get_directories_at(MAP):
		var folder := ProjectSettings.globalize_path(MAP.path_join(district))
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with("-art.png"): continue
			var id := file.trim_suffix("-art.png")
			var path := folder.path_join(id+"-game.jpg")
			if not args.is_empty():
				var override := args[0].path_join(id+".jpg")
				if FileAccess.file_exists(override): path = override
			var art := _image(folder.path_join(file))
			var game := _image(path)
			if art == null or game == null:
				push_error("Missing pair " + id)
				quit(1)
				return
			var metrics := _compare(art,game)*100.
			total += metrics
			count += 1
			if metrics.w >= 80.: over += 1
			output.store_csv_line([id,"%.2f"%metrics.x,"%.2f"%metrics.y,"%.2f"%metrics.z,"%.2f"%metrics.w])
	output.close()
	print("PAIR_CHECK pairs=",count," colour/contrast/direction/mean=",total/maxi(count,1)," >=80: ",over)
	quit(0 if count == 107 else 1)

func _image(path: String) -> Image:
	var picture := Image.load_from_file(path)
	if not picture: return null
	# Area reduction for the analysis only. Never write to the source files.
	picture.resize(TILES.x*SIZE,TILES.y*SIZE,Image.INTERPOLATE_LANCZOS)
	return picture

func _compare(a: Image,b: Image) -> Vector4:
	var sum := Vector3.ZERO
	for y in TILES.y:
		for x in TILES.x:
			var at := Vector2i(x,y)*SIZE
			var ha := _features(a,at)
			var hb := _features(b,at)
			# Local contrast term from SSIM. A uniform pair has similarity 1.
			var ca := ha[BINS]
			var cb := hb[BINS]
			sum.y += (2.*ca*cb+C)/(ca*ca+cb*cb+C)
			# Cosine of unsigned, magnitude-weighted gradient histograms.
			var aa := 0.
			var bb := 0.
			var dot_product := 0.
			for k in BINS:
				dot_product += ha[k]*hb[k]
				aa += ha[k]*ha[k]
				bb += hb[k]*hb[k]
			sum.z += dot_product/sqrt(aa*bb) if aa*bb>0. else float(aa==bb)
			for j in SIZE:
				for i in SIZE:
					var d := a.get_pixelv(at+Vector2i(i,j))-b.get_pixelv(at+Vector2i(i,j))
					sum.x += (1.-sqrt((d.r*d.r+d.g*d.g+d.b*d.b)/3.))/(SIZE*SIZE)
	sum /= TILES.x*TILES.y
	return Vector4(sum.x,sum.y,sum.z,(sum.x+sum.y+sum.z)/3.)

func _features(image: Image,at: Vector2i) -> PackedFloat64Array:
	var hist := PackedFloat64Array()
	hist.resize(BINS+1)
	var avg := 0.
	var second := 0.
	for y in SIZE:
		for x in SIZE:
			var p := at+Vector2i(x,y)
			var l := image.get_pixelv(p).get_luminance()
			avg += l
			second += l*l
			if x==0 or y==0 or x==SIZE-1 or y==SIZE-1: continue
			var dx := image.get_pixelv(p+Vector2i.RIGHT).get_luminance()-image.get_pixelv(p+Vector2i.LEFT).get_luminance()
			var dy := image.get_pixelv(p+Vector2i.DOWN).get_luminance()-image.get_pixelv(p+Vector2i.UP).get_luminance()
			var slope := fposmod(atan2(dy,dx),PI)*BINS/PI
			var magnitude := sqrt(dx*dx+dy*dy)
			var k := floori(slope)
			hist[k%BINS] += magnitude*(1.-(slope-k))
			hist[(k+1)%BINS] += magnitude*(slope-k)
	avg /= SIZE*SIZE
	hist[BINS] = sqrt(maxf(0.,second/(SIZE*SIZE)-avg*avg))
	return hist
