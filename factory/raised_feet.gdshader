shader_type canvas_item;
render_mode unshaded;

uniform sampler2D poses : filter_nearest, repeat_disable;
uniform int vertex_count;
uniform vec2 travel;
uniform float motion_frame;
uniform bool bound_sole;
uniform bool bound_toes;
varying vec4 tint;

vec3 pose_at(int vertex, int frame) {
	int k = frame * vertex_count + vertex;
	int w = textureSize(poses, 0).x;
	return texelFetch(poses, ivec2(k % w, k / w), 0).rgb;
}

void vertex() {
	vec3 pose = mix(pose_at(VERTEX_ID, int(floor(motion_frame))),
		pose_at(VERTEX_ID, int(ceil(motion_frame))), fract(motion_frame));
	VERTEX += (pose.rg * 255.0 - vec2(128.0)) * travel / 127.0;
	COLOR.a *= pose.b;
	tint = COLOR;
}

void fragment() {
#include "res://factory/portrait_guard.gdshaderinc"
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	// Use the same deforming triangles for both variations. Bounds lie in
	// identical texels on either side of the relevant detail.
	vec2 p = UV * vec2(2048.0,4096.0) - 8.0;
	if (p.x > 980.0 && p.x < 1300.0 &&
			((bound_toes && p.y > 30.0 && p.y < 152.0) ||
			(bound_sole && p.y >= 152.0 && p.y < 348.0))) {
		COLOR = tint * textureGrad(TEXTURE, UV + vec2(0.0, 2208.0 / 4096.0), dx, dy);
	}
}
