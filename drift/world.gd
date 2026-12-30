extends Node3D
const Cars = preload("res://cars.gd")
const Props = preload("res://props.gd")
const Drive = preload("res://drive.gd")
const U = 18.0
const EDGE = Drive.HALF_ROAD / U
const LANE_WIDTH = Drive.LANE / U
const LINE_INSET = 0.32
const POINTS = [0,1,2,0,2,3]
var cam = Camera3D.new()
var sky = TextureRect.new()
var hero
var render_root = Node3D.new()
var pavement = MeshInstance3D.new()
var structure = MeshInstance3D.new()
var blocks = MeshInstance3D.new()
var rubber = MeshInstance3D.new()
var base_s = -INF
var base_x = 0.0
var steer_heading = 0.0
var slide_zoom = 0.0
var road_mat = ShaderMaterial.new()
var pools = {}
var counts = {}
var home
var last_sim
var shadows

func _ready():
	var backdrop = CanvasLayer.new()
	backdrop.layer = -2
	add_child(backdrop)
	sky.texture = load("res://art/skyline.webp")
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.add_child(sky)
	var world = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color("6c4a86")
	env.fog_light_energy = 1.05
	env.fog_depth_begin = 20.0
	env.fog_depth_end = 107.0
	env.fog_depth_curve = 1.25
	env.fog_density = 1.0
	world.environment = env
	add_child(world)
	add_child(cam)
	cam.far = 140
	cam.near = 0.2
	cam.current = true
	add_child(render_root)
	render_root.add_child(pavement)
	render_root.add_child(structure)
	render_root.add_child(blocks)
	render_root.add_child(rubber)
	road_mat.shader = load("res://street.gdshader")
	road_mat.set_shader_parameter("pavement",load("res://art/asphalt.webp"))
	road_mat.set_shader_parameter("half_road",EDGE)
	road_mat.set_shader_parameter("lane_width",LANE_WIDTH)
	road_mat.set_shader_parameter("line_inset",LINE_INSET)
	pavement.material_override = road_mat
	structure.material_override = material()
	rubber.material_override = material()
	var bmat = material()
	bmat.albedo_texture = load("res://art/blocks.webp")
	blocks.material_override = bmat
	hero = Cars.build("coupe")
	add_child(hero)
	make_shadow(hero,2.3,4.18)
	for key in ["taxi","van","sedan","oil","cone","barrier","lamp","sign"]:
		var car = key in ["taxi","sedan","van"]
		var node = Cars.build(key) if car else Props.build(key)
		if car: make_shadow(node,2.05,4.24)
		pools[key]=[node]
		node.visible = false
		add_child(node)

func material():
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m

