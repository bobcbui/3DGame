extends SceneTree
## Bake transparent inventory portraits from the same shapes as the equipped items.
## Run with a graphical Godot renderer: --script tests/blender/bake_inventory_portraits.gd
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Starter := preload("res://games/cultivation/cultivation_wardrobe_starter_view.gd")
const Wish := preload("res://games/cultivation/cultivation_wish_costume_view.gd")
const Oath := preload("res://games/cultivation/cultivation_oath_view.gd")
const Weapons := preload("res://games/cultivation/cultivation_weapon_view.gd")
const TARGET := "res://games/cultivation/assets/journal/equipment_portraits.res"
const ICON_SIZE := 128
var studio := SubViewport.new()
var camera := Camera3D.new()
var stand := Skeleton3D.new()

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	studio.size = Vector2i(320, 320)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	root.add_child(studio)
	studio.add_child(stand)
	stand.add_bone("J_Bip_C_UpperChest")
	studio.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.001
	camera.current = true
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffefe2")
	env.ambient_light_energy = 0.85
	camera.environment = env
	for angle in [Vector3(-36,-29,0), Vector3(-17,137,0)]:
		var light := DirectionalLight3D.new()
		studio.add_child(light)
		light.rotation_degrees = angle
		light.light_energy = 0.85 if angle.y < 0 else 0.48
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var ids := Data.Wardrobe.ITEMS.keys() + Data.Equipment.WEAPONS.keys()
	for id: String in ids:
		if id == "no_hat":
			continue
		var object: Node3D
		if Oath.MANTLE_COLORS.has(id) and not Data.WishCosmetics.ITEMS.has(id):
			object = Oath.mount_mantle(stand, id)
		else:
			var piece := MeshInstance3D.new()
			if Data.Equipment.WEAPONS.has(id):
				piece.mesh = Weapons.model_for(Data.Equipment.weapon(id))
				piece.rotation.z = -0.65
			elif Starter.SLOTS.has(id):
				piece.mesh = Starter._make_model(id)
			else:
				piece.mesh = Wish._shape(id)
			studio.add_child(piece)
			object = piece
		var back: bool = Data.Wardrobe.ITEMS.has(id) and Data.Wardrobe.ITEMS[id].slot in ["hair","back"]
		var texture := await _portrait(object, back)
		if texture == null:
			push_error("Empty inventory portrait: " + id)
			quit(1)
			return
		frames.add_animation(id)
		frames.add_frame(id, texture)
		object.free()
	var saved := ResourceSaver.save(frames, TARGET, ResourceSaver.FLAG_COMPRESS)
	print("BAKED_INVENTORY_PORTRAITS ", frames.get_animation_names().size(), " ", error_string(saved))
	quit(0 if saved == OK else 1)

func _portrait(object: Node3D, back: bool) -> Texture2D:
	var bounds := AABB()
	var parts := object.find_children("*", "MeshInstance3D", true, false)
	if object is MeshInstance3D:
		parts.append(object)
	for part: MeshInstance3D in parts:
		var volume := part.global_transform * part.get_aabb()
		bounds = volume if not bounds.has_surface() else bounds.merge(volume)
	var center := bounds.get_center()
	var span := maxf(bounds.size.length(), 0.01)
	camera.size = span * 1.14
	camera.position = center + Vector3(0.50, 0.38, -2.3 if back else 2.3) * span
	camera.look_at(center)
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := studio.get_texture().get_image()
	var rect := image.get_used_rect()
	if not rect.has_area():
		return null
	image = image.get_region(rect)
	var factor := (ICON_SIZE - 10.0) / maxi(image.get_width(), image.get_height())
	image.resize(maxi(1, roundi(image.get_width()*factor)), maxi(1, roundi(image.get_height()*factor)), Image.INTERPOLATE_LANCZOS)
	var tile := Image.create_empty(ICON_SIZE, ICON_SIZE, false, image.get_format())
	tile.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), (tile.get_size()-image.get_size()) / 2)
	tile.fix_alpha_edges()
	return ImageTexture.create_from_image(tile)

