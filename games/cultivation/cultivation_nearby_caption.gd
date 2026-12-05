class_name CultivationNearbyCaption
extends Label3D

const GROUP := &"island_nearby_captions"
const VIEWER := &"island_caption_viewer"
var actor_id := ""
var combat_only := false
var practice_target := false
var reading_distance := 3.5

func _ready() -> void:
	add_to_group(GROUP)
	set_layer_mask_value(1,false)
	var viewport := get_viewport()
	if not combat_only and actor_id.is_empty() and viewport.has_meta(VIEWER):
		var explorer := viewport.get_meta(VIEWER) as Node3D
		if is_instance_valid(explorer):
			update_distance(explorer.global_position + Vector3.UP * 1.4)

func update_distance(viewer: Vector3, eligible := true) -> void:
	var distance_sq := global_position.distance_squared_to(viewer)
	var end := reading_distance + 2.5
	var in_range := eligible and distance_sq < end * end
	if get_layer_mask_value(1) != in_range:
		set_layer_mask_value(1, in_range)
	if in_range:
		var opacity := 1.0 - smoothstep(reading_distance, end, sqrt(distance_sq))
		if not is_equal_approx(modulate.a, opacity):
			modulate.a = opacity
		if not is_equal_approx(outline_modulate.a, opacity):
			outline_modulate.a = opacity
