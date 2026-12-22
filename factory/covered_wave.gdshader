shader_type canvas_item;
#include "res://factory/standing_motion.gdshaderinc"
#include "res://factory/motor_wave.gdshaderinc"

uniform bool sealed_suit = false;
uniform vec2 chest_wave = vec2(0.0);
uniform vec2 lower_wave = vec2(0.0);
varying vec2 offset;
varying vec2 wave;

void vertex() {
	// Move the center with the portrait, preserving circular ripples during bends.
	offset = UV;
	vec2 center = VERTEX - offset;
	wave = center.y < 1000.0 ? chest_wave : lower_wave;
	if (sealed_suit) {
		// Type II is static. Foreshorten the far arcs to fit the 40 px edge margin.
		if (center.x > 600.0) offset.x *= 2.0;
	} else {
		VERTEX = standing_position(center) + offset;
	}
}

void fragment() {
	COLOR = pulse_arcs(offset, wave);
	COLOR.a *= 0.85 * step(0.01, wave.y);
}
