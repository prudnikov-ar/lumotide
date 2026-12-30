extends Node2D

const Sim = preload("res://sim.gd")
const DISPLAY = preload("res://fonts/unbounded.ttf")
const BODY = preload("res://fonts/nunito.ttf")
const REEF = preload("res://art/reef.webp")
const TEXTURES = {
	"jelly": preload("res://art/jelly.png"),
	"urchin": preload("res://art/urchin.png"),
	"pearl": preload("res://art/pearl.png"),
	"bumper": preload("res://art/bumper.png")
}
const RATIOS = {"jelly":5.12, "pearl":8.0, "bumper":4.0, "urchin":4.0}
const MUSIC = preload("res://audio/score.ogg")
const POP = preload("res://audio/pop.wav")
const SWISH = preload("res://audio/swoosh.wav")
const WHITE = Color("f5fcff")
const BLUE = Color("a9d8f6")
const MINT = Color("67ffe3")
const GOLD = Color("ffdb83")
const PINK = Color("ff87a2")
const INK = Color("081535")
const PALETTES = ["ffffff","afffef","c4c6ff","ffa5cf","84f5fe","be90ff","ffb990","84ffdf"]
const AREAS = ["Лагуна","Сады прилива","Колючий риф","Двойной вихрь","Водоворот","Три течения","Звёздный грот","Сердце моря"]
var sim = Sim.new()
var clock := 0.0
var state := "title"
var entered := 0.0
var drag := false
var anchor := Vector2.ZERO
var pointer := Vector2.ZERO
var active := -1
var target := ""
var buttons := {}
var aim: Array[Vector2] = []
var trail := []
var fx := []
var hits := {}
var face := 0.0
var shake := 0.0
var warning := 0.0
var splash := 0.0
var hint := 0.0
var notice := ""
var best := 0
var top_depth := 0
var max_chain := 0
var rescued := false
var seen := []
var perks := {}
var music := AudioStreamPlayer.new()
var sounds := []
var voice := 0
var muted := false
var from_state := "title"
var stones := {}
var bubbles := []
var best_before := 0

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var save := ConfigFile.new()
	save.load("user://lumotide.cfg")
	best = save.get_value("stats", "best", 0)
	top_depth = save.get_value("stats", "depth", 0)
	muted = save.get_value("stats", "muted", false)
	seen = save.get_value("stats", "seen", [])
	for id in Sim.UPGRADES:
		var path = "res://art/perks/" + id + ".png"
		if ResourceLoader.exists(path):
			perks[id] = load(path)
	for i in 68:
		bubbles.append(Vector3(randf()*400,randf()*760,randf()))
	add_child(music)
	music.stream = MUSIC
	music.volume_db = -10
	music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	for i in 8:
		var sound := AudioStreamPlayer.new()
		add_child(sound)
		sounds.append(sound)
	AudioServer.set_bus_mute(0,muted)

func save_game():
	var save := ConfigFile.new()
	save.set_value("stats","best",best)
	save.set_value("stats","depth",top_depth)
	save.set_value("stats","muted",muted)
	save.set_value("stats","seen",seen)
	save.save("user://lumotide.cfg")

func sound(stream, pitch = 1.0, db = -4):
	if muted:
		return
	var a = sounds[voice]
	voice = (voice + 1) % sounds.size()
	a.stream = stream
	a.pitch_scale = pitch
	a.volume_db = db
	a.play()

func begin():
	sim = Sim.new()
	trail.clear()
	fx.clear()
	hits.clear()
	max_chain = 0
	face = 0
	rescued = false
	best_before = best
	go("play")
	splash = 0.45
	announce("Собери все жемчужины", 2.8)

func announce(msg, seconds):
	notice = msg
	hint = seconds

func go(next):
	state = next
	entered = clock
	cancel_input()
	buttons.clear()

