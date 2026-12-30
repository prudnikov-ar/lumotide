extends RefCounted

# Every copy of a prop shares its mesh. The first surface is opaque. A second
# additive surface is used only for the pools and halos of illuminated props.
static var _cache := {}

static func build(kind: String) -> Node3D:
	if not _cache.has(kind):
		var maker = new()
		match kind:
			"barrier": maker._barrier()
			"cone": maker._cone()
			"oil": maker._oil()
			"lamp": maker._lamp()
			"sign": maker._sign()
			_: return Node3D.new()
		var mesh := ArrayMesh.new()
		maker.solid.submit(mesh, false)
		maker.glow.submit(mesh, true)
		_cache[kind] = mesh
	var node := MeshInstance3D.new()
	node.name = kind
	node.mesh = _cache[kind]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

class Surface:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()

	func tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		colors.append(ca)
		colors.append(cb)
		colors.append(cc)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
		tri(a, b, c, tint, tint, tint)
		tri(a, c, d, tint, tint, tint)

	func submit(mesh: ArrayMesh, additive: bool) -> void:
		if vertices.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if additive:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)

var solid := Surface.new()
var glow := Surface.new()
const METAL := Color("536581")
const DARK := Color("20283c")
const BLACK := Color("0d1426")
const WHITE := Color("e6f3ff")

func _front(x: float, y: float, z: float, w: float, h: float, tint: Color) -> void:
	solid.quad(Vector3(x-w/2,y-h/2,z), Vector3(x+w/2,y-h/2,z),
		Vector3(x+w/2,y+h/2,z), Vector3(x-w/2,y+h/2,z), tint)

func _box(x: float, y: float, z: float, w: float, h: float, d: float, tint: Color) -> void:
	var a := Vector3(x-w/2, y-h/2, z+d/2)
	var b := a + Vector3.RIGHT*w
	var c := b + Vector3.UP*h
	var e := a + Vector3.UP*h
	var v := Vector3.FORWARD*d
	solid.quad(a,b,c,e,tint)
	solid.quad(a+v,b+v,c+v,e+v,tint.darkened(0.18))
	solid.quad(a,e,e+v,a+v,tint.darkened(0.13))
	solid.quad(b,c,c+v,b+v,tint.darkened(0.37))
	solid.quad(e,c,c+v,e+v,tint.lerp(WHITE,0.22))
	solid.quad(a,b,b+v,a+v,tint.darkened(0.58))

# Turned parts with one cool reflection and a darker face away from the lamps.
func _lathe(x: float, y0: float, y1: float, r0: float, r1: float, tint: Color, n := 12) -> void:
	for i in n:
		var t := TAU*i/n
		var u := TAU*(i+1)/n
		var a := Vector3(cos(t),0,sin(t))
		var b := Vector3(cos(u),0,sin(u))
		var bottom := Vector3(x,y0,0)
		var top := Vector3(x,y1,0)
		var facing := (a+b).normalized().dot(Vector3(-0.65,0,0.76))
		var tone := tint.darkened(0.42*clampf(0.7-facing,0,1))
		tone = tone.lerp(WHITE,0.23*pow(maxf(facing,0.0),24))
		solid.quad(bottom+a*r0,bottom+b*r0,top+b*r1,top+a*r1,tone)
		if r1 > 0.0001 and is_equal_approx(y0,y1) == false and r0 == 0:
			solid.tri(top,top+a*r1,top+b*r1,tint,tint,tint)

func _halo(center: Vector3, width: float, height: float, color: Color, ground := false) -> void:
	var right := Vector3.RIGHT * width * 0.5
	var up := (Vector3.BACK if ground else Vector3.UP) * height * 0.5
	var middle := Color(color,color.a*0.34)
	var clear := Color(color,0)
	for i in 16:
		var a := TAU*i/16
		var b := TAU*(i+1)/16
		var p := cos(a)*right + sin(a)*up
		var q := cos(b)*right + sin(b)*up
		var r := center + p*0.39
		var t := center + q*0.39
		glow.tri(center,r,t,color,middle,middle)
		glow.tri(r,t,center+q,middle,middle,clear)
		glow.tri(r,center+q,center+p,middle,clear,clear)

