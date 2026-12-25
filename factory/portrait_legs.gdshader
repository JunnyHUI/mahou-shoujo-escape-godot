shader_type canvas_item;
#define LEG_MOTION_ATLAS
#include "res://factory/standing_motion.gdshaderinc"
uniform sampler2D ankle_cuffs : source_color, PLATE_FILTER, repeat_disable;
uniform sampler2D metal_plates : source_color, PLATE_FILTER, repeat_disable;
uniform sampler2D heel_plates : source_color, PLATE_FILTER, repeat_disable;

uniform sampler2D equipped_legs : source_color, PLATE_FILTER, repeat_disable;
uniform sampler2D rope_legs : source_color, PLATE_FILTER, repeat_disable;
uniform bool rope_upper = false;
uniform bool suit_footprint = false;
uniform float lining_weight = 0.0;
uniform bool fitted_waist = false;
uniform sampler2D foot_plate : source_color, PLATE_FILTER, repeat_disable;
uniform float calf_shift = 0.0;
uniform bool wearing_heels = false;
uniform int cuff_pose = 0;
uniform int cuff_level = 0;
uniform int worn_slots = 0;
uniform int rope_slots = 0;
uniform int advanced_slots = 0;
uniform int navy_slots = 0;
varying vec4 tint;

// In portrait pixels, each cut falls in the unchanged cloth between two straps.
const float CUTS[7] = float[7](1334.0, 1468.0, 1622.0, 1810.0, 1970.0, 2180.0, 2320.0);

bool spread_legs() {
	return cuff_pose == 1 || cuff_pose == 4 || cuff_pose == 5;
}

void vertex() {
	vec2 p = VERTEX;
	VERTEX = standing_position(p);
	// Tuck only the base silhouette under the source plate. Its layer keeps the original UVs.
	if (fitted_waist && abs(p.y - 984.0) < 48.0) {
		float dy = abs(p.y - 984.0);
		float left = 1.0 - smoothstep(12.0, 36.0, abs(p.x - 132.0));
		float right = 1.0 - smoothstep(14.0, 34.0, abs(p.x - 534.0));
		VERTEX.x += 10.5 * left * (1.0 - smoothstep(0.0, 38.0, dy))
			- 8.3 * right * (1.0 - smoothstep(0.0, 46.0, dy));
	}
#ifndef PORTRAIT_COMPAT
	if (spread_legs() && p.y >= 1468.0) {
		vec2 field_uv = (p - vec2(0.0, 1468.0)) / vec2(662.0, 942.0);
		vec4 field = (motion_sample(field_uv, vec2(84.0, 120.0), 304.0) * 255.0 - 128.0) / 4.0;
		VERTEX += field.xy * max(calf_shift, 0.0) + field.zw * max(-calf_shift, 0.0);
	}
#endif
	tint = COLOR;
}

vec4 cuff_finish(vec4 base, vec4 navy) {
	if (cuff_level == 4) return navy;
	// The two atlases differ only on leather. Keep the original chain and lining detail.
	float mask = smoothstep(0.0, 0.14, base.r - navy.r);
	base.rgb = mix(base.rgb, base.g * vec3(0.81, 0.78, 0.86), mask);
	return base;
}

// Each band of the atlas includes spare rows for minification at HUD scale.
vec4 cuff_pixel(float x, float row, vec2 dx, vec2 dy, bool use_pair) {
	vec2 uv = vec2(x * 0.5, row / 2400.0);
	vec2 full = vec2(2.0, 1.0);
	vec4 base = use_pair ? SAMPLE_PLATE(metal_plates, uv * full, dx * full, dy * full) : SAMPLE_PLATE(ankle_cuffs, uv, dx, dy);
	// Only the three ankle plates use the cuff grade. Knee bands have their own slots.
	bool ankle = (row >= 312.0 && row < 960.0) || (row >= 1472.0 && row < 1744.0) || row >= 2128.0;
	if (ankle && cuff_level >= 3) {
		vec4 navy = use_pair ? SAMPLE_PLATE(foot_plate, uv * full, dx * full, dy * full)
			: SAMPLE_PLATE(ankle_cuffs, uv + vec2(0.5, 0.0), dx, dy);
		return cuff_finish(base, navy);
	}
	return base;
}

// One column per grade, with spread knees and the shoe insert below the standing pose.
vec4 rope_pixel(float x, float row, int band, vec2 dx, vec2 dy) {
	float column = (navy_slots & band) != 0 ? 2.0 : ((advanced_slots & band) != 0 ? 1.0 : 0.0);
	vec2 uv = vec2((x + column) / 3.0, row / 1792.0);
	return SAMPLE_PLATE(rope_legs, uv, dx, dy);
}

