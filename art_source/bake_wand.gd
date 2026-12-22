extends SceneTree
# Export both fittings on one canvas. Only the device and its contact shadow survive.
func _initialize():
	for strap in [false,true]:
		var im=accessory(strap)
		var name="wand_strapped" if strap else "wand_plain"
		if im.save_png("res://factory/art/"+name+".png")!=OK:
			quit(1)
			return
	quit()

func accessory(strapped:bool):
	var im=Image.load_from_file("res://factory/art/reserve/pearl/震动棒附皮带.png")
	if not strapped:
		im.fill(Color.TRANSPARENT)
		var plain=Image.load_from_file("res://factory/art/reserve/pearl/震动棒.png")
		im.blit_rect(plain,Rect2i(Vector2i.ZERO,plain.get_size()),Vector2i(184,0))
	if im.is_compressed(): im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	var sections=[[49,76,91],[51,68,96],[56,60,104],[64,54,110],[79,49,115],[96,49,116],[102,52,113],[110,64,101],[117,63,100],[128,55,108],[146,49,113],[167,46,115],[210,46,114],[250,48,110],[275,51,106],[300,55,102],[327,59,98],[349,65,92],[359,70,88],[362,75,84]]
	for y in im.get_height():
		var k=1
		while k<sections.size()-1 and y>sections[k][0]:k+=1
		var a=sections[k-1]
		var b=sections[k]
		var t=clampf(float(y-a[0])/(b[0]-a[0]),0,1)
		var l=lerpf(a[1],b[1],t)
		var r=lerpf(a[2],b[2],t)
		for x in im.get_width():
			var edge=minf(minf(x-184-l,r+184-x),minf(y-49,363-y))
			var c=im.get_pixel(x,y)
			var top=112.-23.*pow(clampf((115.-x)/108.,0.,1.),2.)
			var bot=141.-.086*maxf(x-118.,0.)-16.*pow(clampf((102.-x)/83.,0.,1.),2.)
			if x>=99 and x<146:top=110.;bot=142.
			if x>=243:top=110.;bot=132.
			var strap=minf(minf(x-(9.+(y-89.)*.22),290.-x),minf(y-top,bot-y))
			if x<241 and (x<98 or x>147) and c.r>.57 and strap<4.:strap=minf(strap,-.5)
			if strapped:edge=maxf(edge,strap)
			var alpha=smoothstep(-1.3,0.6,edge)
			if edge<0.:c=Color(.20,.12,.22,.34*smoothstep(-8.,0.,edge)*(1.-smoothstep(354.,368.,float(y))))
			else:c.a=alpha
			if y>170 and edge<3. and edge>=0.:c=c.lerp(Color(.23,.19,.24,alpha),1.-smoothstep(0.,2.5,edge))
			if x<100 and y>80 and y<150:c.a*=smoothstep(10.,12.,x-(y-89.)*.18)
			im.set_pixel(x,y,c)
	return im
