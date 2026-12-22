shader_type canvas_item;
render_mode unshaded, blend_add;
varying vec2 pos;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment(){
	vec2 p = floor(pos*2.0)*.5;
	vec2 cell=floor(p/24.);
	float seed=fract(sin(dot(cell,vec2(71.21,34.31)))*993.11);
	float phase=TIME*.58+seed*72.;
	vec2 target=vec2(12.0+7.0*sin(phase),12.+9.*cos(phase*.66+seed*42.));
	vec2 delta=abs(mod(p,24.)-target);
	float light = .09+.28*(.5+.5*sin(phase*1.6));
	float dust=step(max(delta.x,delta.y),.39)*step(.42,seed)*light;
	float glow=smoothstep(.75,1.,cos((p.x+p.y*.53-20.)*.05067))*max(0.,sin(p.y*.035+p.x*.018+TIME*.23));
	COLOR=vec4(vec3(.54,.86,1.0), dust+glow*.058);
}
