shader_type canvas_item;
render_mode unshaded;

// Only the ground receives light from the grilles. World coordinates prevent
// the shafts or the reflected highlights from following the scrolling camera.
varying vec2 floor_pos;
void vertex() {
	floor_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(floor_pos * 2.0) * 0.5;
	float diagonal = p.x + p.y * 0.53;
	float slat = mod(diagonal, 124.0);
	float skylight = smoothstep(3.0, 14.0, slat) * (1.0-smoothstep(39.0, 46.0, slat));
	float grille = 1.0 - smoothstep(2.0,5.0,abs(slat-30.0))*0.68;
	float room = sin(p.x*.027 + p.y*.009) * sin(p.y*.035);
	float lit = (0.22+0.18*sin(p.y*.038 + p.x*.019)) * skylight * grille;
	vec3 color = COLOR.rgb * (vec3(0.78,0.81,0.94) + room*.185);
	color += lit * vec3(0.29,0.46,0.54);
	COLOR.rgb = color;
}
