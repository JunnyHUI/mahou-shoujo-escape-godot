shader_type canvas_item;
render_mode unshaded;

uniform float reach;
uniform float source_reach;
uniform float travelled;
uniform float progress;
uniform bool loud;
varying vec2 offset;

void vertex() {
	offset = VERTEX;
}

void fragment() {
	float distance_here = length(offset);
	float radius = progress * (source_reach + 24.0) - travelled;
	if (radius < 0.0 || distance_here > reach) { discard; }
	float d = radius - distance_here;
	float width = loud ? 1.3 : 0.9;
	float band = abs(d);
	if (loud) {
		band = min(band, abs(d - 12.0));
	}
	float line = 1.0 - smoothstep(width * 0.45, width, band);
	float halo = 1.0 - smoothstep(0.0, 5.0, band);
	float strength = max(0.0, reach - distance_here) / max(1.0, source_reach);
	float fade = (0.15 + 0.85 * sqrt(strength)) * (1.0 - smoothstep(0.92, 1.0, progress));
	vec3 color = loud ? vec3(1.0, 0.72, 0.48) : vec3(0.65, 0.87, 1.0);
	COLOR = vec4(color, (line * 0.62 + halo * 0.19) * fade);
}
