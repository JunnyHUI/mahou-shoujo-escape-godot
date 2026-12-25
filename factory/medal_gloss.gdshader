shader_type canvas_item;

uniform float diameter = 170.0;
uniform float phase = 0.0;
uniform float intensity = 0.0;
uniform int rank = 0;
varying vec2 local;
varying vec4 modulation;

void vertex() {
	local = VERTEX / diameter;
	modulation = COLOR;
}

// Mirror both wings around the central gem. The inner filigree and ribbons
// stay pinned while the outer feathers follow the stroke with a small delay.
vec2 wing_uv(vec2 uv, float time) {
	vec2 p = vec2(abs(uv.x - 0.5), uv.y - 0.5);
	float edge = 0.164 + 0.066 * smoothstep(0.0, 0.22, abs(p.y + 0.06));
	edge -= 0.032 * (1.0 - smoothstep(-0.42, -0.30, p.y));
	float weight = smoothstep(edge, edge + 0.112, p.x);
	vec2 arm = p - vec2(0.174, -0.065);
	float beat = time * 2.65 - 0.92 * arm.y - 0.75 * arm.x;
	float angle = weight * (0.077 * sin(beat) + 0.012 * sin(beat * 2.0));
	float c = cos(angle);
	float s = sin(angle);
	vec2 offset = mat2(vec2(c,s), vec2(-s,c)) * arm - arm;
	offset.y += weight * arm.x * 0.028 * sin(beat - 0.85);
	return uv + vec2(sign(uv.x - 0.5), 1.0) * offset;
}

// A tapered core, a curling tip and a dim outer halo share the same contour.
float flame(vec2 p, float width, float height, float t) {
	float y = -p.y / height;
	float flow = 2.4 * t - y * 4.2;
	float sway = 0.56 * sin(flow) + 0.27 * sin(1.7 * flow + 2.0);
	float x = p.x / width - y * (0.45 + sway);
	float taper = 1.0 - y * (0.88 + 0.12 * sin(flow + 0.6));
	float v = (taper - abs(x)) * 1.55;
	return (0.34 + v) * smoothstep(-0.16,0.18,y) * (1.0-smoothstep(0.8,1.13,y));
}

vec4 embers(vec4 base, vec2 p, float t) {
	t += sign(p.x) * 1.72;
	p.x = abs(p.x);
	float heat = flame(p - vec2(0.325,-0.153),0.064,0.268 + 0.038*sin(t*3.5),t);
	heat = max(heat,flame(p - vec2(0.391,-0.096),0.050,0.223 + 0.03*sin(t*4.7),t+1.8));
	heat = max(heat,flame(p - vec2(0.407,-0.002),0.043,0.165 + 0.02*cos(t*5.3),t+3.5));
	heat = max(heat,flame(p - vec2(0.282,-0.112),0.039,0.188,t+0.8));
	float glow = smoothstep(0.0,0.83,heat);
	vec3 fire = mix(vec3(1.0,0.13,0.02),vec3(1.0,0.59,0.035),smoothstep(0.24,0.93,heat));
	fire = mix(fire,vec3(1.0,0.95,0.55),smoothstep(0.85,1.43,heat));
	float a = glow * (0.88 + 0.1*intensity);
	// Show the flame behind the enamel and reflect a little heat on its edge.
	base.rgb = mix(fire,base.rgb,base.a) + fire * a * base.a * (0.28 + 0.1*intensity);
	base.a += (1.0-base.a)*a;
	return base;
}

// Only the outer panels fold. Pin the butterfly's body and the ribbons.
vec2 butterfly_uv(vec2 uv, float t) {
	vec2 p = uv - 0.5;
	float fold = 0.5 + 0.5 * sin(t * 3.7 + 1.7 * p.y + 0.27 * sin(t * 3.7));
	float hinge = smoothstep(0.197, 0.321, abs(p.x)) * (1.0 - smoothstep(0.11,0.207,p.y));
	float stroke = hinge * fold;
	return uv + vec2(p.x * 0.086, (p.y + 0.02) * 0.048) * stroke;
}

