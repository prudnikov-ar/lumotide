extends RefCounted

# Traffic keeps a single baked surface. Only the player's wheels need pivots.
static var _models := {}
static var _wheels := {}
const HUB_X := 0.845
const RADIUS := 0.34
const AXLE_Z := 1.25
const WHEEL_NAMES := [^"FrontLeft", ^"FrontRight", ^"RearLeft", ^"RearRight"]
const K := Color("080b18")
const TIRE := Color("121222")
const GRAPHITE := Color("242638")
const STEEL := Color("536384")
const SILVER := Color("c2d6ee")
const ICE := Color("c3fbff")
const RED := Color("ff1239")

var _v := PackedVector3Array()
var _c := PackedColorArray()
var _idx := PackedInt32Array()
var sport := false
var van := false
var taxi := false
var paint: Color
var light: Color
var dark: Color
var edge: Color
var glint: Color


static func build(kind: String) -> Node3D:
	if not _models.has(kind):
		var body = new()
		_models[kind] = body._make(kind)
	var node := MeshInstance3D.new()
	node.name = kind
	node.mesh = _models[kind]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "coupe":
		for i in 4:
			var side := -1 if i % 2 == 0 else 1
			if not _wheels.has(side):
				var rim = new()
				rim.sport = true
				rim.light = Color("ff832e")
				rim._wheel(side, 0.0)
				var hub := Vector3(HUB_X * side, RADIUS, 0.0)
				for k in rim._v.size():
					rim._v[k] -= hub
				_wheels[side] = rim._bake()
			var wheel := MeshInstance3D.new()
			wheel.name = WHEEL_NAMES[i].get_name(0)
			wheel.mesh = _wheels[side]
			wheel.position = Vector3(HUB_X * side, RADIUS, -AXLE_Z if i < 2 else AXLE_Z)
			wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(wheel)
	return node


static func update_wheels(hero: Node3D, steer: float, spin: float, extra_rear_spin := 0.0) -> void:
	# Forward is -Z. Roll around the local axle after applying steering lock.
	var lock := Basis(Vector3.DOWN, clampf(steer, -0.61, 0.61))
	var front := lock * Basis(Vector3.LEFT, spin)
	var rear := Basis(Vector3.LEFT, spin + extra_rear_spin)
	for i in 4:
		var wheel := hero.get_node(WHEEL_NAMES[i]) as Node3D
		wheel.basis = front if i < 2 else rear


func _make(kind: String) -> ArrayMesh:
	sport = kind == "coupe"
	van = kind == "van"
	taxi = kind == "taxi"
	var palette: Array = {
		"coupe": ["ff4912","ff832e","c4290b","6d1522","ffe298"],
		"sedan": ["bd38dd","ee66f9","84179b","3d135b","ffc3ff"],
		"taxi": ["ffbf14","ffdf47","dd8210","703418","fff7bb"],
		"van": ["becade","e4ebff","7c8aa9","424965","ffffff"],
	}.get(kind,["bd38dd","ee66f9","84179b","3d135b","ffc3ff"])
	paint = Color(palette[0])
	light = Color(palette[1])
	dark = Color(palette[2])
	edge = Color(palette[3])
	glint = Color(palette[4])
	_lower_body()
	if van:
		_cargo()
	else:
		_glasshouse()
		_tail()
	_nose()
	for side in [-1,1]:
		if not sport:
			for z in [-AXLE_Z, AXLE_Z]:
				_wheel(side,z)
		_mirror(side)
	if not sport:
		for i in _v.size():
			_v[i] *= Vector3(1.05,1,1.05) if van else Vector3(.94,1,.95)
	return _bake()


func _bake() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,mat)
	return mesh


func q(a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color,end := Color.TRANSPARENT) -> void:
	var n := _v.size()
	_v.append(a)
	_v.append(b)
	_v.append(c)
	_v.append(d)
	var col2: Color = col if end.a == 0 else end
	_c.append(col)
	_c.append(col)
	_c.append(col2)
	_c.append(col2)
	_idx.append(n)
	_idx.append(n+1)
	_idx.append(n+2)
	_idx.append(n)
	_idx.append(n+2)
	_idx.append(n+3)


func box(x: float,y: float,z: float,w: float,ht: float,depth: float,col: Color,top := Color.TRANSPARENT) -> void:
	var a := Vector3(x-w/2,y-ht/2,z-depth/2)
	var b := a+Vector3(w,0,0)
	var d := a+Vector3(0,0,depth)
	var c := d+Vector3(w,0,0)
	var u := Vector3(0,ht,0)
	q(a,b,c,d,col.darkened(.5))
	q(a,b,b+u,a+u,col)
	q(d,c,c+u,d+u,col)
	q(a,d,d+u,a+u,col.darkened(.15))
	q(b,c,c+u,b+u,col.darkened(.35))
	q(a+u,b+u,c+u,d+u,col.lightened(.13) if top.a == 0 else top)