func make_shadow(node,w,l):
	var sh = MeshInstance3D.new()
	sh.mesh = PlaneMesh.new()
	sh.mesh.size = Vector2(w*1.25,l*1.14)
	sh.mesh.material = material()
	if not shadows:
		var texture=Image.create(64,64,false,Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var pos=Vector2(absf(x-31.5),absf(y-31.5))/31.5
				var alpha=(1-smoothstep(0.52,1.0,pos.x))*(1-smoothstep(0.72,1.0,pos.y))
				texture.set_pixel(x,y,Color(0.01,0.015,0.045,0.92*alpha))
		shadows=ImageTexture.create_from_image(texture)
	sh.mesh.material.albedo_texture = shadows
	sh.mesh.material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	sh.position = Vector3(0,0.035,0)
	node.add_child(sh)

func placed(kind,p,theta):
	var bank=pools[kind]
	var count=counts.get(kind,0)
	if count==bank.size():
		var new_model=bank[0].duplicate()
		add_child(new_model)
		bank.append(new_model)
	var model=bank[count]
	counts[kind]=count+1
	model.visible=true
	model.transform = Transform3D(Basis(Vector3.UP,theta),p)
	return model

func strip():
	return [PackedVector3Array(),PackedVector2Array(),PackedColorArray(),PackedInt32Array()]

func quad(mesh,a,b,c,d,col,uv=Rect2(0,0,1,1)):
	var offset=mesh[0].size()
	mesh[0].append_array(PackedVector3Array([a,b,c,d]))
	mesh[1].append_array(PackedVector2Array([uv.position,Vector2(uv.end.x,uv.position.y),uv.end,Vector2(uv.position.x,uv.end.y)]))
	for i in 4: mesh[2].append(col)
	for i in POINTS: mesh[3].append(offset+i)

func finish(node,mesh):
	if mesh[0].is_empty():
		node.visible=false
		return
	node.visible=true
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=mesh[0]
	data[Mesh.ARRAY_TEX_UV]=mesh[1]
	data[Mesh.ARRAY_COLOR]=mesh[2]
	data[Mesh.ARRAY_INDEX]=mesh[3]
	var a=ArrayMesh.new()
	a.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	node.mesh=a

func point(sim,z):
	return Vector3((sim.road(z*U)-base_x)/U,0,base_s/U-z)

func rebuild(sim,s):
	base_s=floor(s/(U*10))*U*10
	base_x=sim.road(base_s)
	var z0=base_s/U
	var path=strip()
	var town=strip()
	var faces=strip()
	var white=Color.WHITE
	for i in range(-9,55):
		var z=z0+2.5*i
		var a=point(sim,z)
		var b=point(sim,z+2.5)
		var w=Vector3.RIGHT*EDGE
		quad(path,a-w,a+w,b+w,b-w,white,Rect2(0,z,1,2.5))
		for sign_x in [-1,1]:
			var u=Vector3.RIGHT*sign_x
			var curb=Vector3.UP*0.18
			var o=u*EDGE
			var off=curb+o
			quad(town,a+o,b+o,b+off,a+off,Color("d9d4e2"))
			quad(town,a+off,b+off,b+off+u*5.6,a+off+u*5.6,Color("393751") if i%2 else Color("31324c"))
			quad(town,a+off,b+off,b+off+u*0.22,a+off+u*0.22,Color("777590"))
			# Thin wet reflections catch the colours of adjacent storefronts.
			quad(town,a+off+u*0.55,b+off+u*0.55,b+off+u*0.64,a+off+u*0.64,Color("876596"))
	for i in range(-2,13):
		var z=z0+i*10.0
		var a=point(sim,z)
		var b=point(sim,z+10)
		for side in [-1,1]:
			var u=Vector3.RIGHT*side
			var ix=int(z/10.0)
			var n=posmod(ix*5+side*2+floori(ix/5.0),8)
			var depth=EDGE+2.85+sin(ix*24.21+side*1.63)*1.14
			var ht=12.0+fposmod(9.3*ix+side*2.7,21.5)
			var color=Color("dfdffb") if n%2 else white
			var start=a+u*depth
			var end=b+u*depth
			var h=Vector3.UP*ht
			# The window atlas runs left-to-right when looking out from the road.
			var first=start if side<0 else end
			var last=end if side<0 else start
			quad(faces,first+h,last+h,last,first,color,Rect2(n/8.0,1-ht/40,0.125,ht/40.0))
			var outer=start+u*12
			quad(faces,(start if side>0 else outer)+h,(outer if side>0 else start)+h,(outer if side>0 else start),(start if side>0 else outer),Color("7e82bf"),Rect2(n/8.0,1-ht/40,0.125,ht/40.0))
			var accent = Color("48eaff") if (ix+side)%3==0 else Color("ff3689")
			quad(town,start-u*0.06+h,start-u*0.06, start-u*0.06+Vector3.BACK*0.11,start-u*0.06+h+Vector3.BACK*0.11,accent)
			# Continuous solid backing, including above the roadside buildings.
			quad(town,outer+h,outer,end+u*12,end+u*12+h,Color("201d42"))
	finish(pavement,path)
	finish(structure,town)
	finish(blocks,faces)

func sync(sim,menu,cam_s,cam_x,t,dt,tracks,shake):
	var s=cam_s if menu else sim.s
	var x=sim.road(s) if menu else sim.x
	if sim!=last_sim or s<base_s or s>=base_s+U*10:
		if sim!=last_sim:
			steer_heading=0
			slide_zoom=0
		last_sim=sim
		rebuild(sim,s)
	render_root.position=Vector3((base_x-x)/U,0,(s-base_s)/U)
	var theta=sim.angle if not menu else atan(sim.slope(s))+0.27+0.045*sin(t)
	hero.rotation.y=-theta
	road_mat.set_shader_parameter("car",Vector2.ZERO)
	road_mat.set_shader_parameter("forward_dir",Vector2(sin(theta),-cos(theta)))
	counts.clear()
	if not menu:
		for h in sim.hazards:
			if h.s < s-180 or h.s > s+1590: continue
			placed(h.kind,Vector3((h.x-x)/U,0,(s-h.s)/U),-h.angle)
	var begin=floori((s/U-7.5)/18.0)
	for i in range(begin,begin+7):
		for side in [-1,1]:
			var z=18.0*i+(6 if side>0 else 0)
			if z<s/U-6.0: continue
			var wx=sim.road(z*U)
			placed("lamp",Vector3((wx-x)/U+side*(EDGE+0.83),0.18,s/U-z),0 if side>0 else PI)
		var next=18.0*i+10
		var change=sim.slope((next+9)*U)-sim.slope((next-9)*U)
		if abs(change)>0.21:
			var side=-signf(change)
			var zz=next+4.0
			var wx=sim.road(zz*U)
			var signboard=placed("sign",Vector3((wx-x)/U+side*(EDGE+1.6),0.18,s/U-zz),-atan(sim.slope(zz*U)))
			if side>0: signboard.scale.x=-1
	for key in pools:
		for j in range(counts.get(key,0),pools[key].size()):
			pools[key][j].visible=false
	update_trails(tracks)
	var size=get_viewport().get_visible_rect().size
	# Follow the bend rather than the car's yaw. A sideways car should swing
	# across the frame while the driver can still see the next opening.
	var ahead=lerpf(400,575,smoothstep(230,520,sim.speed))
	var curve=atan(lerpf(sim.slope(s),(sim.road(s+ahead)-sim.road(s))/ahead,0.78))
	var inside=(sim.road(s)-x)/Drive.HALF_ROAD
	steer_heading=lerpf(steer_heading,curve+0.12*inside,1-exp(-5.3*dt))
	slide_zoom=lerpf(slide_zoom,sim.skid,1-exp(-4.2*dt))
	var pitch=0.225
	var fov=79.0+smoothstep(230,520,sim.speed)*4.0
	if menu:
		var az=atan(sim.slope(s))-0.21+sin(t*0.37)*0.12
		cam.position=Vector3(-sin(az)*8.25,4.4,cos(az)*8.25)
		cam.look_at(Vector3(0,0.28,0))
		fov=64.0
		pitch=-cam.rotation.x
	else:
		var distance=9.4+0.47*slide_zoom
		var dx=clampf((cam_x-sim.x)/U,-1.6,1.6)*0.4
		var behind=cos(steer_heading)*distance
		var rear_center=(sim.road(s-behind*U)-x)/U
		# Keep the camera inside the curb on the outside of tight bends.
		# Re-aim after clamping so the coupe never clips a portrait edge.
		var lateral=clampf(-sin(steer_heading)*distance+dx,rear_center-EDGE+0.85,rear_center+EDGE-0.85)
		cam.position=Vector3(lateral,5.85+0.22*slide_zoom,behind)
		cam.rotation=Vector3(-pitch,-atan2(dx-lateral,behind),clampf(sim.vx*0.000075,-0.028,0.028))
		if shake>0: cam.position+=Vector3(cos(t*94),sin(t*83),0)*0.012*shake
	cam.fov=fov
	var sky_h=(size.y*0.5-size.y*0.5*tan(pitch)/tan(deg_to_rad(fov*0.5)))+92.0
	sky_h=maxf(sky_h,size.x*0.74)
	sky.size=Vector2(sky_h*1.7778,sky_h)
	sky.position=Vector2((size.x-sky.size.x)*0.5-steer_heading*100,0)

func update_trails(tracks):
	var rubber_mesh=strip()
	var dx=Vector3(0.113,0,0)
	for i in range(1,tracks.size()):
		var pair=tracks[i]
		var prev=tracks[i-1]
		if pair.s-prev.s>11: continue
		for j in 2:
			var a=prev.w[j]
			var b=pair.w[j]
			var p0=Vector3((a.x-base_x)/U,0.013,(base_s-a.y)/U)
			var p1=Vector3((b.x-base_x)/U,0.013,(base_s-b.y)/U)
			quad(rubber_mesh,p0-dx,p0+dx,p1+dx,p1-dx,Color("101020"))
	finish(rubber,rubber_mesh)

func record(previous,sim,_center):
	if home: home.visible=false
	if previous==0: return
	var loc=(previous+1)*9
	if loc<sim.s-135 or loc>sim.s+1260: return
	if not home:
		home=MeshInstance3D.new()
		add_child(home)
		var mesh=strip()
		var span=EDGE-LINE_INSET
		var cells=2*roundi(span/0.45)
		var step_width=2.0*span/cells
		for i in cells:
			for z in 2:
				var p=Vector3(-span+step_width*i,0.025,z*0.4)
				var u=Vector3(step_width,0,0)
				var v=Vector3(0,0,0.4)
				quad(mesh,p,p+u,p+u+v,p+v,Color("ffd057") if (i+z)%2 else Color("100c1e"))
		finish(home,mesh)
		home.material_override=material()
	home.visible=true
	home.position=Vector3((sim.road(loc)-sim.x)/U,0,(sim.s-loc)/U)