// Swing the two lengths of crystal chains from their own mounting points.
vec2 pendant_uv(vec2 uv, float t) {
	vec2 p = uv - 0.5;
	float x = abs(p.x);
	float outer = smoothstep(0.314,0.344,x);
	float drop = max(p.y - 0.041, 0.0);
	float sway = sin(t * 2.55 + outer * 0.86 + sign(p.x) * 0.64 - drop * 2.0);
	float mask = smoothstep(0.261,0.303,x) * (1.0-smoothstep(0.232,0.30,p.y));
	return uv + vec2(drop * sway * mask * 0.064,0.0);
}

float glint(vec2 p, float span) {
	vec2 d = abs(p) / span;
	float star = max(0.0,1.0 - d.x - d.y - 13.0 * d.x * d.y);
	return star + 0.42 * exp(-5.0 * dot(d,d));
}

// Toggle the highlight along the four compass points and through the centre.
vec3 bronze(vec2 p, float t) {
	p.y += 0.072;
	float tick = t * 1.32;
	float sweep = fract(tick);
	float angle = floor(tick) * 1.5707963;
	vec2 dir = vec2(sin(angle),-cos(angle));
	vec2 spot = dir * (0.05 + 0.11 * sweep);
	float beam = exp(-pow(abs(dot(p,vec2(dir.y,-dir.x))) * 84.0,2.0));
	float light = glint(p-spot,0.054) + 0.42*beam*(1.0-smoothstep(0.0,0.13,length(p-spot)));
	return vec3(1.0,0.64,0.22) * light * sin(sweep*3.14159);
}

// Highlights chase up the silver leaves or around the gilt laurel.
vec3 wreath(vec2 p, float t, bool jade) {
	float side = sign(p.x);
	p.x = abs(p.x);
	float k = fract(t*0.46 + side*0.075);
	float angle = mix(0.74, jade ? -1.09 : -0.41, k);
	vec2 rim = vec2(cos(angle),sin(angle)) * (jade ? 0.325 : 0.302);
	rim.y -= jade ? 0.026 : 0.046;
	vec2 d = p - rim;
	float crest = sin(k*3.14159);
	float light = (glint(d,0.061) + 0.48*exp(-dot(d,d)*153.0))*crest;
	if (!jade) {
		float spark = glint(p-vec2(0.0,-0.319),0.076) * pow(max(0.0,cos(t*2.89)),6.0);
		return vec3(0.47,0.85,1.0)*(light+spark);
	}
	float vein = exp(-dot(p-vec2(0.0,-0.036),p-vec2(0.0,-0.036))*63.0);
	return vec3(0.52,1.0,0.27)*light + vec3(0.05,0.68,0.42)*vein*(0.5+0.5*cos(t*2.89));
}

float frost(vec2 p, float t) {
	vec2 moon = p - vec2(-0.046,-0.032);
	float angle = 1.18 + 3.19 * (0.5+0.5*sin(t*1.56));
	vec2 bead = vec2(cos(angle),sin(angle)) * 0.132;
	float shine = glint(moon-bead,0.065);
	shine += 0.48*exp(-dot(moon-bead,moon-bead)*147.0);
	return shine;
}

// Sparse drifting leaves or ice crystals above the wreath and wings.
vec4 drift(vec2 p, float t, bool snow) {
	float side = sign(p.x);
	p.x = abs(p.x);
	float light = 0.0;
	for (int i=0; i<3; i++) {
		float seed = float(i)*0.3333 + 0.106 * side;
		float k = fract(t*(snow ? 0.33 : 0.44)+seed);
		vec2 d = p - vec2(0.21+float(i)*0.073+0.043*sin(k*5.9+seed*21.0),snow ? -0.445+0.46*k : -0.18-0.26*k);
		float a = sin(k*3.14159);
		if (snow) {
			light += a*glint(d,0.031);
		} else {
			d.x += d.y * sin(k*6.283+seed*12.0);
			d *= vec2(125.0,46.0);
			light += a*(1.0-smoothstep(0.34,1.08,length(d)));
		}
	}
	return vec4(snow ? vec3(0.79,0.95,1.0) : vec3(0.34,1.0,0.61),min(light,1.0));
}