func back(x: float,y: float,z: float,w: float,ht: float,col: Color,end := Color.TRANSPARENT) -> void:
	q(Vector3(x-w/2,y-ht/2,z),Vector3(x+w/2,y-ht/2,z),
		Vector3(x+w/2,y+ht/2,z),Vector3(x-w/2,y+ht/2,z),col,end)


func flat(x: float,y: float,z: float,w: float,depth: float,col: Color,end := Color.TRANSPARENT) -> void:
	q(Vector3(x-w/2,y,z-depth/2),Vector3(x+w/2,y,z-depth/2),
		Vector3(x+w/2,y,z+depth/2),Vector3(x-w/2,y,z+depth/2),col,end)


func _lower_body() -> void:
	box(0,.39,0,1.46,.51,3.8,K)
	# Flaring shoulder, hood, belt-line and deck lofted through ten sections.
	var sections := [
		[-1.96,.79,.69],[-1.79,.93,.755],[-1.47,.985,.804],
		[-1.09,.98,.827],[-.81,.94,.838],[-.15,.924,.846],
		[.72,.954,.867],[1.08,.994,.885],[1.45,.99,.9],
		[1.79,.955,.893],[1.96,.864,.861]]
	for s in [-1,1]:
		var last: Array = []
		var colors := [paint,light,glint if s<0 else light,paint,dark,edge]
		for row in sections:
			var z: float = row[0]
			var w: float = row[1]
			var y: float = row[2]
			var pts := [
				Vector3(0,y,z),Vector3(.67*s,y,z),Vector3((w-.105)*s,y+.011,z),
				Vector3((w-.065)*s,y+.005,z),Vector3(w*s,y-.055,z),
				Vector3(w*s,.69,z),Vector3(.68*s,.59,z)]
			if not last.is_empty():
				for i in colors.size():
					q(last[i],pts[i],pts[i+1],last[i+1],colors[i],colors[i+1] if i in [0,3,4] else colors[i])
				if sport and absf(z)>.75:
					for stripe in [[-.33,-.18,K],[-.154,-.12,Color("fff0d6")]]:
						if s<0:
							var a: Vector3 = last[0]+Vector3(0,.004,0)
							var b: Vector3 = pts[0]+Vector3(0,.004,0)
							q(a+Vector3(stripe[0],0,0),b+Vector3(stripe[0],0,0),b+Vector3(stripe[1],0,0),a+Vector3(stripe[1],0,0),stripe[2])
			last = pts
		# Doors between the two wheel openings.
		var a := Vector3(.926*s,.675,-.88)
		var b := Vector3(.959*s,.693,.88)
		var c := Vector3(.918*s,.254,.88)
		var d := Vector3(.909*s,.254,-.88)
		q(a,b,c,d,light if s<0 else paint,dark)
		q(a,b,b+Vector3(0,.051,0),a+Vector3(0,.047,0),paint,light)
		box(.898*s,.192,0,.098,.144,1.76 if sport else 1.85,dark,paint)
		box(.927*s,.12,0,.11,.076,1.78 if sport else 1.97,K,GRAPHITE)
		box(.976*s,.148,0,.023,.027,1.72,light,glint)
		box(.955*s,.634,.256,.025,.035,.16,edge,glint)
		if sport:
			q(Vector3(.957*s,.27,.15),Vector3(.973*s,.57,.79),Vector3(.97*s,.28,.84),Vector3(.954*s,.246,.18),K,GRAPHITE)
			for i in 3:
				var z := -.58+i*.145
				q(Vector3(.946*s,.24,z),Vector3(.95*s,.52,z+.2),Vector3(.951*s,.52,z+.28),Vector3(.947*s,.24,z+.08),Color("fff0d6") if i==0 else K)
		elif taxi:
			for i in 12:
				for j in 2:
					var z := -.78+i*.13
					var y := .37+j*.13
					q(Vector3(.969*s,y,z),Vector3(.969*s,y,z+.13),Vector3(.969*s,y+.13,z+.13),Vector3(.969*s,y+.13,z),K if (i+j)%2==0 else light)
		# Front & rear quarter panels bridge over, not through, the tyres.
		for e in [-1,1]:
			var near_z: float = 1.63*e
			var far_z: float = 1.96*e
			var w: float = .864 if e>0 else .79
			q(Vector3(.955*s,.695,near_z),Vector3(w*s,.698,far_z),Vector3(w*s,.2,far_z),Vector3(.943*s,.18,near_z),paint,dark)
			q(Vector3(.943*s,.18,near_z),Vector3(w*s,.2,far_z),Vector3(w*s,.112,far_z),Vector3(.954*s,.103,near_z),edge,K)
			for i in 14:
				var u := -PI*.13+i*PI*1.26/14
				var v := u+PI*1.26/14
				var av := Vector3(.993*s,.34+sin(u)*.373,e*(1.25+cos(u)*.373))
				var bv := Vector3(.993*s,.34+sin(v)*.373,e*(1.25+cos(v)*.373))
				var a2 := Vector3(.984*s,.34+sin(u)*.418,e*(1.25+cos(u)*.418))
				var b2 := Vector3(.984*s,.34+sin(v)*.418,e*(1.25+cos(v)*.418))
				q(av,bv,b2,a2,dark,light if i>3 and i<10 else paint)
				q(av,bv,bv-Vector3(.108*s,0,0),av-Vector3(.108*s,0,0),K)
				q(a2,b2,Vector3(.945*s,.728,b2.z),Vector3(.945*s,.728,a2.z),paint,dark)
	box(0,.415,1.86,1.73,.585,.19,paint,light)
	box(0,.398,-1.84,1.59,.553,.24,paint,light)


