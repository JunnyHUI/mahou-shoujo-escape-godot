shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec2 logical_size;
uniform vec2 origin;
uniform vec3 tint : source_color;
uniform float seconds;
uniform float flight;
uniform float projecting;
uniform float burst;
uniform float idle;

float hash(vec2 v) {
	vec3 p = fract(v.xyx * vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

float dust(vec2 v) {
	vec2 f = fract(v);
	f = f*f*(3.-2.*f);
	vec2 i = floor(v);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
			   mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}

float ring(float d, float width) {
	return width / (abs(d) + width);
}

void fragment() {
	vec2 p = ((UV-.5)*logical_size-origin)/450.;
	float t = seconds;
	float r = max(length(p),.001);
	vec2 dir = p/r;
	float turn = t*.26 + .53*log(r);
	vec2 swirl = mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*p;
	vec2 v = swirl*3.1;
	float a = dust(v)+.56*dust(2.6*v+4.)+.29*dust(6.9*v+1.2)+.14*dust(14.*v);
	float nebula = pow(max(0.,a-.64),2.);
	vec3 light = mix(vec3(.23,.26,.88),vec3(.63,.19,.54),dir.x*.5+.5)*nebula;
	if (idle>.5) {
		light *= .58*smoothstep(-1.47,-.55,p.x)*(1.-smoothstep(1.,1.78,r))*smoothstep(.3,.7,r);
		light += vec3(1.,.59,.26)*ring(r-.7,.012)*.15;
	} else if (projecting > .5) {
		float beams = pow(dust(dir*38.+t*.45),4.);
		float glow = smoothstep(-.04,.05,burst)*exp(-max(0.,burst)*5.);
		float flicker = .74+.26*cos(t*31.416);
		float flare = ring(p.x,.006)+.8*ring(p.x,.042);
		float curtains = dust(vec2(p.x*42.-t*3.,p.y*.3+t*.042));
		float falloff = smoothstep(.34,.51,abs(p.y));
		light = tint*falloff*(.075*flare+.18*pow(curtains,3.))*flicker;
		light += tint*glow*(.36+beams)*ring(r-1.62*(1.-exp(-max(0.,burst)*3.)),.065);
		light += tint*beams*smoothstep(.5,.99,r)*.24;
		light += tint*ring(r-1.86*(1.-flight),.022)*flight*1.9*(1.-smoothstep(.75,1.,flight));
	} else {
		float hit = max(burst,0.);
		float fade = smoothstep(.58,1.,flight)*(1.-smoothstep(.0,.04,hit));
		vec2 d = dir*(1.+.012*sin(t));
		float fan = dust(d*25.+seconds*.7);
		float shafts = pow(fan,4.)+.7*pow(dust(d*96.-t*.9),6.);
		float lanes = dust(vec2(dot(dir,vec2(.99,.11))*183.,r*3.-t*6.));
		float pulse = exp(-hit*2.2);
		float radius = .36 + .45*(1.-exp(-hit*4.5));
		float wave = 1.-exp(-hit*2.4);
		float hot = smoothstep(-.05,.25,burst);
		vec3 core = mix(vec3(.38,.51,1.),tint,hot);
		light *= .16+.24*flight;
		light += core*(shafts+.37*pow(lanes,5.))*(flight+hot*(.9+pulse))*
			smoothstep(.05,radius,r)*(1.-smoothstep(1.05,2.25,r));
		light += core*ring(r-(1.-flight)*1.56,.015)*flight;
		light *= 1.-fade*.96;
		light += mix(vec3(1.,.45,.09),core,.72)*hot*(.46+nebula+shafts)*
			(ring(r-radius,.017)+ring(r-radius-.065,.002)*.7);
		light += vec3(1.,.32,.06)*hot*ring(r-radius-.028,.003)*.74;
		light += core*hot*ring(r-2.08*wave,.021)*pulse*2.;
		light += vec3(.98,.97,.9)*hot*ring(r-2.12*wave,.005)*pulse;
		light += core*hot*ring(p.y,.013)*(.16+1.9*pulse)*exp(-.75*abs(p.x));
		light += core*ring(p.y,.003)*exp(-abs(p.x)*2.)*fade;
		float mask = smoothstep(.47,.76,r);
		float safe = smoothstep(.54,.87,p.x)*(1.-smoothstep(.24,.59,abs(p.y)))*smoothstep(110.,222.,-origin.x);
		light *= mix(.82, .39+.49*pulse, hot);
		light *= mix(1.,.065+.935*mask,hot);
		light = (1.-exp(-light))*(1.-.97*safe);
	}
	COLOR = vec4(light,1.);
}
