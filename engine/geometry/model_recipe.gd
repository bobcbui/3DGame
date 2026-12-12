extends Resource
## Reusable game asset declaration. Fields and scans are local project data.
## Never use a visual scan to derive a gameplay collision or a movable part.

enum Kind {
	TERRAIN, BUILDING, CAVE, ROCK,
	CHARACTER, VEHICLE, WEAPON, INTERACTIVE,
	SCAN, DISTANT_BUILDING, COMPLEX_LANDSCAPE, STATIC_DECORATION
}
enum Backend { SDF, MESH, GAUSSIAN }

@export var kind: Kind = Kind.BUILDING
@export var field: Dictionary = {}
@export var bounds := AABB()
@export_range(.00075, 2.0, .00025) var step := .1
@export_file("*.splat", "*.ply") var scan_path: String
@export var mesh: Mesh
@export var scene: PackedScene
@export var material: Material
@export var solid := false


func preferred() -> Backend:
	match kind:
		Kind.TERRAIN, Kind.BUILDING, Kind.CAVE, Kind.ROCK:
			return Backend.SDF
		Kind.SCAN, Kind.DISTANT_BUILDING, Kind.COMPLEX_LANDSCAPE, Kind.STATIC_DECORATION:
			return Backend.GAUSSIAN
		_:
			return Backend.MESH


## For optional visual tiles the original PackedScene is also the fallback.
## Explicit paths always win. Mesh and SDF routes never probe the filesystem.
func scan_source() -> String:
	if not scan_path.is_empty(): return scan_path
	if scene and not scene.resource_path.is_empty():
		var base := scene.resource_path.get_basename()
		for suffix: String in [".splat", ".ply"]:
			if FileAccess.file_exists(base + suffix): return base + suffix
	return ""