func _glasshouse() -> void:
	var y := 1.324 if sport else 1.415
	var z := .536 if sport else .712
	var width := .613 if sport else .646
	var yf := 1.37 if sport else 1.459
	# Distinct roof rails and pillars break up the uninterrupted glass.
	for s in [-1,1]:
		var a := Vector3(.82*s,.818,-1.03)
		var b := Vector3(.82*s,.848,1.34)
		var c := Vector3(width*s,y,z)
		var d := Vector3(width*s,y,-.365)
		q(a,b,c,d,K,GRAPHITE)
		var a1 := a.lerp(d,.1).lerp(b,.048)+Vector3(.01*s,0,0)
		var b1 := b.lerp(c,.125).lerp(a,.132)+Vector3(.021*s,0,0)
		var c1 := c.lerp(b,.072)+Vector3(.019*s,0,-.074)
		var d1 := d.lerp(a,.077)+Vector3(.019*s,0,.033)
		q(a1,b1,c1,d1,Color("14172a"),Color("385482"))
		q(a1,a1.lerp(b1,.18),d1.lerp(c1,.48),d1.lerp(c1,.21),Color("2d4161"),STEEL)
		q(a1.lerp(b1,.51)+Vector3(.012*s,0,0),a1.lerp(b1,.58)+Vector3(.012*s,0,0),c1.lerp(d1,.165)+Vector3(.012*s,0,0),c1.lerp(d1,.25)+Vector3(.012*s,0,0),K)
		q(c,b,b-Vector3(.154*s,0,0),c-Vector3(.102*s,0,0),light,paint)
		q(d,a,a-Vector3(.092*s,0,0),d-Vector3(.068*s,0,0),light,paint)
		q(c,d,Vector3((width-.09)*s,yf,-.328),Vector3((width-.09)*s,yf,z-.024),light,glint if s<0 else paint)
		q(c,Vector3((width-.09)*s,yf,z-.024),Vector3(0,yf,z-.024),Vector3(0,y,z),paint,light)
		q(d,Vector3((width-.09)*s,yf,-.328),Vector3(0,yf,-.328),Vector3(0,y,-.365),light)
	flat(0,yf,(z-.352)/2,(width-.09)*2,z+.304,light,paint)
	if sport:
		flat(-.255,yf+.004,(z-.352)/2,.15,z+.304,GRAPHITE,K)
		flat(-.137,yf+.005,(z-.352)/2,.034,z+.304,Color("fff1d2"))
	else:
		flat(0,yf+.005,-.05,.859,.456,K)
		flat(0,yf+.009,-.05,.814,.41,STEEL,GRAPHITE)
		if taxi:
			box(0,1.535,.15,.74,.15,.28,Color("ffe678"),Color("fff6ac"))
			for i in 7:
				back((i-3)*.095,1.535,.294,.094,.1,K if i%2==0 else paint)
	# Rear glass and windscreen, with a reflection band over the upper edge.
	for e in [-1,1]:
		var half := width-(.102 if e>0 else .068)
		var w := .666 if e>0 else .728
		var b := Vector3(w,.848 if e>0 else .818,1.34 if e>0 else -1.03)
		var a := b*Vector3(-1,1,1)
		var c := Vector3(half,y,z if e>0 else -.365)
		var d := c*Vector3(-1,1,1)
		q(a,b,c,d,Color("0c1226"),Color("395682"))
		var of := Vector3(0,.006,.003*e)
		var tint := Color("5876a2")
		q(a.lerp(b,.1)+of,a.lerp(b,.28)+of,d.lerp(c,.8)+of,d.lerp(c,.56)+of,Color("162442"),tint)
		q(a.lerp(b,.32)+of,a.lerp(b,.352)+of,d.lerp(c,.884)+of,d.lerp(c,.84)+of,Color("23365a"),tint)
		of *= 2.0
		for f in [0,.935]:
			q(a.lerp(d,f)+of,b.lerp(c,f)+of,b.lerp(c,f+.065)+of,a.lerp(d,f+.065)+of,K)
		if e>0 and sport:
			for i in 4:
				var f := .19+i*.142
				q(a.lerp(d,f)+of,b.lerp(c,f)+of,b.lerp(c,f+.017)+of,a.lerp(d,f+.017)+of,Color("17213b"))