func _barrier() -> void:
	for x0 in [-1.76, 1.76]:
		var x := float(x0)
		_box(x,0.10,0,0.68,0.20,28.0/18,BLACK)
		_box(x,0.21,0,0.47,0.09,1.30,METAL)
		_box(x,0.80,0,0.22,1.25,0.31,METAL)
		_box(x,0.28,0.49,0.38,0.10,0.08,Color("ff4923"))
		_front(x,0.4,0.16,0.19,0.15,WHITE)
		_box(x,1.45,0,0.37,0.16,0.34,DARK)
		_lathe(x,1.53,1.72,0.15,0.14,Color("ff7009"),8)
		_lathe(x,1.72,1.79,0.14,0.08,Color("ffe486"),8)
		_lathe(x,1.79,1.79,0.08,0.0,Color("fff8ce"),8)
		_front(x,1.64,0.152,0.23,0.10,Color("ffeb99"))
		_halo(Vector3(x,1.65,0.19),0.94,0.94,Color(1,0.34,0.03,0.85))
	_box(0,0.38,-0.05,3.54,0.12,0.11,DARK)
	_box(0,0.99,0,82.0/18,0.86,0.39,DARK)
	_box(0,1.397,0,4.52,0.047,0.403,METAL)
	_front(0,0.99,0.201,4.44,0.745,WHITE)
	for i in 5:
		var a := -2.22 + 0.90*i
		solid.quad(Vector3(a,0.6175,0.207),Vector3(a+0.46,0.6175,0.207),
			Vector3(a+0.84,1.3625,0.207),Vector3(a+0.38,1.3625,0.207), Color("fa243b"))
	_front(0,0.63,0.214,4.44,0.024,Color("c25969"))
	for x in [-2.10,2.10]:
		for y in [0.71,1.265]:
			_front(x,y,0.217,0.074,0.074,DARK)
			_front(x,y,0.22,0.043,0.043,METAL)

func _cone() -> void:
	# Octagonal rubber foot with clipped corners.
	var w := 12.0/18.0
	var d := 13.0/18.0
	var loop := [Vector2(-w+0.13,d),Vector2(w-0.13,d),Vector2(w,d-0.13),
		Vector2(w,-d+0.13),Vector2(w-0.13,-d),Vector2(-w+0.13,-d),
		Vector2(-w,-d+0.13),Vector2(-w,d-0.13)]
	var lift := Vector3.UP*0.15
	for i in loop.size():
		var a := Vector3(loop[i].x,0,loop[i].y)
		var b := Vector3(loop[(i+1)%8].x,0,loop[(i+1)%8].y)
		solid.quad(a,b,b+lift,a+lift,DARK if i%2 == 0 else METAL)
		solid.tri(lift,b+lift,a+lift,Color("293048"),DARK,DARK)
	var orange := Color("ff5714")
	_lathe(0,0.15,0.25,0.6,0.58,Color("eb390a"),16)
	_lathe(0,0.25,0.29,0.58,0.50,orange,16)
	var ys := [0.29,0.61,0.86,1.08,1.31,1.56]
	for i in 5:
		var y0: float = ys[i]
		var y1: float = ys[i+1]
		_lathe(0,y0,y1,0.5-(y0-0.29)*0.3,0.5-(y1-0.29)*0.3,orange if i%2==0 else WHITE,16)
	_lathe(0,1.56,1.56,0.119,0.074,Color("ff9856"))
	_lathe(0,1.56,1.56,0.074,0.0,BLACK)

