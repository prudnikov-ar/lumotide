extends Node2D

const Cars = preload("res://cars.gd")
const Drive = preload("res://drive.gd")
const DISPLAY = preload("res://fonts/unbounded.ttf")
const TEXT = preload("res://fonts/nunito.ttf")
const FIRE = Color("ff5824")
const SUN = Color("ffb64d")
const ICE = Color("63ecff")
const WHITE = Color("f5f8ff")
const BLUE = Color("acbad3")
const DARK = Color("090e1b")
const SPEED_RATIO = 0.4
const STEP = Drive.DT
const THUMB_RANGE = 90.0
const THUMB_DEAD = 3.5
var sim
var mode = "menu"
var clock = 0.0
var age = 0.0
var game_seed = 0
var best = 0
var previous = 0
var muted = false
var inverted = false
var near_count = 0
var score = 0
var gear = 1
var notification = ""
var notify_time = 0.0
var notify_color = ICE
var record_hit = false
var pointers = {}
var thumbs = {}
var controls = {}
var pressed = {}
var buffer = 0.0
var direction = 0.0
var steering = 0.0
var left_push = 0.0
var right_push = 0.0
var turn_accumulator = 0.0
var dim = Vector2(400,760)
var center = Vector2.ZERO
var cam_x = 0.0
var cam_s = 0.0
var driver_pos = Vector2.ZERO
var shake = 0.0
var particles = []
var tracks = []
var last_print = -100.0
var drift_age = 0.0
var rear_spin = 0.0
var front_lock = 0.0
var longest = 0.0
var sound = {}
var world = preload("res://world.gd").new()
var glow
var smoke
var shade

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	var cfg = ConfigFile.new()
	cfg.load("user://night-drift.cfg")
	best = cfg.get_value("race","best",0)
	inverted = cfg.get_value("race","inverted",false)
	muted = cfg.get_value("race","muted",false)
	AudioServer.set_bus_mute(0,muted)
	for key in ["engine","skid","crash","track"]:
		var a = AudioStreamPlayer.new()
		a.stream = load("res://audio/"+key+".ogg")
		a.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		a.volume_db = -60
		add_child(a)
		sound[key] = a
	add_child(world)
	prepare_lights()
	sim = Drive.new(12)
	swap_mode("menu")
	cam_s = 90

func save():
	var cfg = ConfigFile.new()
	cfg.set_value("race","best",best)
	cfg.set_value("race","muted",muted)
	cfg.set_value("race","inverted",inverted)
	cfg.save("user://night-drift.cfg")

func swap_mode(next):
	if mode=="play" and next=="pause" and score>best:
		best=score
		save()
	mode = next
	age = 0.0
	reset_controls()
	controls.clear()

func reset_controls():
	pointers.clear()
	thumbs.clear()
	pressed.clear()
	buffer = 0.0
	steering = 0
	direction = 0
	left_push = 0
	right_push = 0

func start(repeat):
	if not repeat or not game_seed: game_seed = randi_range(1,2147483645)
	sim = Drive.new(game_seed)
	swap_mode("play")
	cam_s = 0
	cam_x = 0
	previous = best
	record_hit = false
	score = 0
	near_count = 0
	gear = 1
	drift_age = 0.0
	longest = 0.0
	notify_time = 0.0
	shake = 0.0
	tracks.clear()
	particles.clear()
	last_print = -100.0
	rear_spin = 0.0
	front_lock = 0.0
	turn_accumulator = 0
	sound.crash.stop()
	for key in ["track","engine","skid"]:
		if not sound[key].playing: sound[key].play()

func activate(key):
	match key:
		"invert":
			inverted = not inverted
			save()
		"sound":
			muted = not muted
			AudioServer.set_bus_mute(0,muted)
			save()
		"start": start(false)
		"again": start(true)
		"pause": swap_mode("pause")
		"resume": swap_mode("play")
		"menu":
			sim = Drive.new(12)
			particles.clear()
			tracks.clear()
			cam_s = 90
			front_lock = 0.0
			swap_mode("menu")
			for key2 in sound: sound[key2].stop()

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset_controls()
		if mode=="play": swap_mode("pause")