func _tail() -> void:
	# Bumper lines, continuous light bar, inset plate and carbon diffuser.
	back(0,.717,1.966,1.718,.264,dark,paint)
	back(0,.684,1.973,1.709,.217,K,GRAPHITE)
	back(0,.693,1.979,1.622,.042,Color("ac052c"),RED)
	back(0,.559,1.975,1.705,.034,light,glint)
	back(0,.403,1.971,1.708,.276,dark,paint)
	back(0,.404,1.976,.584,.232,edge)
	back(0,.41,1.98,.498,.161,K)
	back(0,.413,1.984,.456,.124,Color("ecddc6"))
	for i in 7:
		back((i-3)*.057,.413,1.988,.03 if i%3 else .042,.073,GRAPHITE)
	box(0,.199,1.887,1.751,.215,.199,K,GRAPHITE)
	if sport:
		for i in 5:
			box((i-2)*.19,.166,1.85,.029,.185,.338,GRAPHITE,STEEL)
	for s in [-1,1]:
		if sport:
			back(.56*s,.697,1.983,.567,.17,Color("770d30"))
			back(.561*s,.707,1.987,.548,.135,Color("f50b31"))
			back(.553*s,.706,1.99,.486,.069,Color("640829"))
			back(.558*s,.747,1.994,.509,.032,Color("ffe5b5"))
			back(.54*s,.662,1.994,.442,.025,Color("ff8368"))
			for i in 3:
				back((.61+i*.078)*s,.699,1.993,.028,.078,RED)
			back(.643*s,.391,1.977,.322,.111,edge)
			for i in 3:
				back(.645*s,.35+i*.035,1.981,.284,.017,K)
			for k in 2:
				_exhaust((.544+k*.175)*s,.192)
		else:
			back(.664*s,.675,1.986,.367,.225,RED)
			back(.667*s,.72,1.99,.326,.065,Color("ffc49d"))
			back(.667*s,.641,1.99,.319,.035,Color("ff7982"))
		# Wrap the lamp around the haunch.
		q(Vector3(.85*s,.61,1.98),Vector3(.955*s,.635,1.784),Vector3(.965*s,.761,1.784),Vector3(.85*s,.78,1.98),Color("9d0b32"),RED)
	if sport:
		for s in [-1,1]:
			box(.481*s,.996,1.713,.05,.255,.154,K,STEEL)
			box(.925*s,1.118,1.753,.041,.14,.302,K,paint)
			box(.949*s,1.134,1.756,.012,.049,.204,paint,glint)
		box(0,1.119,1.753,1.872,.068,.231,K,GRAPHITE)
		box(0,1.153,1.852,1.833,.029,.046,GRAPHITE,STEEL)
		flat(-.255,1.16,1.725,.147,.162,paint)
		flat(-.137,1.16,1.725,.034,.162,glint)


func _exhaust(x: float,y: float) -> void:
	for i in 12:
		var a := Vector3(cos(i*TAU/12),sin(i*TAU/12),0)
		var b := Vector3(cos((i+1)*TAU/12),sin((i+1)*TAU/12),0)
		var ctr := Vector3(x,y,2.025)
		q(ctr+a*.064,ctr+b*.064,ctr+b*.082,ctr+a*.082,STEEL,SILVER)
		q(ctr+a*.082,ctr+b*.082,ctr+b*.082-Vector3(0,0,.06),ctr+a*.082-Vector3(0,0,.06),STEEL,GRAPHITE)


