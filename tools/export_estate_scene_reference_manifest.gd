extends SceneTree
## Exports the 100 grounded reference views plus the world overview image.
## Arguments: <reference-world-folder> <output-json-path>

const Views := preload("res://games/princess/estate_scene_views.gd")
const World := preload("res://games/princess/princess_world.gd")
const Atlas := World.Geo.Atlas
const Reviews := preload("res://games/princess/assets/estate_scene_similarity_reviews.json")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Pass the source world folder and output JSON path after --")
		quit(2)
		return
	var source_root := str(args[0]).trim_suffix("\\").trim_suffix("/")
	var output_path := str(args[1])
	var records: Array[Dictionary] = []
	var missing: Array[String] = []
	for id in range(1, 101):
		var view: Dictionary = Views.entries()[id]
		var point: Dictionary = Atlas.source_point(id)
		var source_file := source_root.path_join(str(view.source))
		if not FileAccess.file_exists(source_file):
			missing.append(source_file)
		var stand: Vector3 = view.stand
		var natural := World.Geo.floor_at(Vector2(stand.x, stand.z))
		var map_pixel := Vector2(point.x, point.y)
		var heading := deg_to_rad(float(view.yaw))
		var visual_review: Dictionary = Reviews.data.reviewed.get(str(id), {})
		var overall_similarity: Variant = visual_review.get("overall_similarity_percent")
		var model_similarity: Variant = visual_review.get("model_similarity_percent")
		var layout_similarity: Variant = visual_review.get("layout_similarity_percent")
		var all_reviewed := overall_similarity != null
		var passed := all_reviewed and float(overall_similarity) >= 30.0
		var review_status := "unreviewed" if not all_reviewed else ("pass" if passed else "needs_work")
		var record := {
			"id": id,
			"type": "grounded_scene_view",
			"name": str(view.name),
			"region_id": int(view.region),
			"source_image": str(view.source),
			"source_absolute_path": source_file,
			"atlas_pixel": _v2(map_pixel),
			"atlas_world_anchor_m": _v2(Atlas.to_world(map_pixel)),
			"map_landmark_world_xz_m": _v2(view.landmark),
			"location_description": str(view.context),
			"view_description": str(view.note),
			"camera_stand_offset_from_map_pin_m": _v2(Vector2(stand.x - view.landmark.x, stand.z - view.landmark.y)),
			"camera_aim_offset_from_map_pin_m": _v2(Vector2(view.aim.x - view.landmark.x, view.aim.z - view.landmark.y)),
			"standing_position_world_m": _v3(stand),
			"standing_surface": str(view.standing_on),
			"standing_height_offset_m": snappedf(stand.y - natural, 0.01),
			"camera_eye_world_m": _v3(view.eye),
			"camera_aim_world_m": _v3(view.aim),
			"camera_heading_deg": snappedf(float(view.yaw), 0.01),
			"camera_pitch_deg": snappedf(rad_to_deg(atan2(view.aim.y - view.eye.y, Vector2(view.aim.x - view.eye.x, view.aim.z - view.eye.z).length())), 0.01),
			"camera_forward_world": _v3(Vector3(sin(heading), 0.0, -cos(heading))),
			"camera_fov_deg": float(view.fov),
			"capture_time_hours": float(view.time),
			"is_underground": bool(view.below),
			"surface_entry_world_xz_m": _v2(view.entry),
			"comparison_source_thumbnail": "artifacts/estate-map-reference-review/source/%03d.jpg" % id,
			"comparison_game_image": "artifacts/estate-map-reference-review/game/%03d.jpg" % id,
			"similarity_review": {
				"status": review_status,
				"model_similarity_percent": model_similarity,
				"model_target_percent": 30,
				"layout_similarity_percent": layout_similarity,
				"layout_target_percent": 90,
				"overall_similarity_percent": overall_similarity,
				"overall_target_percent": 30,
				"note": str(visual_review.get("note", "")),
				"method": "manual side-by-side visual estimate; model identity and layout/composition are scored separately"
			}
		}
		records.append(record)
	var overview_path := source_root.path_join("world-terrain.png")
	if not FileAccess.file_exists(overview_path):
		missing.append(overview_path)
	var overview_review: Dictionary = Reviews.data.reviewed.get("overview", {})
	var overview_layout: Variant = overview_review.get("layout_similarity_percent")
	var overview_overall: Variant = overview_review.get("overall_similarity_percent")
	var overview_status := "unreviewed" if overview_overall == null else ("pass" if float(overview_overall) >= 30.0 else "needs_work")
	records.push_front({
		"id": 0,
		"type": "top_down_world_overview",
		"name": "世界总览",
		"source_image": "world-terrain.png",
		"source_absolute_path": overview_path,
		"map_landmark_world_xz_m": null,
		"standing_position_world_m": null,
		"standing_surface": null,
		"camera_view": "top_down_orthographic_map",
		"camera_heading_deg": 0.0,
		"camera_pitch_deg": -90.0,
		"camera_north_up": true,
		"world_bounds_m": {
			"min_x": Atlas.BOUNDS.position.x,
			"min_z": Atlas.BOUNDS.position.y,
			"max_x": Atlas.BOUNDS.end.x,
			"max_z": Atlas.BOUNDS.end.y
		},
		"comparison_source_image": overview_path,
		"comparison_game_image": "games/princess/assets/estate_atlas_chart.png",
		"record_note": "俯视全图参考，不属于站在地面拍摄的场景图。",
		"similarity_review": {
			"status": overview_status,
			"model_similarity_percent": null,
			"model_target_percent": null,
			"layout_similarity_percent": overview_layout,
			"layout_target_percent": 90,
			"overall_similarity_percent": overview_overall,
			"overall_target_percent": 30,
			"note": str(overview_review.get("note", "")),
			"method": "top-down overview: model similarity is not applicable; compare region and coast/river layout"
		}
	})
	if not missing.is_empty():
		for path in missing:
			push_error("Reference image is missing: %s" % path)
		quit(1)
		return
	var output := FileAccess.open(output_path, FileAccess.WRITE)
	if output == null:
		push_error("Could not write reference manifest: %s" % output_path)
		quit(1)
		return
	output.store_string(JSON.stringify({
		"schema_version": 1,
		"project": "小妹宇宙",
		"source_root": source_root,
		"score_targets": {"round_acceptance_overall_similarity_percent": 30, "model_reference_percent": 30, "layout_reference_percent": 90},
		"review_protocol": "逐张并排对照原图与游戏视图。整体相似度≥30%作为本轮完成门槛；同时分别记录模型、布局和整体相似度，模型参考目标≥30%、布局参考目标≥90%。未完成目视评审的分数留空。",
		"record_count": records.size(),
		"grounded_scene_count": 100,
		"overview_count": 1,
		"records": records
	}, "\t") + "\n")
	output.close()
	print("ESTATE_REFERENCE_MANIFEST_EXPORTED %d" % records.size())
	quit()


func _v2(value: Vector2) -> Array[float]:
	return [value.x, value.y]


func _v3(value: Vector3) -> Array[float]:
	return [value.x, value.y, value.z]