// Gold rays turn behind the crown without rotating the metalwork.
vec4 sunburst(vec2 p, float t) {
	p.y += 0.046;
	float r = length(p);
	float angle = atan(p.y,p.x+0.00001) + 0.135*t;
	float ray = pow(0.5+0.5*cos(20.0*angle),7.0);
	float width = 0.377 + 0.09*ray + 0.017*sin(5.0*angle+t*2.8);
	float edge = (1.0-smoothstep(0.266,width,r)) * smoothstep(0.17,0.26,r);
	float halo = edge * (0.52 + 0.47*ray);
	return vec4(1.0,0.57+0.32*ray,0.095+0.35*ray,halo);
}

vec3 amethyst(vec2 p, float t) {
	p.x = abs(p.x);
	float tick = t*2.6;
	float wave = 0.5 + 0.5*cos(tick - p.x*24.0);
	float crown = exp(-pow(abs(p.y + 0.347 - 0.45*p.x)*15.0,2.0));
	float crystal = glint(p - vec2(0.0,-0.352),0.094);
	float sparkle = glint(p - vec2(0.308,0.226),0.057) + glint(p - vec2(0.348,0.158),0.04);
	return vec3(0.65,0.24,1.0)*crown*wave*0.83 + vec3(0.94,0.74,1.0)*(crystal+sparkle)*wave*wave;
}

void fragment() {
	// Use source coordinates for the artwork, excluding the separate score glyphs.
	vec2 uv = UV;
	if (rank==100 && abs(local.x)>0.16) {
		uv = wing_uv(uv,TIME);
	} else if (rank==60 && abs(local.x)>0.19) {
		uv = butterfly_uv(uv,TIME);
	} else if (rank==90 && abs(local.x)>0.27) {
		uv = pendant_uv(uv,TIME);
	}
	vec4 base = texture(TEXTURE,uv);
	vec2 p = uv - 0.5;
	vec3 shine = vec3(0.0);
	vec4 aura = vec4(0.0);
	if (abs(local.x)>0.17 || local.y<0.13) {
		if (rank==20) {
			shine = bronze(p,TIME);
		} else if (rank==30 || rank==40) {
			shine = wreath(p,TIME,rank==40);
			if (rank==40 && p.y < -0.13) { aura = drift(p,TIME,false); }
		} else if (rank==50) {
			shine = vec3(0.53,0.91,1.0)*frost(p,TIME);
			if (p.y < 0.08) { aura = drift(p,TIME,true); }
		} else if (rank==60) {
			float glow = 0.5 + 0.5*sin(TIME*3.7 - 17.0*abs(p.x) + 4.0*p.y);
			shine = vec3(0.5,0.14,0.8)*glow*smoothstep(0.195,0.32,abs(p.x))*(1.0-smoothstep(0.07,0.18,p.y));
		} else if (rank==70 && abs(local.x)>0.20 && local.y<0.08) {
			base = embers(base,local,TIME);
		} else if (rank==80 && p.y < 0.098) {
			aura = sunburst(p,TIME);
			aura.a *= 1.0-smoothstep(-0.02,0.09,p.y);
			shine = vec3(1.0,0.64,0.1)*(aura.a*0.43 + glint(p-vec2(0.0,-0.046),0.18)*(0.59+0.4*sin(TIME*3.0)));
		} else if (rank==90) {
			shine = amethyst(p,TIME);
		}
	}
	if (aura.a>0.0) {
		float a = base.a + (1.0-base.a)*aura.a;
		base.rgb = mix(aura.rgb,base.rgb,base.a/a);
		base.a = a;
	}
	base.rgb += shine*(0.76+0.24*intensity);
	COLOR = base*modulation;
	float t = TIME * (0.26 + 0.09 * intensity) + phase;
	float d = local.x + 0.44 * local.y - (fract(t) * 3.9 - 0.84);
	float gleam = exp(-d*d*64.0) * 0.35 + exp(-d*d*930.0) * 0.37;
	float luma = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
	float shield = smoothstep(0.04, 0.14, abs(local.y - 0.235)) + smoothstep(0.12, 0.23, abs(local.x));
	float light = min(shield, 1.0) * smoothstep(0.16, 0.84, luma);
	float pulse = 0.05 * (1.0 + sin(t * 8.0)) * exp(-dot(local, local)*38.0);
	COLOR.rgb += vec3(1.0, 0.94, 0.83) * light * (gleam + pulse) * (0.67 + intensity * 0.6);
}