func _nose() -> void:
	back(0,.537,-1.965,1.545,.309,dark,light)
	back(0,.301,-1.969,1.491,.211,K)
	box(0,.13,-1.81,1.747,.077,.372,K,GRAPHITE)
	for s in [-1,1]:
		back(.54*s,.587,-1.97,.46,.165,K)
		back(.54*s,.604,-1.974,.415,.078,ICE)
		back(.71*s,.548,-1.977,.061,.092,Color.WHITE)
	if sport:
		for i in 4:
			box(0,.799+i*.013,-1.565+i*.079,.63-i*.04,.036,.066,K,GRAPHITE)


func _mirror(s: int) -> void:
	box(.853*s,.901,-.715,.194,.058,.075,GRAPHITE)
	box(.946*s,.934,-.732,.169,.103,.155,dark,light)
	back(.949*s,.937,-.649,.146,.067,K,STEEL)


func _wheel(side: int,z: float) -> void:
	var n := 20 if sport else 12
	var o := Vector3(.959*side,RADIUS,z)
	var u := Vector3(side,0,0)
	for i in n:
		var a := Vector3(0,cos(i*TAU/n),sin(i*TAU/n))
		var b := Vector3(0,cos((i+1)*TAU/n),sin((i+1)*TAU/n))
		if sport:
			# The tread and inner face become visible under opposite lock.
			var inside := o-u*.229
			q(inside+a*RADIUS,inside+b*RADIUS,inside,inside,TIRE,K)
			var start := o
			for offset in [.065, .080, .154, .169, .229]:
				var finish: Vector3 = o-u*offset
				var tint := GRAPHITE if offset in [.080, .169] else TIRE
				q(start+a*RADIUS,start+b*RADIUS,finish+b*RADIUS,finish+a*RADIUS,tint)
				start = finish
		else:
			q(o+a*RADIUS,o+b*RADIUS,o+b*RADIUS-u*.229,o+a*RADIUS-u*.229,K,TIRE)
		q(o+a*RADIUS,o+b*RADIUS,o+b*.31+u*.021,o+a*.31+u*.021,GRAPHITE,TIRE)
		q(o+a*.31+u*.021,o+b*.31+u*.021,o+b*.24+u*.022,o+a*.24+u*.022,TIRE,K)
		q(o+a*.24+u*.022,o+b*.24+u*.022,o+b*.215+u*.024,o+a*.215+u*.024,STEEL,SILVER)
		q(o+a*.215,o+b*.215,o,o,K,GRAPHITE)
		if i%2==0:
			q(o+a*.215+u*.023,o+b*.215+u*.023,o+b*.045+u*.029,o+a*.045+u*.029,STEEL,SILVER)
		q(o+a*.054+u*.031,o+b*.054+u*.031,o+u*.031,o+u*.031,GRAPHITE,light)


func _cargo() -> void:
	box(0,1.305,.402,1.863,1.519,3.102,paint,light)
	box(0,2.073,.432,1.764,.068,2.907,light,glint)
	q(Vector3(-.904,.759,-1.69),Vector3(.904,.759,-1.69),Vector3(.914,2.051,-1.131),Vector3(-.914,2.051,-1.131),K,STEEL)
	for s in [-1,1]:
		q(Vector3(.906*s,.749,-1.69),Vector3(.942*s,.826,-.564),Vector3(.942*s,1.993,-.564),Vector3(.916*s,2.056,-1.131),GRAPHITE,STEEL)
		box(.947*s,1.296,.70,.031,1.244,2.177,dark,light)
		box(.967*s,1.303,.70,.018,1.182,2.108,paint,light)
		box(.982*s,1.21,.70,.017,.106,2.08,Color("53acbe"))
		back(.428*s,1.268,1.963,.836,1.413,dark)
		back(.428*s,1.268,1.968,.778,1.357,paint,light)
		back(.423*s,1.565,1.974,.665,.561,K)
		back(.423*s,1.565,1.979,.601,.477,GRAPHITE,STEEL)
		back(.41*s,1.12,1.981,.789,.105,Color("53acbe"))
		box(.814*s,.793,1.973,.141,.624,.071,Color("b41337"),RED)
		back(.815*s,.87,2.012,.107,.301,RED)
		back(.815*s,.641,2.012,.107,.093,Color("ffd098"))
	back(0,.847,1.976,.401,.079,GRAPHITE)
	back(0,.491,1.98,.461,.145,K)
	back(0,.491,1.985,.416,.105,Color("eeebcb"))
	box(0,.277,1.912,1.86,.239,.181,GRAPHITE,STEEL)
	for i in 5:
		box((i-2)*.319,2.117,.688,.073,.031,2.06,paint,light)
