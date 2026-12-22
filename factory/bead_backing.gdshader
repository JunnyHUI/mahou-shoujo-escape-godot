shader_type canvas_item;
uniform sampler2D plate : source_color, filter_linear, repeat_disable;
uniform bool pearl = false;
uniform float painted_pair = 0.;

void fragment() {
	vec2 p = UV/TEXTURE_PIXEL_SIZE;
	if (abs(p.x-404.) < 82. && p.y > 280.) {
		float width = 80.-24.*smoothstep(438.,493.,p.y);
		float mask = 1.-smoothstep(width-14.,width,abs(p.x-404.));
		// Leave the painted fold between the second and third crystals intact.
		float join = smoothstep(546.,550.,p.y)*(1.-smoothstep(550.,570.,p.y));
		mask *= 1.-painted_pair*join*smoothstep(4.,12.,abs(p.x-402.));
		mask *= smoothstep(280.,312.,p.y)*(1.-smoothstep(723.,740.,p.y));
		vec2 uv = (p-vec2(300.,280.)+vec2(pearl ? 210. : 0.,0.))/vec2(420.,460.);
		COLOR.rgb = mix(COLOR.rgb,texture(plate,uv).rgb,mask);
	}
}
