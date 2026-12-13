extends RefCounted
## Materialize one streamed village. Keep lights, threshold markers and bodies
## under the same root so unloading a village releases all its interactions.

const Plan := preload("res://games/princess/estate_village_plan.gd")
const Landmark := preload("res://games/princess/estate_landmark.gd")
const Houses := {
	"atlas_country_tall_cottage": preload("res://games/princess/assets/atlas_country_tall_cottage.glb"),
	"atlas_country_farmhouse": preload("res://games/princess/assets/atlas_country_farmhouse.glb"),
	"atlas_highland_pasture_hut": preload("res://games/princess/assets/atlas_highland_pasture_hut.glb"),
	"atlas_winter_watchhouse": preload("res://games/princess/assets/atlas_winter_watchhouse.glb"),
	"atlas_winter_cottage": preload("res://games/princess/assets/atlas_winter_cottage.glb"),
}
const Pear := preload("res://games/princess/assets/atlas_country_pear_blossom.glb")
const Fir := preload("res://games/princess/assets/atlas_winter_snow_fir.glb")
const FlowerBed := preload("res://games/princess/assets/atlas_port_flower_bed.glb")
const Lavender := preload("res://games/princess/assets/atlas_inn_lavender_bed.glb")

static func build(world, parent: Node3D, village: Dictionary) -> void:
	var plots: Array = village.get("plots", [])
	var title: String = village.get("name", "")
	var occupied := PackedVector3Array()
	for i in plots.size():
		var plot: Dictionary = plots[i]
		var center: Vector2 = plot.center
		var yaw: float = plot.yaw
		var house := Landmark.building(world, parent, Houses[plot.model], world.ground(center), yaw, Plan.HOUSE_SCALE)
		world._finish_stone(house, true)
		world.lighting.register_lantern(house)

		# In plan coordinates +Y maps to local +Z. Keep the entrance clear
		# even on a bend where a neighbouring driveway passes a garden.
		var half: Vector2 = plot.half
		var side := 1.0 if i % 2 == 0 else -1.0
		var garden := center + Vector2(side * maxf(2.65, half.x - 1.35), half.y + 1.2).rotated(-yaw)
		if _reserve(village, occupied, garden, 1.15):
			var lavender: bool = plot.model in ["atlas_country_farmhouse", "atlas_winter_watchhouse"]
			var bed := Landmark.place(parent, Lavender if lavender else FlowerBed, world.ground(garden), yaw, .67 if lavender else 1.0)
			world._finish_stone(bed)
			var size := Vector3(2.91, .38, 1.48) if lavender else Vector3(1.84, .46, .92)
			world.solid(bed, Vector3.UP * size.y * .5, size)

		var lamp_at := center + Vector2(-side * 2.62, half.y + .8).rotated(-yaw)
		if _reserve(village, occupied, lamp_at, .55):
			var lamp := Landmark.place(parent, world.STONE_LAMP, world.ground(lamp_at), yaw)
			world.lighting.register_lantern(lamp, true)
			var height: float = world.GARDEN_LAMP_HEIGHT
			world.solid(lamp, Vector3.UP * height * .5, Vector3(.29, height, .29))

		var corner := center + Vector2(-side * half.x, half.y + 3.2).rotated(-yaw)
		if not title.is_empty() and _reserve(village, occupied, corner, 1.15):
			Landmark.waymarker(world, parent, world.ground(corner), yaw, title, Color("fff0bf"), 58.0)
			title = ""
		elif _reserve(village, occupied, corner, 1.9):
			var winter := String(plot.model).begins_with("atlas_winter_")
			var tree := Landmark.place(parent, Fir if winter else Pear, world.ground(corner), yaw + i, .65 if winter else .86)
			world.solid(tree, Vector3.UP * 1.4, Vector3(.44, 2.8, .44))

static func _reserve(village: Dictionary, occupied: PackedVector3Array, point: Vector2, radius: float) -> bool:
	var paths: Array = village.get("paths", [])
	for index in paths.size():
		var path: PackedVector2Array = paths[index]
		var clearance := radius + Plan.road_half_width(index)
		for i in range(1, path.size()):
			var nearest := Geometry2D.get_closest_point_to_segment(point, path[i-1], path[i])
			if nearest.distance_squared_to(point) < clearance * clearance:
				return false
	for lot: Dictionary in village.plots:
		if Plan.plot_distance(point, lot) < radius:
			return false
	for other in occupied:
		if point.distance_to(Vector2(other.x, other.y)) < other.z + radius:
			return false
	occupied.append(Vector3(point.x, point.y, radius))
	return true
