shader_type canvas_item;
render_mode unshaded;

uniform sampler2D grain : repeat_enable, filter_linear;
uniform vec2 logical_size;
uniform float seconds;
uniform float gilded;

float noise_at(vec2 p) {
	vec2 grid = floor(p);
	vec2 f = fract(p);
	return texture(grain,(grid+.5+f*f*(3.-2.*f))/256.).r;
}

float vapour(vec2 p) {
	mat2 rot = mat2(vec2(1.59,1.29),vec2(-1.29,1.59));
	float n = .54*noise_at(p);
	p = rot*p;
	n += .256*noise_at(p);
	p = rot*p;
	n += .127*noise_at(p);
	p = rot*p;
	n += .061*noise_at(p);
	p = rot*p;
	return n + .035*noise_at(p);
}

// Light skims the tops of the banks. Vary the projected depth on each pass.
vec3 cloud(vec3 col, vec2 p, float t, float floor_y, float depth, vec3 sunlight) {
	vec2 q = vec2(p.x*1.42+t*.023*depth, p.y*2.1-t*.008);
	q *= depth;
	float n = vapour(q*1.73);
	float curl = vapour(q*4.+n*1.37);
	float height = (n-.53)*.96+(curl-.52)*.29;
	float h = p.y-floor_y + .17*pow(abs(p.x),1.5)+height/depth;
	float rim = smoothstep(-.011,.005,h);
	float shadow = smoothstep(.0,.13,h);
	float fringe = 1.-smoothstep(.0,.11,abs(h+.018));
	float glow = exp(-2.6*abs(p.x-.24));
	vec3 light = mix(vec3(.63,.53,1.),sunlight,.37+glow*.61);
	vec3 dark = mix(vec3(.085,.067,.235),vec3(.33,.235,.62),1.06/depth);
	vec3 reflected = mix(dark,light,.21+glow*.45);
	vec3 body = mix(reflected,dark,smoothstep(.065,.36,h+.27*(.57-curl)));
	body = mix(light,body,.42+.58*shadow);
	col += light*.14*fringe;
	return mix(col,body+fringe*light*.38,rim);
}

void fragment() {
	float t = seconds;
	vec2 p = (UV-.5)*logical_size/900.;
	float dive = 1.-smoothstep(.36,1.78,t);
	float roll = .026*sin(.84*t)+.33*dive;
	p = mat2(vec2(cos(roll),sin(roll)),vec2(-sin(roll),cos(roll)))*p;
	p = p*(.98+.22*dive)+vec2(.055*sin(.52*t),-.04-.31*dive);
	float horizon = smoothstep(-.29,.43,p.y);
	vec3 col = mix(vec3(.016,.018,.115),vec3(.148,.16,.526),smoothstep(-.66,.03,p.y));
	vec3 sunlight = mix(vec3(1.,.729,.65),vec3(1.,.927,.51),gilded);
	col = mix(col,vec3(.65,.36,.72),horizon*horizon);
	vec2 star = p-vec2(.24,.349);
	float width = length(star*vec2(.77,1.4));
	col += sunlight*1.15*exp(-width*3.35);
	vec2 q = vec2(p.x+.073*t,p.y);
	float arc = p.y+.264-.16*sin(3.*q.x-1.3);
	float trail = vapour(q*vec2(3.,6.) + vec2(2.,.14*t));
	float veil = exp(-10.*abs(arc+.19*(trail-.5)));
	float strands = vapour(q*vec2(24.,3.)+trail*4.);
	vec3 aurora = mix(vec3(.07,.82,.99),vec3(.88,.21,.98),smoothstep(-.48,.38,p.x+.18*sin(2.*t)));
	col += aurora*(.23+1.5*strands*strands)*veil;
	col += vec3(.28,.26,.5)*pow(trail,2.)*(1.-horizon);
	float flecks = texture(grain,p*1.52).r;
	col += smoothstep(.84,1.,flecks)*vec3(.72,.69,1.)*(.19+.57*veil)*(1.-horizon);
	float beams = pow(noise_at(vec2(atan(star.y,star.x)*52.,.11*t)),3.);
	col += .26*sunlight*beams*exp(-1.45*width);
	// Backlit crescent above the factory.
	vec2 moon = p-vec2(-.44,-.29);
	float radius = length(moon);
	col += vec3(.35,.53,1.)*exp(-8.*radius);
	col += vec3(.96,.88,.74)*.63*(1.-smoothstep(.105,.107,radius))*smoothstep(.106,.108,length(moon-vec2(.036,-.019)));
	col += vec3(.34,.52,.96)*.0012/(abs(radius-.122)+.0016);
	col = cloud(col,p,t,.252,1.2,sunlight);
	col = cloud(col,p,t,.322,2.14,sunlight);
	col = cloud(col,p,t,.43,3.27,sunlight);
	col *= 1.-.44*smoothstep(.48,1.04,length(p));
	COLOR = vec4(col*(1.-.28*gilded),1.);
}
