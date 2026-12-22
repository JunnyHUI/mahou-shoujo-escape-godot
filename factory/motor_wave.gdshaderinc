vec4 pulse_arcs(vec2 p, vec2 pulse) {
	float r = length(p);
	float aa = clamp(fwidth(r) * 0.55, 0.6, 3.5);
	float strength = pulse.y;
	float taper = 1.0 - smoothstep(0.26, 0.58 + 0.13 * strength, abs(p.y) / max(r, 1.0));
	float core = 0.0;
	float rim = 0.0;
	for (int i = 0; i < 2; i++) {
		float t = clamp((pulse.x - float(i) * 0.22) / 0.78, 0.0, 1.0);
		float fade = smoothstep(0.0, 0.13, t) * (1.0 - smoothstep(0.43, 1.0, t));
		float gap = abs(r - 38.0 - (22.0 + 13.0 * strength) * t * (1.5 - 0.5*t));
		float width = (1.65 + 0.65 * strength) * taper;
		core = max(core, fade * (1.0 - smoothstep(width-aa, width+aa, gap)));
		rim = max(rim, fade * (1.0 - smoothstep(width, width+5.0, gap)));
	}
	return vec4(mix(vec3(0.36,0.19,0.58),vec3(0.91,0.99,1.0),core),
		taper * (0.74 + 0.26 * strength) * (0.54 * rim + 0.46 * core));
}