void fragment() {
#include "res://factory/portrait_guard.gdshaderinc"
	float height = float(textureSize(TEXTURE, 0).y);
	float leg_height = float(textureSize(equipped_legs, 0).y);
	vec2 gear_uv = UV;
	if (suit_footprint) {
		// The suit's feet are wider and shifted on the same 662 x 2410 canvas.
		// Map only equipment samples back to the shared foot and shoe plates.
		gear_uv.x = ((UV.x * 662.0 - 352.0) / 1.266 + 330.0) / 662.0;
		gear_uv.y += 10.5 / height;
	}
	float row = gear_uv.y * height;
	// Placeholders can be larger than one pixel. The cuff margin must be clear.
	bool cuffs_ready = cuff_pose > 0 && cuff_pose <= 5 && textureSize(ankle_cuffs, 0) == ivec2(1324, 2400)
		&& CLEAR_MARGIN(ankle_cuffs);
	bool use_pair = !cuffs_ready && cuff_pose == 1 && textureSize(metal_plates, 0) == ivec2(662, 2400)
		&& textureSize(foot_plate, 0) == ivec2(662, 2400) && CLEAR_MARGIN(metal_plates) && CLEAR_MARGIN(foot_plate);
	bool rope_ready = textureSize(rope_legs, 0) == ivec2(1986, 1792) && CLEAR_MARGIN(rope_legs);
	// Match the two mesh rows of UpperRope.front_frame without double-blending hair.
	if (lining_weight > 0.0) {
		// Fade the alternate lengths of loose hair beside the outer silhouette.
		float sides = smoothstep(175.0, 252.0, abs(gear_uv.x * 662.0 - 331.0));
		COLOR.a *= 1.0 - sides * lining_weight * smoothstep(450.0, 650.0, row) * (1.0 - smoothstep(1040.0, 1250.0, row));
	}
	if (rope_upper && row >= 408.0 && row < 936.0) {
		COLOR.a = 0.0;
	}
	// Choose the mip level from continuous portrait coordinates, before switching atlas bands.
	vec2 gear_dx = dFdx(gear_uv);
	vec2 gear_dy = dFdy(gear_uv);
	vec2 leg_scale = vec2(1.0 / 3.0, height / leg_height);
	vec2 cuff_uv = vec2(gear_uv.x * 0.5, row / 2400.0);
	vec2 cuff_dx = dFdx(cuff_uv);
	vec2 cuff_dy = dFdy(cuff_uv);
	vec2 rope_uv = vec2(gear_uv.x / 3.0, row / 1792.0);
	vec2 rope_dx = dFdx(rope_uv);
	vec2 rope_dy = dFdy(rope_uv);
	// The dedicated shackle atlas holds four 320px strips.
	float atlas_height = float(textureSize(heel_plates, 0).y);
	vec2 metal_uv = vec2(gear_uv.x, (row - 1888.0) / 1280.0);
	vec2 metal_dx = dFdx(metal_uv);
	vec2 metal_dy = dFdy(metal_uv);
	float leg_y = (row - (height - leg_height)) / leg_height;
	if (worn_slots != 0 && (leg_y >= 0.0 || ((rope_slots & 1) != 0 && row >= 1168.0))) {
		int slot = 0;
		for (int i = 0; i < 7; i++) {
			if (row < CUTS[i]) break;
			slot++;
		}
		// The mid-calf rope runs lower than leather and already has a clear shin gap.
		float start = (rope_slots & (1 << 4)) != 0 ? CUTS[4] : 1904.0;
		if (cuff_pose >= 5 && row >= start && row < CUTS[5]) {
			// Spread, spread in heels, short without visible chain, single connector.
			int band = cuff_pose == 5 ? int(wearing_heels) : cuff_pose - 4;
			metal_uv.y += float(band) * 0.25;
			if (textureSize(metal_plates, 0) == ivec2(662, 1280) && CLEAR_MARGIN(metal_plates)) {
				COLOR = SAMPLE_PLATE(metal_plates, metal_uv, metal_dx, metal_dy) * tint;
			} else if (textureSize(heel_plates, 0) == ivec2(1986, 1984) && CLEAR_MARGIN(heel_plates)) {
				// Older shoe sheets also carry the same strips in their third column.
				vec2 scale = vec2(1.0 / 3.0, 1280.0 / atlas_height);
				COLOR = SAMPLE_PLATE(heel_plates, (metal_uv + vec2(2.0, 0.0)) * scale, metal_dx * scale, metal_dy * scale) * tint;
			}
		} else if (((cuff_pose == 4 || cuff_pose == 5) && row >= 1768.0) ||
			(slot == 7 && (worn_slots & (1 << 7)) != 0 && (rope_slots & (1 << 7)) == 0)) {
			float foot_height = float(textureSize(foot_plate, 0).y);
			vec2 foot_scale = vec2(1.0, height / foot_height);
			vec2 foot_uv = vec2(gear_uv.x, (row - (height - foot_height)) / foot_height);
			if ((foot_height == 658.0 || foot_height == 106.0 || foot_height == 1226.0)
				&& textureSize(foot_plate, 0).x == 662 && CLEAR_MARGIN(foot_plate)) {
				COLOR = SAMPLE_PLATE(foot_plate, foot_uv, gear_dx * foot_scale, gear_dy * foot_scale) * tint;
			}
		} else if (spread_legs() && row >= CUTS[1]) {
			float atlas_y = row - 1456.0;
			const int above_knee = 1 << 2;
			const int below_knee = 1 << 3;
			if ((worn_slots & above_knee) != 0 && row < 1576.0) {
				atlas_y = row - 1456.0 + ((advanced_slots & above_knee) != 0 ? 1936.0 : 1744.0);
			} else if ((worn_slots & below_knee) != 0 && row >= 1576.0 && row < 1768.0) {
				atlas_y = row - 1560.0 + ((advanced_slots & below_knee) != 0 ? 1232.0 : 992.0);
			}
			int band_slot = row < 1576.0 ? above_knee : below_knee;
			if (row < 1768.0 && rope_ready && (rope_slots & band_slot) != 0) {
				float knee_y = row < 1576.0 ? row - 1456.0 + 1280.0 : row - 1560.0 + 1456.0;
				COLOR = rope_pixel(gear_uv.x, knee_y, band_slot, rope_dx, rope_dy) * tint;
			} else if (row < 1768.0 && use_pair && (navy_slots & band_slot) != 0) {
				COLOR = SAMPLE_PLATE(foot_plate, vec2(gear_uv.x, atlas_y / 2400.0), gear_dx, gear_dy) * tint;
			} else if (row < 1768.0 && cuffs_ready && (navy_slots & band_slot) != 0) {
				COLOR = SAMPLE_PLATE(ankle_cuffs, vec2((gear_uv.x + 1.0) * 0.5, atlas_y / float(textureSize(ankle_cuffs, 0).y)), cuff_dx, cuff_dy) * tint;
			} else if (cuffs_ready || use_pair) {
				vec4 cuff = cuff_pixel(gear_uv.x, atlas_y, cuff_dx, cuff_dy, use_pair) * tint;
				// The open stance starts on bare thigh before the upper knee strap.
				COLOR = mix(COLOR, cuff, smoothstep(CUTS[1], CUTS[1] + 44.0, row));
			}
		} else if (cuffs_ready && cuff_pose == 2 && slot == 5) {
			COLOR = cuff_pixel(gear_uv.x, row - 1960.0 + 1472.0, cuff_dx, cuff_dy, false) * tint;
		} else if (cuffs_ready && cuff_pose == 3 && row >= CUTS[4] && row < 2192.0) {
			COLOR = cuff_pixel(gear_uv.x, row - 1960.0 + 2128.0, cuff_dx, cuff_dy, false) * tint;
		} else if ((rope_slots & (1 << slot)) != 0) {
			if (rope_ready) COLOR = rope_pixel(gear_uv.x, row - 1168.0, 1 << slot, rope_dx, rope_dy) * tint;
		} else if ((worn_slots & (1 << slot)) != 0 && textureSize(equipped_legs, 0) == ivec2(1986, 1226) && CLEAR_MARGIN(equipped_legs)) {
			float column = (navy_slots & (1 << slot)) != 0 ? 2.0 : ((advanced_slots & (1 << slot)) != 0 ? 1.0 : 0.0);
			vec2 plate_uv = vec2((gear_uv.x + column) / 3.0, leg_y);
			COLOR = SAMPLE_PLATE(equipped_legs, plate_uv, gear_dx * leg_scale, gear_dy * leg_scale) * tint;
		}
	}
	// The silver spread plate already replaces the leather hardware on the shoes.
	float seam = cuff_pose == 1 ? 1948.0 : (cuff_pose == 5 ? 2180.0 : 2168.0);
	if (wearing_heels && textureSize(heel_plates, 0) == ivec2(1986, 1984) && CLEAR_MARGIN(heel_plates) && row >= seam) {
		const int sole = 1 << 6;
		int band = cuff_pose == 1 || cuff_pose == 5 ? 0 : 1;
		if ((worn_slots & sole) != 0 && (rope_slots & sole) == 0) {
			band = (advanced_slots & sole) != 0 ? 2 : 3;
		}
		vec2 heel_uv = vec2(gear_uv.x / 3.0, (row - 1936.0 + 496.0 * float(band)) / atlas_height);
		vec2 heel_dx = gear_dx * vec2(1.0 / 3.0, height / atlas_height);
		vec2 heel_dy = gear_dy * vec2(1.0 / 3.0, height / atlas_height);
		vec4 shoe = SAMPLE_PLATE(heel_plates, heel_uv, heel_dx, heel_dy);
		// Spread shoes redraw the cuffs. Closed shoes carry only the sole strap.
		if (band == 0 && cuff_level >= 3) {
			shoe = cuff_finish(shoe, SAMPLE_PLATE(heel_plates, heel_uv + vec2(1.0 / 3.0, 0.0), heel_dx, heel_dy));
		} else if (band >= 2 && (navy_slots & sole) != 0) {
			shoe = SAMPLE_PLATE(heel_plates, heel_uv + vec2(1.0 / 3.0, 0.0), heel_dx, heel_dy);
		}
		if (rope_ready && (rope_slots & sole) != 0 && row >= 2216.0 && row < 2312.0) {
			shoe = rope_pixel(gear_uv.x, row - 2200.0 + 1664.0, sole, rope_dx, rope_dy);
		}
		COLOR = mix(COLOR, shoe * tint, cuff_pose == 5 ? 1.0 : smoothstep(seam, seam + 22.0, row));
	}
}