func cancel_input():
	drag = false
	aim.clear()
	target = ""
	active = -1

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_input()
		if state == "play":
			go("pause")

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			if state == "play": go("pause")
			elif state == "pause": go("play")
			elif state in ["guide","album"]: go(from_state)
		elif e.keycode == KEY_SPACE and state == "title":
			activate("start")
	if e is InputEventScreenTouch:
		if e.canceled: cancel_input()
		elif e.pressed: press(e.position,e.index)
		else: release(e.position,e.index)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: press(e.position,1000)
		else: release(e.position,1000)
	elif e is InputEventScreenDrag and e.index == active:
		move(e.position)
	elif e is InputEventMouseMotion and active == 1000:
		move(e.position)

func hit(p):
	for id in buttons:
		if buttons[id].has_point(p):
			return id
	return ""

func press(p,id):
	if active != -1: return
	if not music.playing and not muted: music.play()
	active = id
	target = hit(p)
	anchor = p
	pointer = p
	drag = target == "" and state == "play" and sim.phase == "aim"

func move(p):
	pointer = p
	if drag:
		var v = anchor - pointer
		aim = sim.preview(v.x,v.y)

func release(p,id):
	if active != id: return
	var v = anchor - p
	if drag:
		if v.length() >= 6:
			sim.shoot(v.x,v.y)
			hint = 0.0
		else:
			announce("Потяни назад и отпусти",1.6)
	elif target != "" and target == hit(p):
		activate(target)
	cancel_input()

func activate(id):
	if id == "sound":
		muted = not muted
		AudioServer.set_bus_mute(0,muted)
		if not muted and not music.playing: music.play()
		save_game()
	sound(POP,1.15,-7)
	match id:
		"start": begin()
		"pause": go("pause")
		"guide","album":
			from_state = state
			go(id)
		"back": go(from_state)
		"resume": go("play")
		"title": go("title")
		"rescue":
			rescued = true
			sim.shots = 2
			sim.phase = "aim"
			go("play")
			announce("Запас воздуха   +2",1.6)
		_:
			if state == "choice" and id in sim.choices:
				if not seen.has(id): seen.append(id)
				sim.choose(id)
				top_depth = maxi(sim.depth,top_depth)
				save_game()
				trail.clear()
				fx.clear()
				hits.clear()
				face = 0
				go("play")
				splash = 0.55
				announce("Ежи отнимают воздух!" if sim.depth == 3 else AREAS[sim.depth-1],2.2)

func _process(dt):
	clock += dt
	shake = maxf(0,shake - 30*dt)
	warning = maxf(0,warning-dt)
	splash = maxf(0,splash-dt)
	if state == "play":
		hint = maxf(0,hint-dt)
		sim.step(dt)
		for event in sim.events: react(event)
		sim.events.clear()
		var v := Vector2(sim.player.vx,sim.player.vy)
		var heading := clampf(v.x*0.0015,-0.95,0.95)
		if drag: heading = clampf((anchor.x-pointer.x)*0.007,-0.6,0.6)
		face = lerp_angle(face,heading,1-exp(-15*dt))
		if v.length() > 2:
			trail.append([Vector2(sim.player.x,sim.player.y),clock])
		while trail.size() and clock-trail[0][1] > 0.24:
			trail.pop_front()
		if sim.phase in ["won","lost","choice"]:
			best = maxi(best,sim.score)
			top_depth = maxi(top_depth,sim.depth)
			save_game()
			go(sim.phase)
	for i in range(fx.size()-1,-1,-1):
		if clock-fx[i].time > fx[i].life: fx.remove_at(i)
	queue_redraw()

