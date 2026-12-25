shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D source: filter_linear, repeat_disable;
uniform sampler2D last_frame: filter_linear, repeat_disable;
uniform sampler2D height_map: filter_linear, repeat_disable;
uniform sampler2D steel: filter_linear, repeat_enable;
uniform sampler2D warehouse: filter_linear, repeat_enable;
uniform vec4 world_rect;
uniform vec2 actor;
uniform vec2 actor_delta;
uniform vec2 pan;
uniform float shutter;
uniform vec2 jitter;
uniform bool valid;
uniform bool low_visibility;
uniform bool compact;
uniform int lamp_count;
uniform int fixture_count;
uniform vec4 lights[16];
uniform vec4 hues[16];

// All distances outside the temporal resolve are in factory world units.
const vec3 Y = vec3(.2126,.7152,.0722);
float sat(float x) { return clamp(x,0.,1.); }
vec3 ibl(vec3 n,float level){
	vec2 uv = vec2(atan(n.y,n.x+.00001)/TAU+.5,acos(clamp(n.z,-1.,1.))/PI);
	uv.y = (clamp(uv.y,.006,.994)+level)/6.;
	vec4 rgbm = texture(warehouse,uv);
	return rgbm.rgb*rgbm.a*32.;
}
vec3 film(vec3 x) {
	x = max(x,vec3(0.));
	return sqrt(clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.));
}
float height_at(vec2 uv){return texture(height_map,uv).r;}
float shadow(vec2 uv,vec2 ray,float h,float dz) {
	float near_h = height_at(uv+ray*.18) - h - dz*.18;
	float far_h = height_at(uv+ray*.53) - h - dz*.53;
	return 1.-.80*smoothstep(.035,.35,max(near_h,far_h));
}
vec3 ggx(vec3 n,vec3 v,vec3 l,float a2,vec3 f0) {
	vec3 h = normalize(v+l);
	float nh = sat(dot(n,h));
	float nv = max(.01,dot(n,v));
	float nl = sat(dot(n,l));
	float d = (nh*a2-nh)*nh+1.;
	float ndf = a2/max(PI*d*d,.0001);
	float g = .5/max(.01,mix(2.*nv*nl,nv+nl,sqrt(a2)));
	vec3 f = f0+(1.-f0)*pow(1.-sat(dot(v,h)),5.);
	return f*min(5.,ndf*g)*nl;
}
// Trace in the height field. Rays that miss retain the environment contribution.
vec3 local_reflection(vec2 uv,vec3 ray,vec2 unit,float rough){
	vec2 slope = ray.xy/max(ray.z,.28);
	vec3 reflected = vec3(0.);
	for(int i=1;i<=4;i++){
		float distance_z=float(i)*3.;
		vec2 coord=uv+slope*unit*distance_z;
		if(height_at(coord)*14.>distance_z){
			vec2 d=vec2(-slope.y,slope.x)*unit*rough*distance_z*.33;
			vec3 hit=(texture(source,coord+d).rgb+texture(source,coord-d).rgb)*.5;
			reflected=hit*hit*(1.-rough)*(1.-distance_z/17.);
			break;
		}
	}
	return reflected;
}
vec3 bloom(vec2 uv){
	vec3 c=texture(source,uv).rgb;
	return c*c*smoothstep(.57,.96,max(c.r,max(c.b,c.g)));
}
vec3 scene_light(vec2 uv, vec2 tap,vec3 c,vec2 world, vec2 px,vec3 data){
	float h=data.r;
	float floor_weight=1.-smoothstep(.05,.32,h);
	vec4 wear=texture(steel,world/128.);
	vec2 tu=vec2(px.x,0.);
	vec2 tv=vec2(0.,px.y);
	vec3 left=texture(source,tap-tu).rgb;
	vec3 right=texture(source,tap+tu).rgb;
	vec3 top=texture(source,tap-tv).rgb;
	vec3 bottom=texture(source,tap+tv).rgb;
	vec2 bevel=vec2(dot(left-right,Y),dot(top-bottom,Y));
	vec2 relief=vec2(height_at(uv-tu*2.)-height_at(uv+tu*2.),height_at(uv-tv*2.)-height_at(uv+tv*2.));
	vec2 detail=(wear.rg-.5)*vec2(.19,.23);
	vec3 n=normalize(vec3(clamp(bevel*1.15+relief*.86,vec2(-.8),vec2(.8))+detail,1.));
	vec3 v=normalize(vec3((.5-uv)*.17+vec2(-.12,.34),1.));
	float polish=1.-smoothstep(.32,.85,data.b);
	float rough=clamp(data.b+(wear.b-.5)*mix(.22,.50,polish*floor_weight),.19,.96);
	float metal=data.g*.84;
	float wet=(1.-smoothstep(.08,.53,wear.b))*floor_weight*polish;
	vec2 fibre=texture(steel,world/vec2(104.,12.)).rg-.5;
	n=normalize(n+vec3(fibre*vec2(.032,.11)*wet,0.));
	vec3 base=c*c;
	vec3 f0=mix(vec3(.04),base,metal);
	vec3 albedo=base*(1.-metal*.52);
	// Reflected rays address two adjacent GGX convolutions. Keep the probe locked to world space.
	vec3 r=reflect(-v,n);

	float level=rough*4.;
	vec3 spec=ibl(r,compact ? floor(level+.5) : floor(level));
	if (!compact) spec=mix(spec,ibl(r,ceil(level)),fract(level));
	vec3 diffuse=ibl(normalize(vec3(n.xy*.28,.96)),5.);
	vec3 indirect=albedo*(vec3(.22,.28,.29)+min(diffuse,vec3(1.35))*.33)*vec3(.82,1.03,1.05);
	indirect+=min(spec,vec3(3.))*f0*(.10+wet*.25)*(1.-rough*.63);
	vec2 unit=1./world_rect.zw;
	if (!compact && h<.08 && rough<.55) {
		indirect+=local_reflection(uv,r,unit,rough)*f0*(.85+wet);
	}
	float occ=height_at(uv+vec2(1.5,.4)*unit)+height_at(uv-vec2(1.5,.4)*unit)+height_at(uv+vec2(.4,-1.5)*unit)+height_at(uv-vec2(.4,-1.5)*unit);
	float ao=1.-.58*sat(occ*.62-2.48*h);
	vec2 incoming=vec2(6.,-11.);
	float contact=shadow(uv,incoming*unit,h,.65);
	if(!compact) {
		contact=contact*.48+.26*shadow(uv,vec2(4.,-8.)*unit,h,.54)+.26*shadow(uv,vec2(10.,-14.)*unit,h,.74);
	}
	float diagonal=world.x+world.y*.53+wear.a*.53;
	float stripe=mod(diagonal+24.,124.);
	float beam=smoothstep(4.,14.,stripe)*(1.-smoothstep(53.,69.,stripe));
	beam*=.38+.62*smoothstep(-.82,.76,sin(world.y*.031+world.x*.017));
	beam*=.92+.08*smoothstep(.2,1.,fract(diagonal*.15));
	beam*=1.-.62*(1.-smoothstep(.8,3.8,abs(stripe-29.)));
	float skylight=smoothstep(-.6,.95,sin(world.x*.0047+world.y*.005));
	vec3 skylight_tint=mix(vec3(.6,.86,1.),vec3(1.14,.87,.58),skylight*.84);
	// Diffuse bounce from porous floors, cooler grazing light on metal walkways.
	float porous=smoothstep(.58,.85,data.b)*floor_weight;
	skylight_tint=mix(skylight_tint,vec3(1.18,.85,.62),porous*.76);
	skylight_tint=mix(skylight_tint,vec3(.65,.94,1.14),metal*floor_weight);
	indirect+=base*porous*vec3(.17,.095,.042);
	vec3 key=skylight_tint*(.21+beam*.85)*contact;
	vec3 lit=indirect*(.65+.35*contact)+key*albedo*sat(dot(n,normalize(vec3(.3,-.5,.86))));
	vec3 mist=beam*skylight_tint*vec3(.016,.021,.026)*contact;
	float a2=pow(rough,4.);
	vec3 bounce=vec3(0.);
	for(int i=0;i<16;i++){
		if(i>=lamp_count) break;
		vec4 pos=lights[i];
		vec2 d=pos.xy-world;
		float dd=dot(d,d);
		if(dd>pos.w*pos.w) continue;
		float dz=max(4.,pos.z-h*10.);
		vec3 l=normalize(vec3(d,dz));
		float decay=1.-dd/(pos.w*pos.w);
		float power=decay*decay/(1.+dd/575.);
		float visibility=shadow(uv,d*unit,h,dz/14.);
		// A door close to the impact point can fall between both shadow taps.
		if (i>=fixture_count && h<.3){
			vec2 ray=d*unit;
			float barrier=max(height_at(uv+ray*.75),height_at(uv+ray*.9));
			visibility*=1.-.95*smoothstep(.59,.74,barrier);
		}
		vec3 e=hues[i].rgb*hues[i].a*power*visibility;
		lit+=e*(albedo*(.52+sat(dot(n,l))*1.65)+ggx(n,v,l,a2,f0)*1.35);
		if(i>=fixture_count) {
			// Compact light on the ground below a moving orb. Keep the bright edge local.
			float core=1./(1.+dd*.055);
			lit+=e*(.048+.19*core*floor_weight);
			mist+=e*(.013+.032*core);
			bounce+=e;
			continue;
		}
		// Rough polished floors broaden the virtual image of a strip light.
		vec2 delta=d+detail*vec2(10.,25.)*polish;
		float smear=1./(1.+dot(delta*vec2(.225,.05),delta*vec2(.225,.05)));
		lit+=e*floor_weight*(.011+.43*smear*polish)*(.5+wet*1.25);
		mist+=e*.022;
	}
	vec2 offset=world-actor;
	float focus=smoothstep(67.,155.,length(offset));
	float hero=1.-smoothstep(9.,13.,length(offset));
	float foot=length((offset-vec2(0.,8.1))*vec2(.85,2.15));
	float foot_shadow=1.-.76*(1.-smoothstep(1.,10.,foot));
	vec3 aura=vec3(.09,.055,.1)*exp(-dot(offset,offset)*.0013);
	lit=(lit+aura*(.26+albedo))*ao*mix(foot_shadow,1.,hero*.72);
	lit+=base*smoothstep(.42,.98,max(c.r,max(c.g,c.b)))*.52;
	lit=mix(lit,base*.68+lit*.13,hero);
	vec2 halo=unit*1.9;
	vec3 glow=(bloom(tap+vec2(halo.x,0.))+bloom(tap-vec2(halo.x,0.))+bloom(tap+vec2(0.,halo.y))+bloom(tap-vec2(0.,halo.y)))*.014;
	vec3 grade=film(lit+mist+glow);
	grade=mix(grade,vec3(.135,.22,.31),focus*.125);
	vec3 soft=(left+right+top+bottom)*.25;
	// Cap defocus on the gameplay plane. Foreground objects stay legible at the edge.
	if(!compact && focus>.05){
		float coc=focus*(1.-h*.57)*1.22;
		vec2 aperture=px*(1.+coc);
		vec3 disc=(texture(source,tap+aperture).rgb+texture(source,tap-aperture).rgb+
		           texture(source,tap+vec2(aperture.x,-aperture.y)).rgb+texture(source,tap+vec2(-aperture.x,aperture.y)).rgb)*.25;
		grade+=(disc-soft)*coc*.24;
	}
	grade+=(soft-c)*focus*.29;
	// Retain the designed pixel clusters in faces, rims, signage and bright markings.
	float ink=smoothstep(.43,.93,max(c.r,max(c.g,c.b)));
	grade=mix(grade,c,ink*.43);
	grade=mix(grade,c,hero*.74);
	grade+=min(bounce,vec3(1.))*.085*hero*(1.-ink);
	grade+=(c-soft)*(.06+.08*hero);
	grade=mix(vec3(dot(grade,Y)),grade,1.04);
	return clamp(grade,0.,1.);
}
void fragment(){
	vec2 px=1./vec2(textureSize(source,0));
	vec2 world=world_rect.xy+UV*world_rect.zw;
	vec2 tap=UV+jitter*px*.46;
	vec3 raw=texture(source,tap).rgb;
	vec3 result=raw;
	vec3 fog=vec3(23.,29.,38.)/255.;
	if(length(raw-fog)>.011 && dot(raw,Y)>.048){
		vec3 data=texture(height_map,UV).rgb;
		vec3 packed_v=texelFetch(height_map,ivec2(UV*vec2(textureSize(height_map,0))),0).rgb;
		vec2 flow=vec2(0.);
		if(abs(packed_v.r-.76)<.008){
			flow=(packed_v.gb*255.-128.)*.10;
			data=vec3(.76,.69,.57);
		}
		vec3 shaded=scene_light(UV,tap,raw,world,px,data);
		shaded=mix(raw,shaded,smoothstep(.052,.155,dot(raw,Y)));
		vec2 move=pan+mix(flow,actor_delta,1.-smoothstep(9.,14.,length(world-actor)))/world_rect.zw/px;
		vec2 prev=UV-move*px;
		if(valid && all(greaterThan(prev,vec2(0.))) && all(lessThan(prev,vec2(1.)))){
			vec3 past=texture(last_frame,prev).rgb;
			float change=length(past-shaded);
			float feedback=mix(.62,.015,smoothstep(.045,.22,change));
			shaded=mix(shaded,clamp(past,shaded-.19,shaded+.19),feedback);
		}
		float speed=length(move);
		if(valid && speed>1.5){
			vec2 shift=move*px*min(shutter,3./speed);
			vec3 blur=(texture(source,tap+shift).rgb+texture(source,tap-shift).rgb)*.5;
			shaded+=(blur-raw)*.24*smoothstep(1.5,7.,speed);
		}
		// A dark-room rule or blindfold must never gain visibility from relighting.
		if(low_visibility) shaded*=min(1.,dot(raw,Y)/max(.001,dot(shaded,Y)));
		result=shaded;
	}
	COLOR=vec4(result,1.);
}
