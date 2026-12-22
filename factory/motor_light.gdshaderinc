vec3 motor_light(vec3 base, vec2 offset, float power) {
	float d2 = dot(offset,offset);
	float core = 1.0 - smoothstep(2.0,4.2,sqrt(d2));
	float spill = exp(-d2 / 65.0);
	base = mix(base, vec3(0.08,1.0,0.34), power * spill * 0.82);
	base = mix(base, vec3(0.72,1.0,0.55), power * core);
	base += power * spill * vec3(0.0,0.53,0.07);
	return base;
}
