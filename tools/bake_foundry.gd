extends SceneTree
# Offline material data. Run with --script res://tools/bake_foundry.gd -- <warehouse.hdr>
const OUT := "res://pixel_top/render/"

func _initialize():
	var env := Image.load_from_file(OS.get_cmdline_user_args()[0])
	if env == null or env.is_empty():
		quit(1)
		return
	print("HDR ",env.get_size()," ",env.get_format())
	# Importance sample GGX for five specular lobes and a cosine diffuse layer.
	# RGBM preserves radiance on GLES without floating-point render targets.
	var atlas := Image.create(192,96*6,false,Image.FORMAT_RGBA8)
	for layer in 6:
		var samples := PackedVector3Array()
		var weights := PackedFloat32Array()
		var total := 0.0
		var alpha := pow(maxf(0.04,layer/4.0),2.0)
		for i in 128:
			var phi := i*2.39996323
			var u := (i+0.5)/128.
			var z := sqrt(1.-u) if layer==5 else 2.*(1.-u)/(1.+(alpha*alpha-1.)*u)-1.
			if z <= 0.: continue
			var r := sqrt(maxf(0.,1.-z*z))
			samples.append(Vector3(cos(phi)*r,sin(phi)*r,z))
			var weight := 1.0 if layer==5 else z
			total += weight
			weights.append(weight)
		for y in 96:
			var lat := PI*(y+.5)/96.
			for x in 192:
				var lon := TAU*(x+.5)/192.-PI
				var n := Vector3(sin(lat)*cos(lon),sin(lat)*sin(lon),cos(lat))
				var t := Vector3(-sin(lon),cos(lon),0)
				var basis := Basis(t,n.cross(t),n)
				var rgb := Vector3.ZERO
				for j in samples.size():
					var l := basis*samples[j]
					var a := int((atan2(l.y,l.x)/TAU+.5)*env.get_width())%env.get_width()
					var b := clampi(int(acos(clampf(l.z,-1,1))/PI*env.get_height()),0,env.get_height()-1)
					var c := env.get_pixel(a,b)
					var value := Vector3(c.r,c.g,c.b)
					var peak := maxf(value.x,maxf(value.y,value.z))
					# Suppress fireflies in the low-resolution rough lobes.
					var clip := 10.+54.*exp(-float(layer))
					rgb += value*(weights[j]*minf(1.,clip/maxf(.001,peak)))
				rgb /= total
				var m := clampf(ceil(maxf(rgb.x,maxf(rgb.y,rgb.z))*255./32.),1,255)/255.
				rgb /= m*32.
				atlas.set_pixel(x,layer*96+y,Color(rgb.x,rgb.y,rgb.z,m))
	atlas.save_png(OUT+"warehouse_rgbm.png")
	var noise := FastNoiseLite.new()
	noise.seed = 5123
	noise.frequency = .017
	noise.fractal_octaves = 5
	noise.fractal_gain = .57
	var map := Image.create(512,512,false,Image.FORMAT_RGBA8)
	var values := PackedFloat32Array()
	var surface := PackedFloat32Array()
	for y in 512:
		for x in 512:
			var a := float(x)*TAU/512.
			var b := float(y)*TAU/512.
			var p := Vector3((200.+64.*cos(b))*cos(a),(200.+64.*cos(b))*sin(a),157.*sin(b))
			var grain := noise.get_noise_3dv(p*11.)
			var wear := noise.get_noise_3dv(p*.58)+.42*noise.get_noise_3dv(p*1.8)
			var brush := noise.get_noise_3d(10.*cos(a),1800.*sin(b),120.*sin(a)+340.*cos(b))
			surface.append(wear)
			values.append(noise.get_noise_3dv(p*2.)*.75+grain*.15+brush*.085)
	for y in 512:
		for x in 512:
			var k := y*512+x
			var dx := values[y*512+((x+1)%512)]-values[y*512+((x+511)%512)]
			var dy := values[(k+512)%values.size()]-values[(k+values.size()-512)%values.size()]
			map.set_pixel(x,y,Color(.5+.5*dx,.5+.5*dy,clampf(.5+surface[k]*1.36,.03,.98),.5+values[k]*.72))
	map.save_png(OUT+"steel_nr.png")
	quit()