func _input(e):
	if e is InputEventKey and not e.echo:
		if e.pressed and e.keycode in [KEY_ESCAPE,KEY_P]:
			if mode=="play": activate("pause")
			elif mode=="pause": activate("resume")
		elif e.pressed and e.keycode in [KEY_SPACE,KEY_ENTER]:
			if mode=="menu": activate("start")
			elif mode=="pause": activate("resume")
			elif mode=="crash" and age>0.6: activate("again")
		elif e.keycode in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
			var id = -int(e.keycode)
			if not e.pressed: pointers.erase(id)
			elif mode=="play": turn(id,-1 if e.keycode in [KEY_LEFT,KEY_A] else 1)
	elif e is InputEventScreenTouch:
		if e.canceled:
			pointers.erase(e.index)
			thumbs.erase(e.index)
			pressed.erase(e.index)
			buffer = 0.0
		elif e.pressed: press(e.index,e.position-center)
		else: release(e.index,e.position-center)
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		if e.pressed: press(900,e.position-center)
		else: release(900,e.position-center)
	elif e is InputEventScreenDrag: move(e.index,e.position-center)
	elif e is InputEventMouseMotion: move(900,e.position-center)

func hit(p):
	for key in controls:
		if controls[key].has_point(p): return key
	return ""

func press(id,p):
	var key = hit(p)
	if key!="": pressed[id]=key
	elif mode=="play":
		# A stationary thumb near an edge still works as a button. The
		# middle is neutral so a drag can start without choosing a side.
		var offset = p.x - 200.0
		turn(id,signf(offset)*smoothstep(35.0,118.0,absf(offset)))
		thumbs[id] = {"origin":p.x, "start":sim.elapsed, "dragging":false}

func release(id,p):
	if id in pressed:
		var action = pressed[id]
		pressed.erase(id)
		if hit(p)==action: activate(action)
	pointers.erase(id)
	thumbs.erase(id)

func move(id,p):
	if id not in thumbs: return
	var thumb = thumbs[id]
	if not thumb.dragging:
		if absf(p.x-thumb.origin) <= THUMB_DEAD: return
		thumb.dragging = true
		# Pick up a held turn at its current angle. A fresh swipe starts
		# relative to the touch, even if it starts on the opposite side.
		var held = (-sim.rack if inverted else sim.rack)*smoothstep(0.08,0.28,sim.elapsed-thumb.start)
		thumb.origin -= held*(THUMB_RANGE-THUMB_DEAD)
		buffer = 0.0
	# Carry the anchor along at full travel. Reversing the thumb then
	# unwinds the turn immediately, even after a long swipe.
	thumb.origin = clampf(thumb.origin,p.x-THUMB_RANGE,p.x+THUMB_RANGE)
	var distance = p.x-thumb.origin
	var amount = maxf(0.0,absf(distance)-THUMB_DEAD)/(THUMB_RANGE-THUMB_DEAD)
	pointers[id] = signf(distance)*amount

func turn(id,side):
	pointers.erase(id)
	pointers[id] = side
	direction = side
	buffer = lerpf(0.083, 0.056, smoothstep(230,520,sim.speed))

func update_input(dt):
	if not pointers.is_empty(): steering = pointers.values().back()
	elif buffer>0: steering = direction
	else: steering = 0
	buffer = maxf(0,buffer-dt)

func mix_audio(dt):
	var active = mode == "play"
	var kph = sim.speed*SPEED_RATIO
	var gears = [0,108,134,161,191,225]
	if active and gear < 5 and kph > gears[gear]: gear+=1
	var rpm = clampf(inverse_lerp(gears[gear-1] if gear>1 else 82,gears[gear],kph),0,1)
	var pitch = 0.79+0.48*rpm+0.14*sim.wheelspin+0.14*sim.skid+gear*0.025
	sound.engine.pitch_scale = lerpf(sound.engine.pitch_scale,pitch,1-exp(-10*dt))
	sound.skid.pitch_scale = 0.86+0.27*sim.skid
	var mix = {"track":-11.0 if active else -22.0,"engine":-6.0 if active else -60.0,
		"skid":linear_to_db(0.001+sim.skid*0.53) if active else -60.0}
	for key in mix:
		sound[key].volume_db = lerpf(sound[key].volume_db,mix[key],1-exp(-22*dt))