func react(e):
	var p := Vector2(e.x,e.y)
	match e.type:
		"shoot":
			sound(SWISH,1.25-e.value*0.38,0)
			ripple(p,MINT,37)
		"wall":
			sound(POP,0.63,-13)
			ripple(p,BLUE,30)
		"pearl":
			max_chain = maxi(max_chain,sim.combo)
			sound(POP,minf(2.1,0.94+0.14*sim.combo))
			burst(p,GOLD,14)
			ripple(p,GOLD,50)
			popup(p,"+"+str(e.value),GOLD)
		"bumper":
			hits[p] = clock
			sound(POP,0.79,-4)
			burst(p,MINT,10)
			ripple(p,MINT,62)
			shake = 1.8
		"pulse": ripple(p,MINT,e.value)
		"air":
			popup(p+Vector2(0,28),"+1 воздух",MINT)
		"shield":
			burst(p,BLUE,18)
			popup(p,"Защита!",MINT)
			sound(SWISH,1.4)
		"urchin":
			hits[p] = clock
			sound(POP,0.42)
			sound(SWISH,0.67)
			shake = 5
			warning = 0.38
			burst(p,PINK,14)
			if e.value: popup(p,"−1 воздух",PINK)
		"clear":
			burst(p,GOLD,32)
			ripple(p,WHITE,140)
			sound(SWISH,1.35)
		"lost": sound(SWISH,0.65)
		"start": sound(SWISH,1.1)

func ripple(p,c,r):
	fx.append({"pos":p,"color":c,"time":clock,"life":0.44,"radius":r})

func burst(p,c,n):
	for i in n:
		fx.append({"pos":p,"color":c.lerp(WHITE,randf()),"time":clock,"life":randf_range(0.35,0.82),
			"vel":Vector2.from_angle(randf()*TAU)*randf_range(28,114),"size":randf_range(1,4)})

func popup(p,msg,c):
	fx.append({"pos":p,"color":c,"time":clock,"life":0.85,"text":msg})

