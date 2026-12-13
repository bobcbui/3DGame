// Keep the island palette and grain function, avoiding a name collision with
// the mainland ground material's existing "grain" sampler.
#define grain pasture_noise
#include "res://games/princess/island/island_paint.gdshaderinc"
#undef grain

float pasture_light(vec2 p) {
	return .52 + .47*(pasture_noise(p*.21)-.5)
		+ .096*sin(dot(p,vec2(.48,.24)) + sin(p.y*.87))
		+ .069*cos(dot(p,vec2(-.19,.39)) + sin(p.x*.55));
}
