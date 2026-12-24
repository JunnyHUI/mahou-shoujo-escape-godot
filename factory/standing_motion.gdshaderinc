// Portrait atlases reserve a transparent outer margin, even on white costumes.
#define CLEAR_MARGIN(tex) (texelFetch(tex, ivec2(0), 0).a < 0.1)
#ifdef PORTRAIT_COMPAT
#define PLATE_FILTER filter_linear
#define SAMPLE_PLATE(tex, coords, dx, dy) texture(tex, coords)
#else
#define PLATE_FILTER filter_linear_mipmap
#define SAMPLE_PLATE(tex, coords, dx, dy) textureGrad(tex, coords, dx, dy)
uniform sampler2D pose_field : filter_linear, repeat_disable;
#ifdef LEG_MOTION_ATLAS
uniform sampler2D motion_fields : filter_linear, repeat_disable;
vec4 motion_sample(vec2 uv, vec2 extent, float top) {
	vec2 pixel = clamp(uv * extent, vec2(0.5), extent - 0.5);
	return textureLod(motion_fields, (pixel + vec2(0.0, top)) / vec2(248.0, 1224.0), 0.0);
}
#else
uniform sampler2D gaze_field : filter_linear, repeat_disable;
uniform sampler2D chest_field : filter_linear, repeat_disable;
uniform sampler2D turn_field : filter_linear, repeat_disable;
#endif
#endif
uniform float torso_turn = 0.0;
uniform bool bound_figure = true;
uniform vec2 chest_offset = vec2(0.0);
uniform vec2 idle_pose = vec2(0.0);
uniform vec2 look = vec2(0.0);
uniform int eye_profile = -1;

uniform bool suit_enabled = false;
uniform bool suit_rear = false;
uniform vec4 suit_pose = vec4(0.0);

#ifdef PORTRAIT_COMPAT
// Keep all overlays on one continuous deformation without sampling textures in vertex().
vec2 standing_shift(vec2 position_uv) {
	float weight = 1.0 - smoothstep(0.18, 0.91, position_uv.y);
	return weight * vec2(9.0 * suit_pose.x + 2.0 * suit_pose.y, -2.5 * suit_pose.z + suit_pose.w);
}
#else
// Cubism parameter deltas, packed in two 64x160 grids and a 64x64 eye grid.
vec4 suit_field(vec2 uv) {
	return textureLod(pose_field, (uv + 0.5) / vec2(64.0, 384.0), 0.0) * 255.0 - 128.0;
}

vec2 standing_shift(vec2 position_uv) {
	vec2 uv = position_uv * vec2(63.0, 159.0);
	vec4 body = suit_field(uv) * 0.25;
	vec4 follow = suit_field(uv + vec2(0.0, 160.0)) * 0.25;
	return body.xy * suit_pose.x + body.zw * suit_pose.y
		+ follow.xy * suit_pose.z + follow.zw * suit_pose.w;
}

vec2 suit_position(vec2 p) {
	vec2 canvas = suit_rear ? vec2(1200.0, 3076.0) : vec2(662.0, 2410.0);
	vec2 result = p + standing_shift(p / canvas);
	if (suit_rear || eye_profile == 1) {
		vec2 eye = suit_rear ? (p - vec2(268.0, 390.0)) / vec2(216.0, 200.0)
			: (p - vec2(212.0, 250.0)) / vec2(248.0, 100.0);
		if (all(greaterThanEqual(eye, vec2(0.0))) && all(lessThanEqual(eye, vec2(1.0)))) {
			vec4 iris = suit_field(eye * 63.0 + vec2(0.0, 320.0)) / 12.0;
			result += iris.xy * look.x + iris.zw * look.y;
		}
	}
	return result;
}

vec2 base_position(vec2 p) {
	vec4 shift = (textureLod(pose_field, p / vec2(662.0, 2410.0), 0.0) * 255.0 - 128.0) / 7.0;
	vec2 result = p + shift.xy * idle_pose.x + shift.zw * idle_pose.y;
#ifdef LEG_MOTION_ATLAS
	vec4 turn = (motion_sample(p / vec2(662.0, 2410.0), vec2(84.0, 304.0), 0.0) * 255.0 - 128.0) / 7.0;
#else
	vec4 turn = (textureLod(turn_field, p / vec2(662.0, 2410.0), 0.0) * 255.0 - 128.0) / 7.0;
#endif
	float hips = 0.325 * torso_turn + 1.125 * sign(torso_turn) * max(abs(torso_turn) - 0.4, 0.0);
	result += turn.xy * torso_turn + turn.zw * hips;
	vec2 chest_uv = (p - vec2(80.0, 500.0)) / vec2(512.0, 400.0);
#ifdef LEG_MOTION_ATLAS
	vec2 weights = motion_sample(chest_uv, vec2(128.0, 100.0), 424.0).rg;
#else
	vec2 weights = textureLod(chest_field, clamp(chest_uv, vec2(0.0), vec2(1.0)), 0.0).rg;
#endif
	result += chest_offset * (bound_figure ? weights.g : weights.r);
	return result;
}

#endif

// The portrait node follows the shoulders. Leave the whole contact band
// rigid so each ring and its mesh vertices have the same screen transform.
uniform vec4 hook_bend = vec4(0.0);
vec2 hook_follow(float y) {
	if (hook_bend.w <= 0.0) return vec2(0.0);
	float h = y / hook_bend.w;
	return hook_bend.xy * (1.0 - smoothstep(0.30, 0.78, h))
		+ vec2(hook_bend.z, 0.0) * smoothstep(1.22, 2.45, h);
}

vec2 standing_position(vec2 p) {
#ifdef PORTRAIT_COMPAT
	vec2 position_uv = p / (suit_rear ? vec2(1200.0, 3076.0) : vec2(662.0, 2410.0));
	float weight = 1.0 - smoothstep(0.15, 0.78, position_uv.y);
	vec2 delta = weight * vec2(3.0 * idle_pose.x + 7.0 * torso_turn, -2.5 * idle_pose.y);
	return p + (suit_enabled ? standing_shift(position_uv) : delta) + hook_follow(p.y);
#else
	vec2 result = (suit_enabled ? suit_position(p) : base_position(p)) + hook_follow(p.y);
	// Expression overlays retain their own gaze profiles.
	if (suit_enabled && (suit_rear || eye_profile == 1)) return result;
	vec2 eye = (p - vec2(212.0, 250.0)) / vec2(248.0, 100.0);
	if (eye_profile >= 0 && all(greaterThanEqual(eye, vec2(0.0))) && all(lessThanEqual(eye, vec2(1.0)))) {
		vec2 gaze_uv = vec2(eye.x, (float(eye_profile) + eye.y) / 7.0);
#ifdef LEG_MOTION_ATLAS
		float weight = motion_sample(gaze_uv, vec2(248.0, 700.0), 524.0).r;
#else
		float weight = textureLod(gaze_field, gaze_uv, 0.0).r;
#endif
		result += weight * vec2(6.0, 2.7) * look;
	}
	return result;
#endif
}