# Drawing uses a 400 by 760 logical playfield. Fonts rasterize at the viewport scale.
func label(msg,x,y,size,c=WHITE,font=BODY,align=0,shadow=true):
	var dim = font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size)
	var o = Vector2(x-dim.x*(align+1)*0.5,y+(font.get_ascent(size)-font.get_descent(size))*0.5)
	if shadow: draw_string(font,o+Vector2(0,1.8),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(INK,c.a*0.52))
	draw_string(font,o,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func paragraph(msg,x,y,width,size,c=BLUE):
	var line = ""
	for word in msg.split(" "):
		var next = word if line.is_empty() else line+" "+word
		if BODY.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > width:
			label(line,x,y,size,c,BODY,-1)
			line = word
			y += size+3
		else:
			line = next
	label(line,x,y,size,c,BODY,-1)

func box(rect,fill,r=18,stroke=Color.TRANSPARENT,thick=1):
	var key = [fill,r,stroke,thick]
	if not stones.has(key):
		var style = StyleBoxFlat.new()
		style.bg_color = fill
		style.set_corner_radius_all(r)
		style.corner_detail = 12
		if stroke.a:
			style.border_color = stroke
			style.set_border_width_all(thick)
		stones[key] = style
	draw_style_box(stones[key],rect)

func star(p,r,c):
	if r < 0.65: return
	var points = PackedVector2Array()
	for i in 8:
		points.append(p+Vector2.from_angle(PI*0.25*i)*r*(0.29 if i%2 else 1.0)*Vector2(0.78,1))
	draw_colored_polygon(points,c)

func sprite(kind,p,r,offset=0.0,rot=0.0,tint=Color.WHITE):
	var tex = TEXTURES[kind]
	var w = tex.get_width()/4.0
	var f = int((clock+offset)*16/1.8)%16
	var d = RATIOS[kind]*r
	draw_set_transform(p,rot)
	draw_texture_rect_region(tex,Rect2(-d/2,-d/2,d,d),Rect2(f%4*w,floorf(f/4.0)*w,w,w),tint)
	draw_set_transform(Vector2.ZERO)

func token(id,p,size):
	if id in perks:
		draw_texture_rect(perks[id],Rect2(p-Vector2.ONE*size/2,Vector2.ONE*size),false)

func action(id,msg,y,primary=true,w=264):
	var rect = Rect2(200-w/2,y-26,w,52)
	buttons[id] = rect.grow(3)
	var down = target == id
	if down: rect.position.y += 3
	var color = MINT if primary else Color("123357")
	var rim = Color("d3fff8") if primary else Color("4986a4")
	box(Rect2(rect.position+Vector2(0,4 if not down else 1),rect.size),Color("139ba9") if primary else Color("060e27"),26)
	box(rect,color,26,rim,2 if primary else 1)
	label(msg,200,rect.position.y+26,15,INK if primary else WHITE,DISPLAY,0,false)

func control(id,p):
	buttons[id] = Rect2(p-Vector2(23,23),Vector2(46,46))
	draw_circle(p,19.5,Color("224e75") if target == id else Color("091d40b5"),true,-1,true)
	draw_circle(p,19.5,Color("699bc8"),false,1,true)
	if id == "sound":
		draw_colored_polygon(PackedVector2Array([p+Vector2(-10,-3),p+Vector2(-6,-3),p+Vector2(0,-8),p+Vector2(0,8),p+Vector2(-6,3),p+Vector2(-10,3)]),WHITE)
		if muted:
			for i in [-1,1]: draw_line(p+Vector2(4,3*i),p+Vector2(10,-3*i),PINK,2,true)
		else:
			for r in [6,10]: draw_arc(p,r,-0.75,0.75,12,WHITE,1.8,true)
	if id == "pause":
		for x in [-4,4]: box(Rect2(p.x+x-1.6,p.y-7,3.2,14),WHITE,2)
	if id == "guide": label("?",p.x,p.y,21,WHITE,DISPLAY)

func backdrop():
	var d = 0 if state in ["title","album"] else sim.depth-1
	draw_texture_rect(REEF,Rect2(0,0,400,760),false,Color(PALETTES[d]))
	for i in 11:
		var t = clock*0.68+i*4.04
		var p = Vector2(fposmod(clock*12+i*29+70*sin(i*3.0),590)-90,177+i*9+sin(t)*6)
		var c = Color(0.016,0.065,0.18,0.26)
		var s = 0.62+0.27*sin(i*1.1)
		draw_set_transform(p,0.14*cos(t),Vector2(s,s))
		draw_colored_polygon(PackedVector2Array([Vector2(-8,0),Vector2(-3,-3),Vector2(2,-3),Vector2(9,0),Vector2(3,2),Vector2(-3,3)]),c)
		draw_colored_polygon(PackedVector2Array([Vector2(-6,0),Vector2(-13+cos(6*t)*2,-4),Vector2(-13+cos(6*t)*2,4)]),c)
	draw_set_transform(Vector2.ZERO)
	for b in bubbles:
		var p = Vector2(b.x+sin(clock*0.74+b.y)*6,fposmod(b.y-clock*(4+b.z*13),780)-10)
		var a = 0.22+0.15*sin(clock*1.9+b.y)
		if b.z < 0.78:
			draw_circle(p,0.5+b.z,Color(MINT,a),true,-1,true)
		else:
			var r = 2+3*sin(b.x)*sin(b.x)
			draw_circle(p,r,Color(BLUE,a*0.72),false,0.8,true)
			draw_circle(p-Vector2(r*0.35,r*0.52),r*0.22,Color(WHITE,a),true,-1,true)

func _draw():
	buttons.clear()
	backdrop()
	if state == "title":
		title_screen()
	elif state == "play":
		playfield()
		hud()
	elif state == "guide":
		guide()
	elif state == "album":
		album()
	else:
		draw_rect(Rect2(0,0,400,760),Color("06113068"))
		if state == "pause": pause_panel()
		elif state == "choice": choice_panel()
		else: results()

func title_screen():
	control("sound",Vector2(35,40))
	control("guide",Vector2(365,40))
	var t = clock*1.65
	var center = Vector2(200+sin(t*0.43)*7,333+sin(t)*9)
	for i in 14:
		var p = center + Vector2.from_angle(i*2.4+clock*0.07)*Vector2(1.2,1.0)*(104+31*sin(i*12.0))
		star(p,3+2*sin(3*t+i),Color(WHITE,0.7))
	for i in 3:
		var p = [Vector2(69,362),Vector2(298,247),Vector2(326,398)][i]
		sprite("pearl",p+Vector2(0,7*sin(t+i*4)),[13,10,16][i],i*0.4)
	sprite("jelly",center,81,0,sin(t*0.8)*0.075)
	var name_y = 150+2*sin(clock)
	for a in [6,3,0]:
		var color = Color("102259") if a == 6 else Color("19759e")
		label("Lumo",224,name_y+a,48,WHITE if a == 0 else color,DISPLAY,1,false)
		label("tide",224,name_y+a,48,MINT if a == 0 else color,DISPLAY,-1,false)
	star(Vector2(49,name_y-27),9,GOLD)
	star(Vector2(366,name_y+14),6,MINT)
	label("Г Л У Б И Н Ы   С В Е Т А",200,202,13,BLUE,DISPLAY)
	if best > 0:
		label("Рекорд  %d    ·    Глубина  %d / 8" % [best, top_depth],200,508,15,GOLD)
	else:
		label("8 глубин   ·   10 способностей",200,508,15,BLUE)
	action("start","Погрузиться",563)
	action("album","Коллекция   %d / 10" % seen.size(),634,false,244)

func playfield():
	var offset = Vector2.from_angle(clock*134.0)*shake
	box(Rect2(13,85,374,590),Color("0010390c"),16,Color("6bd9fa33"))
	for p in [Vector2(13,100),Vector2(387,100),Vector2(13,660),Vector2(387,660)]:
		draw_line(p,p+Vector2(0,30 if p.y==100 else -30),Color("68eafc80"),1.4,true)
	for o in sim.objects:
		var age = clock-hits.get(o.pos,-5)
		var kick = 1+0.19*sin(age*17)*exp(-age*5)
		sprite(o.kind,o.pos+offset,o.r*kick,o.pos.x*0.19)
	var pos = Vector2(sim.player.x,sim.player.y)+offset
	var prev = pos
	for i in range(trail.size()-1,-1,-1):
		var a = 1-(clock-trail[i][1])/0.24
		var p = trail[i][0]+offset
		if p != prev:
			draw_line(prev,p,Color(MINT,a*0.23),a*18,true)
			draw_line(prev,p,Color(WHITE,a*0.6),a*4,true)
		prev = p
	var show_demo = sim.depth==1 and sim.shots==sim.startShots and sim.phase=="aim" and not drag
	if show_demo:
		var phase = fposmod(clock-entered,2.4)
		var v = Vector2(40,81)*smoothstep(0.18,1.45,phase)
		var a = smoothstep(0,0.3,phase)*(1-smoothstep(1.45,2,phase))
		for i in 9:
			draw_circle(pos-v*0.135*(i+2),2,Color(WHITE,a),true,-1,true)
		var touch = pos+v*0.8
		draw_line(pos,touch,Color(WHITE,0.36*a),2,true)
		draw_circle(touch,11,Color(WHITE,0.3*a),true,-1,true)
		draw_circle(touch,11,Color(WHITE,0.9*a),false,2,true)
	if drag:
		for i in range(2,aim.size()):
			var f = float(i)/aim.size()
			draw_circle(aim[i],2.65-f,Color(WHITE,1-0.65*f),true,-1,true)
		if aim.size()>2:
			draw_circle(aim.back(),5,MINT,false,1.4,true)
		draw_line(anchor,pointer,Color(MINT,0.56),2,true)
		draw_circle(anchor,6,Color(MINT,0.8),false,1.4,true)
		draw_circle(pointer,15,Color(WHITE,0.42),false,1.5,true)
		var power = minf(1,pointer.distance_to(anchor)/100)
		if power>0.04: draw_arc(pos,25,-PI/2,-PI/2+power*TAU,50,MINT,2.8,true)
	if sim.shields>0:
		draw_circle(pos,22,Color(MINT,0.7),false,1,true)
	if sim.upgrades.has("magnet"):
		draw_circle(pos,28+9*sim.upgrades.count("magnet"),Color(GOLD,0.29),false,1,true)
	sprite("jelly",pos,sim.player.r+1.6,0,face)
	for f in fx:
		var a = (clock-f.time)/f.life
		var c = Color(f.color,1-a)
		if "radius" in f:
			draw_circle(f.pos,f.radius*sqrt(a),c,false,1.7*(1-a)+0.4,true)
		elif "text" in f:
			label(f.text,clamp(f.pos.x,52,348),f.pos.y-20-45*a,16,Color(f.color,minf(1,(1-a)*3)),DISPLAY)
		else:
			star(f.pos+f.vel*(1-(1-a)*(1-a)),f.size*(1-a),c)
	if warning>0: draw_rect(Rect2(0,0,400,760),Color(PINK,warning*0.42))
	if splash>0: draw_rect(Rect2(0,0,400,760),Color(MINT,splash*0.38))
	if hint > 0 and not drag:
		box(Rect2(78,98,244,31),Color("081938cd"),16)
		label(notice,200,113,15,PINK if sim.depth==3 else WHITE)

func hud():
	box(Rect2(13,16,374,57),Color("08183ac2"),20,Color("4aa9c366"))
	label("ГЛУБИНА",32,33,10,BLUE,DISPLAY,-1)
	label("%02d / 08" % sim.depth,32,54,15,WHITE,DISPLAY,-1)
	sprite("pearl",Vector2(143,44),10)
	label("%d / %d" % [sim.total-sim.remaining,sim.total],161,44,15,GOLD,DISPLAY,-1)
	label("ОЧКИ",325,33,10,BLUE,DISPLAY,1)
	label(str(sim.score),325,54,16,WHITE,DISPLAY,1)
	control("pause",Vector2(359,44))
	box(Rect2(13,686,374,58),Color("091839e1"),19,Color("5ebad966"))
	label("ВОЗДУХ",31,706,10,BLUE,DISPLAY,-1)
	for i in sim.startShots:
		var p = Vector2(36+16*i,726)
		draw_circle(p,5.6,MINT if i<sim.shots else Color("243657"),true,-1,true)
		draw_circle(p,5.6,Color("85e8ff"),false,0.9,true)
		if i<sim.shots: draw_circle(p-Vector2(1.6,1.6),1.9,WHITE,true,-1,true)
	if sim.phase == "flight" and sim.combo>1:
		label("Серия  ×%d" % sim.combo,271,714,19,GOLD,DISPLAY)
	elif drag:
		label("Сила  %d%%" % mini(100,roundi(anchor.distance_to(pointer))),272,715,14,MINT,DISPLAY)
	elif sim.depth == 1:
		label("Потяни назад и отпусти",265,715,15,WHITE)
	else:
		for i in sim.upgrades.size():
			token(sim.upgrades[i],Vector2(363-28*i,715),29)

func guide():
	label("Как играть",200,100,26,WHITE,DISPLAY)
	var items = [
		["jelly","Потяни и отпусти","Тяни от любой точки экрана назад, как рогатку. Каждый бросок стоит один пузырёк воздуха."],
		["pearl","Собери весь жемчуг","Несколько жемчужин за бросок дают серию. Каждая следующая приносит больше очков."],
		["bumper","Используй актинии","Бирюзовые актинии ускоряют тебя. Рикошеть от них и от стен, чтобы достать дальние цели."],
		["urchin","Берегись ежей","Красные ежи тормозят тебя и отнимают ещё один пузырёк воздуха за бросок."]
	]
	for i in 4:
		var y = 156+i*116
		box(Rect2(24,y-17,352,107),Color("0a1a39db"),20,Color("65d9df55"))
		sprite(items[i][0],Vector2(66,y+33),19 if i!=1 else 14)
		label(items[i][1],105,y+6,15,MINT,DISPLAY,-1)
		paragraph(items[i][2],105,y+31,253,14,WHITE)
	action("back","Понятно",666)

func pause_panel():
	control("sound",Vector2(357,44))
	label("Пауза",200,161,29,WHITE,DISPLAY)
	label("%02d   ·   %s" % [sim.depth,AREAS[sim.depth-1]],200,205,16,MINT)
	sprite("jelly",Vector2(200,302+sin(clock*2)*4),45)
	action("resume","Продолжить",425)
	action("guide","Как играть",497,false)
	action("album","Способности",569,false)
	action("title","Выйти из забега",641,false)

func album():
	var owned = from_state == "pause"
	label("Способности" if owned else "Коллекция",200,64,25,WHITE,DISPLAY)
	label("В этом забеге" if owned else "Открыто   %d / 10" % seen.size(),200,103,15,MINT)
	for i in 10:
		var id = Sim.UPGRADES.keys()[i]
		var y = 157+i*52
		var amount = sim.upgrades.count(id) if owned else int(id in seen)
		box(Rect2(19,y-24,362,49),Color("0c2148e8") if amount else Color("060d269c"),12)
		if amount:
			token(id,Vector2(47,y),42)
			var suffix = ("  ×%d" % amount) if amount>1 else ""
			label(Sim.UPGRADES[id].name+suffix,76,y-10,13,MINT,DISPLAY,-1)
			label(Sim.UPGRADES[id].desc,76,y+10,12,WHITE,BODY,-1)
		else:
			draw_circle(Vector2(47,y),16,Color("557bac66"))
			label("?",47,y,16,BLUE)
			label(Sim.UPGRADES[id].name if owned else "Не открыто",76,y,14,BLUE,BODY,-1)
	action("back","Назад",697)

func choice_panel():
	label("ГЛУБИНА  %02d   ПРОЙДЕНА" % sim.depth,200,92,13,MINT,DISPLAY)
	label("Выбери усиление",200,141,24,WHITE,DISPLAY)
	label("Останется с тобой до конца забега",200,181,15,BLUE)
	for i in 3:
		var id = sim.choices[i]
		var up = Sim.UPGRADES[id]
		var y = 267+i*124
		var r = Rect2(23,y-54,354,108)
		if clock-entered>0.22: buttons[id] = r
		box(r,Color("124a65") if target==id else Color("0d234bf5"),22,Color("89ffe8") if target==id else Color("4889a9"),2)
		token(id,Vector2(69,y),66)
		label(up.name,112,y-24,17,WHITE,DISPLAY,-1)
		paragraph(sim.upgrade_desc(id),112,y+4,239,15,BLUE)
		var count = sim.upgrades.count(id)
		if count or id not in seen:
			label("×"+str(count+1) if count else "НОВОЕ",357,y-25,10,GOLD,DISPLAY,1)
	label("Дальше   ·   "+AREAS[sim.depth],200,622,15,MINT)
	label("%d очков   ·   Бонус за воздух  +%d" % [sim.score,sim.shots*100],200,662,14,GOLD)

func results():
	var won = state == "won"
	var extra = not won and not rescued
	label("ВСЕ  8  ГЛУБИН" if won else "ГЛУБИНА   %02d / 08" % sim.depth,200,106,14,MINT,DISPLAY)
	label("Сердце моря" if won else "Воздух иссяк",200,154,26,WHITE,DISPLAY)
	sprite("jelly",Vector2(200,267+sin(clock*2)*6),62,0,sin(clock)*0.12)
	for i in 12:
		var p = Vector2(200,270)+Vector2.from_angle(0.1*clock+i*TAU/12)*Vector2(124,76)
		star(p,5+sin(clock*3+i)*3,GOLD if won else BLUE)
	label(str(sim.score),200,403,34,GOLD,DISPLAY)
	label("Новый рекорд!" if sim.score>best_before else "Рекорд   %d" % best,200,448,16,WHITE)
	label("Лучшая серия   ×%d" % max_chain,200,477,15,BLUE)
	if extra:
		action("rescue","Запас воздуха   +2",555)
		label("Один раз за забег",200,603,14,BLUE)
	else:
		action("start","Ещё раз",555)
	action("title","В меню",661,false)
