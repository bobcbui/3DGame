extends RefCounted
## Horizontal ranges in the combat rules are measured in XZ metres. Aim above
## the height field, but keep props, walls and raised floors in the ray mask.
const EYE:=1.32
const VERTICAL_LIMIT:=14.

static func ray(game,a:Vector3,b:Vector3) -> Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(a,b,1,[game.player.get_rid()])
	return game.player.get_world_3d().direct_space_state.intersect_ray(q)

const Patch:=preload("res://games/princess/estate_ground_patch.gd")

# Reuse the query for all samples in a single grid.
static func surface(game,center:Vector3,radius:float,padding:=0.) -> ArrayMesh:
	var vault:bool=game.dungeons.active()
	var height:Callable
	if vault:
		height=func(_spot:Vector2) -> float: return game.dungeons.Vault.BASE.y+.08
	else:
		var space:PhysicsDirectSpaceState3D=game.player.get_world_3d().direct_space_state
		var query:=PhysicsRayQueryParameters3D.create(center,center+Vector3.DOWN,1,[game.player.get_rid()])
		height=func(spot:Vector2) -> float:
			var floor_point:Vector3=game.estate.ground(spot)
			var y:=Patch.surface_y(space,query,floor_point,1.6,2.)
			return (y if is_finite(y) else floor_point.y)+.12
	return Patch.build(center,radius,height,vault,padding)

static func impact_point(game,p:Vector3,vault_height:=.08) -> Vector3:
	if game.dungeons.active(): return Vector3(p.x,game.dungeons.Vault.BASE.y+vault_height,p.z)
	var ground:Vector3=game.estate.ground(Vector2(p.x,p.z))
	var query:=PhysicsRayQueryParameters3D.create(ground,ground+Vector3.DOWN,1,[game.player.get_rid()])
	var y:=Patch.surface_y(game.player.get_world_3d().direct_space_state,query,ground,1.6,2.)
	if is_finite(y): ground.y=y
	return ground+Vector3.UP*.12

# Never elevate a lane to the top of a wall. Only the continuous landscape
# supplies its grade. A convex ridge can occlude the far end; in that case
# find the last visible chest-height point, with a bounded number of probes.
static func lane_end(game,start:Vector3,direction:Vector3,distance:float) -> Vector3:
	var end:=start+direction*distance
	if game.dungeons.active():
		return ray(game,start,end).get("position",end)
	var visible:=start
	var lo:=0.
	var hi:=distance
	var reach:=distance
	for i in 7:
		end=start+direction*reach
		end.y=game.estate.ground(Vector2(end.x,end.z)).y+EYE
		if absf(end.y-start.y)>VERTICAL_LIMIT:
			hi=reach
		else:
			var hit:=ray(game,start,end)
			if hit.is_empty():
				if i==0: return end
				visible=end
				lo=reach
			elif hit.normal.y<.55:
				return hit.position
			else:
				hi=reach
				if lo==0.:
					lo=clampf((Vector3(hit.position)-start).dot(direction),0.,reach)
					visible=Vector3(hit.position)
		if hi-lo<.12: break
		reach=(lo+hi)*.5
	return visible
