// Inline the built-in texture reads for both Godot rendering backends.
// Sample across the sheet so white highlights and costume panels stay intact.
	ivec2 sheet_size = textureSize(TEXTURE, 0);
	vec4 sheet_corner = texelFetch(TEXTURE, ivec2(0), 0);
	if (sheet_size.x <= 1 || sheet_size.y <= 1 || (sheet_corner.a == 1.0
		&& sheet_corner == texelFetch(TEXTURE, sheet_size - ivec2(1), 0)
		&& sheet_corner == texelFetch(TEXTURE, sheet_size / 2, 0))) discard;