func toast(msg,c):
	notification = msg
	notify_color = c
	notify_time = 1.1

func _process(dt):
	clock += dt
	age += dt
	dim = get_viewport_rect().size
	center = (dim-Vector2(400,760))*0.5
	if mode=="play":
		turn_accumulator += minf(dt,0.125)
		while turn_accumulator >= STEP and not sim.crashed:
			update_input(STEP)
			sim.step(STEP,-steering if inverted else steering)
			front_lock = move_toward(front_lock,clampf(sim.wheel_angle,-0.61,0.61),STEP*12)
			rear_spin += STEP*sim.speed*sim.wheelspin*(0.25+0.36*sim.skid)/(world.U*Cars.RADIUS)
			turn_accumulator -= STEP
			if absf(sim.slip_angle)>0.105:
				drift_age += STEP
				longest = maxf(drift_age,longest)
			else: drift_age=0.0
			if sim.skid>0.18 and sim.s-last_print>4.0:
				lay_rubber()
		notify_time = maxf(0,notify_time-dt)
		score = int(sim.s/9)
		if previous>0 and score>previous and not record_hit:
			record_hit = true
			toast("НОВЫЙ РЕКОРД!",SUN)
		cam_s = sim.s
		var follow = lerpf(sim.road(sim.s),sim.x,0.41)+clampf(sim.vx*0.038,-13,13)
		cam_x = lerpf(cam_x,follow,1-exp(-9*dt))
		left_push = maxf(0.0,-sim.rack)
		right_push = maxf(0.0,sim.rack)
		for event in sim.events:
			if event.type=="near":
				near_count+=1
				toast("НА ГРАНИ   × %d" % near_count,ICE)
			elif event.type=="oil": toast("СКОЛЬЗКО!",SUN)
		sim.events.clear()
		if sim.crashed: crash()
	elif mode=="menu":
		cam_s += dt*65
		cam_x = sim.road(cam_s)
	if mode!="pause":
		shake = maxf(0,shake-41*dt)
		for i in range(particles.size()-1,-1,-1):
			var b = particles[i]
			b.age += dt
			if b.age>=b.life: particles.remove_at(i)
		while not tracks.is_empty() and (tracks.front().s<cam_s-450 or tracks.size()>150): tracks.pop_front()
	world.sync(sim,mode=="menu",cam_s,cam_x,clock,dt,tracks,shake)
	world.record(previous if mode!="menu" else 0,sim,center)
	Cars.update_wheels(world.hero,front_lock,cam_s/(world.U*Cars.RADIUS),rear_spin)
	mix_audio(dt)
	queue_redraw()

func crash():
	swap_mode("crash")
	best=maxi(score,best)
	save()
	shake = 12.0
	sound.crash.volume_db = -3
	sound.crash.play()
	for i in 41:
		var a=randf_range(-PI,PI)
		particles.append({"x":sim.x+sin(sim.angle)*26,"s":sim.s+cos(sim.angle)*26,"age":0.0,
			"vel":Vector2.from_angle(a)*randf_range(70,380),"life":randf_range(0.16,0.73),"spark":true})

func lay_rubber():
	last_print = sim.s
	var sn=sin(sim.angle)
	var cs=cos(sim.angle)
	var wheels = []
	for side in [-1,1]:
		var x = sim.x + side*Drive.HALF_TRACK*cs - Drive.HALF_WHEELBASE*sn
		var s = sim.s - side*Drive.HALF_TRACK*sn - Drive.HALF_WHEELBASE*cs
		wheels.append(Vector2(x,s))
		if randf()<0.45+sim.skid*0.25:
			particles.append({"x":x,"s":s,"age":0.0,"vel":Vector2(side*randf_range(14,56)-sin(sim.angle)*90,randf_range(25,70)),
				"life":randf_range(0.42,0.90),"spark":false,"scale":sim.skid})
	tracks.append({"s":sim.s,"w":wheels,"a":sim.skid})