func _oil() -> void:
	# Irregular contour with thin interference colors in the oil film.
	const N := 36
	var shape := PackedVector2Array()
	var rect := Rect2()
	for i in N:
		var a := TAU*i/N
		var p := Vector2.from_angle(a) * (1.0+0.11*sin(3*a+1.6)+0.085*cos(6*a-1)+0.04*sin(8*a))
		rect = rect.expand(p)
		shape.append(p)
	var radii := [0.0,0.35,0.53,0.60,0.77,0.84,0.93,0.965,1.0]
	var brightness := [0.04,0.10,0.26,0.61,0.15,0.64,0.93,0.37,0.038]
	var prev_pts := PackedVector3Array()
	var prev_colors := PackedColorArray()
	for band in radii.size():
		var pts := PackedVector3Array()
		var colors := PackedColorArray()
		var k: float = radii[band]
		for i in N:
			var a := TAU*i/N
			var edge := (shape[i] - rect.get_center()) / rect.size * Vector2(62.0/18,42.0/18)
			var p := Vector2(-0.4,0.12).lerp(edge,k)
			pts.append(Vector3(p.x,0.02,p.y))
			var hue := fposmod(0.5+0.26*sin(a*2.0+k)+1.2*k,1.0)
			colors.append(Color.from_hsv(hue,0.79,brightness[band]))
		if band:
			for i in N:
				var j := (i+1)%N
				solid.tri(prev_pts[i],pts[i],pts[j],prev_colors[i],colors[i],colors[j])
				if band > 1:
					solid.tri(prev_pts[i],pts[j],prev_pts[j],prev_colors[i],colors[j],prev_colors[j])
		prev_pts = pts
		prev_colors = colors

func _lamp() -> void:
	_box(0,0.08,0,0.55,0.16,0.55,DARK)
	_lathe(0,0.16,0.85,0.21,0.175,METAL,8)
	_lathe(0,0.85,0.92,0.176,0.13,Color("73e7ff"),8)
	_lathe(0,0.92,5.75,0.13,0.085,METAL,8)
	_box(0,5.77,0,0.19,0.29,0.21,METAL)
	# Tapered upward bracket supporting the flat light fixture.
	for z in [-0.10,0.10]:
		solid.quad(Vector3(0,5.35,z),Vector3(-1.6,6.00,z),Vector3(-1.6,6.18,z),Vector3(0,5.90,z),METAL)
	solid.quad(Vector3(0,5.9,-0.10),Vector3(-1.6,6.18,-0.10),
		Vector3(-1.6,6.18,0.10),Vector3(0,5.9,0.10),Color("819aba"))
	solid.quad(Vector3(0,5.35,-0.10),Vector3(-1.6,6,-0.10),
		Vector3(-1.6,6,0.10),Vector3(0,5.35,0.10),DARK)
	_box(-2.39,6.075,0,1.92,0.23,0.56,DARK)
	_box(-2.39,6.19,0,1.74,0.08,0.43,METAL)
	_box(-2.42,5.967,0,1.75,0.08,0.48,Color("43ecfa"))
	_front(-2.42,6.025,0.29,1.74,0.06,Color("abffff"))
	solid.quad(Vector3(-3.23,5.92,-0.19),Vector3(-1.61,5.92,-0.19),
		Vector3(-1.61,5.92,0.19),Vector3(-3.23,5.92,0.19),Color("eeffff"))
	_halo(Vector3(-2.42,5.97,0.30),3.7,1.9,Color(0.16,0.83,1,0.49))
	_halo(Vector3(-2.42,5.98,0.305),3.1,0.59,Color(0.5,1,1,0.69))
	_halo(Vector3(-2.9,0.015,0),9.2,9.9,Color(0.17,0.65,1,0.21),true)

func _chevron(x: float, y: float, z: float, width: float, tint: Color) -> void:
	var a := Vector3(x+0.20-width/2,y,z)
	var b := Vector3(x+0.20+width/2,y,z)
	for side in [-1,1]:
		var v := Vector3(-0.40,side*0.445,0)
		solid.quad(a,b,b+v,a+v,tint)

func _sign() -> void:
	_box(0,0.08,0,0.46,0.16,0.46,DARK)
	_box(0,1.43,0,0.16,2.68,0.16,METAL)
	_box(0,0.46,0,0.23,0.53,0.23,DARK)
	_box(0,2.655,0.07,3.0,1.31,0.23,METAL)
	_front(0,2.655,0.19,2.94,1.25,Color("ffb633"))
	_front(0,2.655,0.2,2.83,1.14,BLACK)
	for x in [-0.88,0.0,0.88]:
		_chevron(x,2.655,0.21,0.37,Color("bf4a02"))
		_chevron(x,2.655,0.218,0.284,Color("ffb908"))
		_chevron(x,2.655,0.225,0.126,Color("fff1a4"))
		_halo(Vector3(x,2.655,0.26),1.49,1.77,Color(1,0.46,0.025,0.42))
