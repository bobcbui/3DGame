extends SceneTree
## Rebuild the terrain mask after editing the island's route graph.

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Trails := preload("res://games/cultivation/cultivation_ground_trails.gd")

func _initialize() -> void:
	var image := Trails.bake(Data.atlas_sites(), Data.Waypoints.routes())
	var result := image.save_png(Trails.ATLAS)
	if result != OK:
		push_error("Could not save island ground trail mask")
	quit(result)
