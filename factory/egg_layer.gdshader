shader_type canvas_item;
#include "res://factory/standing_motion.gdshaderinc"

#include "res://factory/motor_light.gdshaderinc"

uniform vec3 lights = vec3(0.0);
uniform vec2 upper_mask = vec2(0.0);
uniform bool rope = false;
uniform bool middle_band = false;
uniform bool behind_wand = false;
varying vec2 point;

void vertex() {
	point = VERTEX;
	VERTEX = standing_position(point);
}

void fragment() {
	int unit = int(UV.x * 5.0);
	if (behind_wand && unit >= 3 && point.x > 313.0) COLOR.a = 0.0;
	// The return wire is baked into the first unit. Tuck it under the middle band.
	if (behind_wand && middle_band && unit == 0 && point.x > 289.0)
		COLOR.a *= smoothstep(rope ? 1413.0 : 1419.0, rope ? 1416.0 : 1422.0, point.y);
	if (unit >= 3) {
		// The lead passes behind the upper buckle or knot.
		if (point.y >= upper_mask.x && point.y < upper_mask.y) COLOR.a = 0.0;
	} else {
		vec2 led = vec2(275.73,1419.95);
		if (unit == 0) led = vec2(190.94, rope ? 1432.52 : 1429.52);
		if (unit == 1) led = vec2(235.73, rope ? 1423.50 : 1422.50);
		COLOR.rgb = motor_light(COLOR.rgb, point - led, lights[unit]);
	}
}