func prepare_lights():
	# Generated once, then reused for every car, street lamp and plume.
	var soft = Image.create(128,128,false,Image.FORMAT_RGBA8)
	var fog = Image.create(128,128,false,Image.FORMAT_RGBA8)
	var fade = Image.create(4,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		var v = y/127.0
		for i in 4: fade.set_pixel(i,y,Color(1,1,1,pow(1-v,1.5)))
		for x in 128:
			var u = x/63.5-1.0
			var r = minf(1,Vector2(u,2*v-1).length())
			soft.set_pixel(x,y,Color(1,1,1,pow(1-r,2.4)))
			fog.set_pixel(x,y,Color(1,1,1,1-smoothstep(0,1,r)))
	glow = ImageTexture.create_from_image(soft)
	smoke = ImageTexture.create_from_image(fog)
	shade = ImageTexture.create_from_image(fade)

func light(p,w,h,c):
	draw_texture_rect(glow,Rect2(p.x-w*0.5,p.y-h*0.5,w,h),false,c)

func _draw():
	position = center
	controls.clear()
	if mode=="menu":
		title_screen()
		return
	driver_pos=world.cam.unproject_position(Vector3(0,0.75,0))-center
	draw_fx()
	if mode=="play":
		draw_rush()
		hud()
	elif mode=="pause": paused()
	else: results()

func draw_fx():
	for b in particles:
		var f = b.age/b.life
		var loc = Vector3((b.x-sim.x)/18.0,0.4+f*0.49,(sim.s-b.s)/18.0)
		if loc.z>5.0 or world.cam.is_position_behind(loc): continue
		var p = world.cam.unproject_position(loc)-center+b.vel*b.age
		if b.spark:
			draw_line(p,p+b.vel*(1-f)*0.065,Color(SUN,1-f),2,true)
			light(p,16,16,Color(FIRE,1-f))
		else:
			var r = 14+f*83
			draw_texture_rect(smoke,Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,Color(0.78,0.83,0.92,0.46*(1-f)*b.scale))
	for side in [-1,1]:
		var rear = Vector3(0.56*side,0.71,2.01).rotated(Vector3.UP,-sim.angle)
		var p = world.cam.unproject_position(rear)-center
		light(p,44,32,Color(1,0.045,0.0,0.5))

func draw_rush():
	var a = smoothstep(248,500,sim.speed)
	if a>0.0:
		for i in 25:
			var y = fposmod(clock*(510+i*27)+i*104.8,1050)-180
			var x = (-center.x+fposmod(i*13.7,42)) if i%2 else (400+center.x-fposmod(i*21.2,46))
			draw_line(Vector2(x,y),Vector2(x+(x-200)*0.042,y+27+a*41),Color(0.76,0.89,1,a*0.38),1.2,true)

func txt(msg,x,y,size,color=WHITE,align=0,slant=0.0,font=DISPLAY):
	var w = font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var t = Transform2D(Vector2(1,0),Vector2(-slant,1),Vector2(x,y))
	draw_set_transform_matrix(t)
	var p = Vector2(-(align+1)*w*0.5,(font.get_ascent(size)-font.get_descent(size))*0.5)
	draw_string(font,p+Vector2(0,2),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(0,0.015,0.06,0.4*color.a))
	draw_string(font,p,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
	draw_set_transform(Vector2.ZERO)

func slant_box(rect,c,cut=9):
	var a = rect.position
	var b = rect.end
	draw_colored_polygon(PackedVector2Array([a+Vector2(cut,0),Vector2(b.x,a.y),b-Vector2(cut,0),Vector2(a.x,b.y)]),c)

func lines(x,y,height,c):
	for i in 3:
		slant_box(Rect2(x+10*i,y,11,height),c,5)

func button(key,msg,y,hot=true):
	var tap = key in pressed.values()
	var box = Rect2(48,y-29,304,58)
	controls[key] = box
	if tap: box.position.y+=2
	if hot:
		slant_box(Rect2(box.position+Vector2(0,4),box.size),Color("8b2514"),14)
		slant_box(box,SUN if tap else FIRE,14)
		slant_box(Rect2(box.position,Vector2(304,2)),Color("ffba7d"),1)
		for j in 3:
			slant_box(Rect2(290+j*12,box.position.y,22,58),Color("ffbd8340"),14)
	else:
		slant_box(box,Color("74839d"),14)
		slant_box(box.grow(-1.5),Color("343e55") if tap else Color("101829"),14)
	txt(msg,200,box.position.y+29,17,WHITE,0,0.15)

func small(key,p):
	controls[key]=Rect2(p-Vector2.ONE*24,Vector2(48,48))
	slant_box(Rect2(p.x-21,p.y-19,42,38),Color("374563") if key in pressed.values() else Color("182238e5"),7)
	if key=="pause":
		for dx in [-5,3]: slant_box(Rect2(p.x+dx-2,p.y-7,7,14),WHITE,3)
	elif key=="sound":
		draw_colored_polygon(PackedVector2Array([p+Vector2(-10,-3),p+Vector2(-6,-3),p+Vector2(0,-8),p+Vector2(0,8),p+Vector2(-6,3),p+Vector2(-10,3)]),WHITE)
		if muted:
			for i in [-1,1]: draw_line(p+Vector2(4,3*i),p+Vector2(10,-3*i),FIRE,2,true)
		else:
			for r in [6,10]: draw_arc(p,r,-0.75,0.75,12,WHITE,1.8,true)

func fade_ends(top,bottom):
	draw_texture_rect(shade,Rect2(-center.x,-center.y,dim.x,top),false,Color("050711f6"))
	draw_texture_rect(shade,Rect2(-center.x,760+center.y-bottom,dim.x,-bottom),false,Color("050711f2"))

func inversion_switch(y):
	controls["invert"] = Rect2(86,y-23,228,46)
	var active = "invert" in pressed.values()
	slant_box(Rect2(90,y-19,220,38),Color("344461") if active else Color("182238ef"),9)
	txt("ИНВЕРСИЯ",113,y,12,WHITE,-1,0.10)
	txt("ВКЛ" if inverted else "ВЫКЛ",237,y,11,SUN if inverted else BLUE,0,0.08)
	var track = Color("ff5824") if inverted else Color("505e79")
	draw_line(Vector2(268,y),Vector2(285,y),track,16,true)
	for x in [268,285]: draw_circle(Vector2(x,y),8,track,true,-1,true)
	draw_circle(Vector2(285 if inverted else 268,y),6,WHITE,true,-1,true)

func title_screen():
	fade_ends(336+center.y,326+center.y)
	small("sound",Vector2(359,39-center.y*0.75))
	lines(28,27-center.y*0.75,18,FIRE)
	txt("РЕКОРД  %d М" % best,69,36-center.y*0.75,12,WHITE,-1,0.1)
	var y=126-center.y*0.49
	txt("NIGHT",186,y+4,62,Color("25354b"),0,0.22)
	txt("NIGHT",186,y,62,WHITE,0,0.22)
	txt("DRIFT",207,y+63,65,Color("972108"),0,0.22)
	txt("DRIFT",207,y+58,65,FIRE,0,0.22)
	lines(40,y+54,22,WHITE)
	lines(325,y-9,22,FIRE)
	txt("Машина разгоняется сама",200,536+center.y*0.1,17,WHITE,0,0,TEXT)
	txt("Веди пальцем влево или вправо.",200,565+center.y*0.1,15,BLUE,0,0,TEXT)
	txt("Чем дальше ведёшь, тем сильнее занос.",200,585+center.y*0.1,15,BLUE,0,0,TEXT)
	button("start","СТАРТ",656+center.y*0.45)
	inversion_switch(720+center.y*0.55)

func hud():
	fade_ends(152,121)
	var y = 41-center.y
	txt("%d" % score,20,y-5,25,WHITE,-1,0.12)
	txt("МЕТРОВ",21,y+19,10,BLUE,-1)
	txt("%d" % roundi(sim.speed*SPEED_RATIO),202,y-5,25,WHITE,0,0.13)
	txt("КМ/Ч",200,y+19,10,FIRE)
	small("pause",Vector2(361,y))
	var stage = inverse_lerp(225,530,sim.speed)
	for i in 15:
		var c = Color("69769168")
		if i<2+stage*13: c=FIRE if i>=11 else WHITE
		slant_box(Rect2(140+i*8,y+32,8,5),c,2)
	if notify_time>0.0:
		var a = minf(1,notify_time*3)
		slant_box(Rect2(97,95-center.y,206,31),Color(DARK,0.76*a))
		txt(notification,200,110-center.y,13,Color(notify_color,a),0,0.12)
	if sim.oil>0:
		light(driver_pos,148,165,Color("a534ff44"))
	if drift_age>0.17:
		var slip = roundi(rad_to_deg(absf(sim.slip_angle)))
		var top = 660 + center.y
		slant_box(Rect2(110,top-12,180,25),Color("0a1223cb"),7)
		txt("ДРИФТ   %d°   %.1f c" % [slip,drift_age],200,top,12,SUN,0,0.12)
	var by = 714+center.y
	# Show the current steering travel between the two edge controls.
	draw_line(Vector2(119,by+26),Vector2(281,by+26),Color(WHITE,0.27),2,true)
	var marker = Vector2(200+81*sim.rack,by+26)
	draw_line(Vector2(200,by+26),marker,FIRE,3,true)
	slant_box(Rect2(marker-Vector2(5,4),Vector2(10,8)),WHITE,2)
	for side in [-1,1]:
		var active = left_push if side<0 else right_push
		var xx = 200+side*(143+center.x)
		slant_box(Rect2(xx-39,by-25,78,50),Color(1,0.31,0.1,active*0.56),10)
		var pulse = 0.55+0.24*cos(clock*6) if sim.elapsed<3.0 else 0.43
		for i in [-1,1]:
			var p = Vector2(xx+7*i+side*active*5,by)
			draw_polyline(PackedVector2Array([p+Vector2(-side*6,-11),p+Vector2(side*4,0),p+Vector2(-side*6,11)]),Color(WHITE,minf(1,active+pulse)),4,true)
	txt("РЕКОРД",200,by-10,10,BLUE)
	txt("%d М" % maxi(score,best),200,by+9,15,SUN if record_hit else WHITE,0,0.12)

func overlay():
	draw_rect(Rect2(-center,dim),Color("030916b8"))
	fade_ends(248,248)
	small("sound",Vector2(357,40-center.y*0.7))

func paused():
	overlay()
	txt("ПАУЗА",200,202,36,WHITE,0,0.19)
	txt("%d М" % score,200,262,24,FIRE,0,0.15)
	button("resume","ПРОДОЛЖИТЬ",374)
	button("menu","В МЕНЮ",456,false)
	inversion_switch(536)

func results():
	if age<0.24: draw_rect(Rect2(-center,dim),Color(1,0.5,0.26,0.36*(1-age/0.24)))
	if age<0.67: return
	overlay()
	var won = score>previous
	txt("НОВЫЙ РЕКОРД" if won else "АВАРИЯ",200,147,25 if won else 32,SUN if won else FIRE,0,0.17)
	txt("%d М" % score,200,214,44,WHITE,0,0.18)
	txt(sim.reason,200,266,17,BLUE,0,0,TEXT)
	draw_line(Vector2(54,306),Vector2(346,306),Color("d4ecff3d"),1)
	txt("Рекорд",55,334,16,BLUE,-1,0,TEXT)
	txt("%d м" % best,345,334,16,WHITE,1,0.12)
	txt("Скорость",55,366,16,BLUE,-1,0,TEXT)
	txt("%d км/ч" % roundi(sim.speed*SPEED_RATIO),345,366,16,WHITE,1,0.12)
	txt("Обгонов на грани",55,398,16,BLUE,-1,0,TEXT)
	txt(str(near_count),345,398,16,ICE,1,0.12)
	txt("Лучший занос",55,430,16,BLUE,-1,0,TEXT)
	txt("%.1f с" % longest,345,430,16,WHITE,1,0.12)
	button("again","ЕЩЁ РАЗ",522)
	button("start","НОВАЯ ТРАССА",604,false)
	controls["menu"] = Rect2(120,652,160,50)
	txt("В МЕНЮ",200,676,13,BLUE,0,0.1)
