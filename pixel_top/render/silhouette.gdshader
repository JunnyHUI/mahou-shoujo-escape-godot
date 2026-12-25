shader_type canvas_item;
render_mode unshaded;

// Keep the sprite's outline and discard its painted illumination.
varying vec3 material_data;

void vertex(){
	material_data = COLOR.rgb;
}

void fragment(){
	COLOR = vec4(material_data, smoothstep(.18,.92,texture(TEXTURE,UV).a));
}
