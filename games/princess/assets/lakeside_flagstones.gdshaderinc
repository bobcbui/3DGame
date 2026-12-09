uniform vec4 paving_gate;

vec3 paint_gate_flagstones(vec2 at, vec3 ground_color, float grit) {
	vec2 offset = at - paving_gate.xy;
	if (dot(offset,offset) > 57.0 || dot(paving_gate.zw,paving_gate.zw) < .5) {
		return ground_color;
	}
	vec2 across = paving_gate.zw;
	vec2 local = vec2(dot(offset,across),dot(offset,vec2(-across.y,across.x)));
	vec2 edge = vec2(2.95,4.70)-abs(local);
	float apron = smoothstep(-.16,.34,min(edge.x,edge.y));
	vec2 cells = local/vec2(.82,.69);
	cells.x += mod(floor(cells.y),2.0)*.5;
	cells += vec2(sin(local.y*8.8),cos(local.x*7.3))*.039;
	vec2 cell = floor(cells);
	vec2 within = min(fract(cells),1.0-fract(cells));
	float mortar = min(within.x,within.y);
	float field = fract(sin(dot(cell,vec2(31.36,74.69)))*14934.712);
	vec3 stone = mix(vec3(.30,.36,.42),vec3(.64,.61,.54),field*.83)*(.86+grit*.28);
	stone *= mix(.49,1.0,smoothstep(.021,.089,mortar));
	return mix(ground_color,stone,apron);
}
