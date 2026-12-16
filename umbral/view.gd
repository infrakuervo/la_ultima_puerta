extends Node2D
const M = preload("res://defense.gd")
const MAP := Rect2(0,0,974,720)
const SIDE := Rect2(974,0,306,720)
const MINI := Rect2(34,610,140,83)
const CENTER := Vector2(487,360)
const START := Rect2(993,652,268,48)
const TREE := Rect2(993,596,268,43)
const PACK_1 := Rect2(993,250,268,96)
const PACK_2 := Rect2(993,358,268,96)
const Z_OUT := Rect2(34,548,39,39)
const Z_IN := Rect2(80,548,39,39)
const HOME := Rect2(126,548,48,39)
const TEMP := Rect2(210,600,751,39)
const FG := Color("f5eddf")
const MUTED := Color("b7a9ac")
const GOLD := Color("f8ba70")
const BLUE := Color("acd9e4")
const VIOLET := Color("d4a4fd")
const PANEL := Color("1e1821")
const LINE := Color("705059")
const BOUNDS := Color("79454b")
const DARK := Color("120f17")
const PACK_ART = preload("res://art/sobre_ceniza.png")
const PORTRAITS := {
	"ojo": preload("res://art/ojo.png"),
	"sapo": preload("res://art/sapo.png"),
	"alacran": preload("res://art/alacran.png"),
	"horno": preload("res://art/horno.png"),
	"trueno": preload("res://art/trueno.png"),
	"manta": preload("res://art/manta.png"),
}
const REVEAL_DURATION := 3.35

var game
var camera := Vector2.ZERO
var zoom_world := 0.62
var mouse := Vector2(-1,-1)
var acc := 0.0
var anim := 0.0
var fx := []
var patches := []
var f := ThemeDB.fallback_font
var gate_texture: Texture2D
var msg := ""
var msg_time := 0.0
var reveal := []
var reveal_time := 0.0
var study_tab := 0
var album_page := 0
var audio := []
var cues := {}
var last_play := {}
var channel := 0
var mute := false
const MUTE := Rect2(1220,23,42,30)

func _ready() -> void:
	var path := "" if Engine.has_meta("remake_ephemeral") else "user://umbral_incremental.json"
	game = M.new(path)
	var gate_path := "res://art/puerta.png"
	if ResourceLoader.exists(gate_path):
		gate_texture=load(gate_path)
	if DisplayServer.get_name()!="headless":
		for quality in [["opening",190,710,0.42],["spawn",730,1120,0.13],["gate",112,46,0.25],["kill",410,206,0.067],["guardian",70,230,0.60],["click",430,630,0.065]]:
			cues[quality[0]]=_cue(quality[1],quality[2],quality[3])
		for i in 6:
			var player:=AudioStreamPlayer.new()
			player.volume_db=-17.0
			audio.append(player)
			add_child(player)
	var rng := RandomNumberGenerator.new()
	rng.seed = 882012
	for i in 199:
		var p := Vector2(rng.randf_range(-1390,1390),rng.randf_range(-990,990))
		var r := rng.randf_range(3.0,22.0)
		patches.append({ "p":p, "r":r, "style":i % 5 })

func _cue(start:float,end:float,seconds:float)->AudioStreamWAV:
	const RATE:=22050
	var frames:=int(RATE*seconds)
	var smp:=PackedByteArray()
	smp.resize(frames*2)
	var arg:=0.0
	for i in frames:
		var t:=float(i)/frames
		arg+=lerpf(start,end,t)*TAU/RATE
		var signal_value:float=(sin(arg)+0.29*sin(arg*1.52)+0.07*sin(arg*3.1))*minf(1.0,t*90.0)*pow(1.0-t,1.8)
		smp.encode_s16(i*2,roundi(signal_value*11300))
	var snd:=AudioStreamWAV.new()
	snd.format=AudioStreamWAV.FORMAT_16_BITS
	snd.mix_rate=RATE
	snd.data=smp
	return snd

func _sound(k:String,gap:float)->void:
	if mute or audio.is_empty():return
	if anim-float(last_play.get(k,-100.0))<gap:return
	last_play[k]=anim
	var pl:AudioStreamPlayer=audio[channel]
	channel=(channel+1)%audio.size()
	pl.stream=cues[k]
	pl.play()

func _pos(p: Vector2) -> Vector2:
	return (p-camera)*zoom_world+CENTER

func _world(p: Vector2) -> Vector2:
	return (p-CENTER)/zoom_world+camera

func aimable() -> bool:
	return MAP.grow(-1.0).has_point(mouse) and not Rect2(15,533,180,177).has_point(mouse) and not (_augment_ready() and TEMP.has_point(mouse))

func _process(delta: float) -> void:
	if game == null: return
	anim += delta
	msg_time=maxf(0.0,msg_time-delta)
	reveal_time=maxf(0.0,reveal_time-delta)
	mouse=get_local_mouse_position()
	if not game.tree_open:
		var direction := Vector2(
			float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-
			float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-
			float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
		if direction != Vector2.ZERO:
			camera += direction.normalized() * minf(delta,0.07)*650.0/zoom_world
			_clamp_camera()
	if game.status=="going":
		acc+=minf(delta,0.12)
		while acc>=M.STEP:
			acc-=M.STEP
			game.step(_world(mouse) if aimable() else Vector2.INF)
		for event in game.events:
			match String(event.type):
				"open","tome":_sound("opening",0.30)
				"summon":_sound("spawn",0.18)
				"gate":_sound("gate",0.17)
				"boss","victory":_sound("guardian",0.5)
				"kill":_sound("kill",0.10)
			if event.type=="reveal":
				reveal=event.cards.duplicate()
				reveal_time=REVEAL_DURATION
				continue
			var ttl := 0.88 if event.type in ["open","boss","victory","tome"] else 0.28
			if event.type=="victory":
				note("¡Guardián derrotado! Disponible el sobre del Abismo.")
			fx.append({"d":event,"age":0.0,"ttl":ttl})
		game.events.clear()
	for i in range(fx.size()-1,-1,-1):
		fx[i].age+=delta
		if fx[i].age>=fx[i].ttl:
			fx.remove_at(i)
	queue_redraw()

func _clamp_camera() -> void:
	var visible_left := maxf(0.0, M.FIELD.size.x*0.5-MAP.size.x*0.5/zoom_world)
	var visible_top := maxf(0.0,M.FIELD.size.y*0.5-MAP.size.y*0.5/zoom_world)
	camera=camera.clamp(Vector2(-visible_left,-visible_top),Vector2(visible_left,visible_top))

func note(t: String) -> void:
	msg=t
	msg_time=3.0

func zoom_by(factor: float, point: Vector2=CENTER) -> void:
	var p:=_world(point)
	zoom_world=clampf(zoom_world*factor,0.28,1.42)
	camera=p-(point-CENTER)/zoom_world
	_clamp_camera()

func _input(e: InputEvent) -> void:
	if game==null: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			if game.tree_open: game.tree_open=false
			elif game.opener: game.opener=0
			elif game.status=="going": game.paused=not game.paused
		elif e.keycode==KEY_SPACE and game.status!="going" and not game.tree_open:
			_launch()
		elif e.keycode==KEY_T and game.status!="going":
			game.tree_open=not game.tree_open
		elif e.keycode==KEY_H:
			camera=Vector2.ZERO
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_LEFT:
			click(e.position)
		elif e.button_index==MOUSE_BUTTON_RIGHT:
			game.opener=0
		elif MAP.has_point(e.position) and e.button_index==MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1.13,e.position)
		elif MAP.has_point(e.position) and e.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(0.884,e.position)
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_MIDDLE and MAP.has_point(e.position) and not game.tree_open:
		camera-=e.relative/zoom_world
		_clamp_camera()

func _launch() -> void:
	if game.begin():
		camera=Vector2.ZERO
		acc=0.0
		fx.clear()
		if not game.dropped.is_empty():
			note("Ya tienes un sobre en el suelo. Haz clic sobre su sello.")
		else:
			note("Mueve la Garra sobre grupos para dañarlos.")
			if game.stock["1"]>0:
				game.open_choose(1)

func _album_toggle()->Rect2:
	return Rect2(936,168,135,39)

func _study_keys()->Array:
	return M.STUDIES.keys().slice(0,6) if study_tab==0 else M.STUDIES.keys().slice(6,9)

func _study_rect(i:int)->Rect2:
	return Rect2(179+(i%3)*313,226+floori(i/3.0)*167,293,149)

func _augment_ready()->bool:
	return game.status=="going" and not game.paused and game.time>=18.0 and not game.upgrade_chosen

func _augment_rect(i:int)->Rect2:
	return Rect2(210+i*251,600,248,39)

func _pack_click(tier:int,r:Rect2,p:Vector2) -> void:
	if p.x<r.position.x+61 and game.stock[str(tier)]>0:
		if not game.open_choose(tier):
			note("Empieza un intento para abrirlo en el campo.")
	elif game.buy(tier):
		note("Comprado. Clic en el suelo para colocarlo." if game.open_choose(tier) else "Comprado. Llévalo al siguiente intento.")
	elif tier > game.tier:
		note("Derrota al Guardián para desbloquearlo.")
	elif game.stock[str(tier)]>0:
		if game.open_choose(tier):
			note("Elige en qué punto invocar las bestias.")
	elif game.coin<M.PACKS[tier]:
		note("Te faltan monedas para el sobre.")

func click(p: Vector2) -> void:
	if MUTE.has_point(p):
		mute=not mute
		return
	if game.tree_open:
		if Rect2(936,122,135,40).has_point(p):
			game.tree_open=false
			return
		for i in 3:
			if Rect2(180+i*163,168,155,39).has_point(p):
				study_tab=i
				_sound("click",0.08)
				return
		if study_tab==2 and _album_toggle().has_point(p):
			album_page=1-album_page
			return
		if study_tab < 2:
			var ids:=_study_keys()
			for i in ids.size():
				if _study_rect(i).has_point(p):
					if game.learn(ids[i]):
						_sound("opening",0.08)
					else:
						note("Comprueba Maestría y requisito.")
					return
		return
	if game.status=="going" and game.paused:
		if Rect2(316,326,342,59).has_point(p):
			game.paused=false
		if Rect2(316,394,342,50).has_point(p):
			game._end()
		return
	if _augment_ready() and TEMP.has_point(p):
		for i in M.RUN_AUGMENTS.size():
			if _augment_rect(i).has_point(p):
				var k: String = M.RUN_AUGMENTS.keys()[i]
				if game.pick_upgrade(k):
					note(M.RUN_AUGMENTS[k][1])
		return
	if Z_OUT.has_point(p):
		zoom_by(0.78)
	elif Z_IN.has_point(p):
		zoom_by(1.28)
	elif HOME.has_point(p):
		camera=Vector2.ZERO
	elif MINI.has_point(p):
		camera=M.FIELD.position+(p-MINI.position)/MINI.size*M.FIELD.size
		_clamp_camera()
	elif START.has_point(p):
		if game.status=="going":
			if game.boss_down:
				game._end()
			else:
				game.paused=true
		else:
			_launch()
	elif TREE.has_point(p) and game.status!="going":
		game.tree_open=true
	elif PACK_1.has_point(p):
		_pack_click(1,PACK_1,p)
	elif PACK_2.has_point(p):
		_pack_click(2,PACK_2,p)
	elif MAP.has_point(p) and game.status=="going":
		if game.break_pack_at(_world(p)):
			note("¡Las tres cartas cobran vida aquí!")
		elif game.opener>0:
			if not game.plant(_world(p)):
				note("Busca suelo libre o deja espacio para tres bestias.")
			else:
				note("Sobre colocado. Pulsa sobre él para romper el sello.")

func _text(s:String,p:Vector2,sz:int,color:Color=FG,width:float=-1.0,align:int=HORIZONTAL_ALIGNMENT_LEFT)->void:
	var actual:=sz
	if width>0:
		while actual>10 and f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x>width-4:
			actual-=1
	draw_string(f,p,s,align,width,actual,color)

func _label(s:String,r:Rect2,sz:int,color:Color=FG)->void:
	_text(s,Vector2(r.position.x,r.get_center().y+sz*0.33),sz,color,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _btn(r:Rect2,s:String,accent:bool=false,available:bool=true)->void:
	var color:=Color("94412b") if accent else Color("33232d")
	if r.has_point(mouse) and available: color=color.lightened(0.20)
	draw_rect(r,color if available else Color("241f2a"))
	draw_rect(r,GOLD if accent and available else LINE,false,1.4)
	_label(s,r,19 if accent else 15,FG if available else MUTED)

func _diamond(p:Vector2, r:float, c:Color)->void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),c)

func _land()->void:
	draw_rect(Rect2(M.FIELD.position,M.FIELD.size),Color("211624"))
	draw_rect(M.FIELD,BOUNDS,false,7.0)
	draw_rect(M.FIELD.grow(-14.0),Color("3b2338"),false,5.0)
	for y in range(-975,980,65):
		for x in range(-1400,1410,84):
			var p:=Vector2(x+(42 if y%2==0 else 0),y)
			var n:=0.012+0.013*(sin(y*0.243+x*0.36)*0.5+0.5)
			draw_rect(Rect2(p,Vector2(81,62)),Color(0.67,0.39,0.61,n),false,1.5)
	for pp in patches:
		var p:Vector2=pp.p
		var r:float=pp.r
		if not MAP.grow(40).has_point(_pos(p)):
			continue
		if pp.style==0:
			draw_circle(p,r*1.6,Color("270b25"))
			draw_line(p-Vector2(r*1.4,r*0.3),p+Vector2(9,r*0.8),Color("532533"),3.2,true)
			draw_circle(p+Vector2(r*0.9,1),2.5,Color("d5543b"))
		elif pp.style==1:
			_diamond(p,r,Color("302738"))
			_diamond(p-Vector2(3,3),r*0.6,Color("3a2a3c"))
		else:
			draw_circle(p,r*1.3,Color(0.21,0.09,0.18,0.5))
	for r in [123,380,690,950]:
		draw_arc(Vector2.ZERO,r,0.0,TAU,92,Color(0.56,0.35,0.47,0.16),2,true)
	for j in 8:
		var d:=Vector2.from_angle(j*TAU/8)
		for r in [124,380,690,950]:
			_diamond(d*r,7,Color("684157"))
	for i in 27:
		var angle:=float(i)*2.39996
		var shift:=90.0+fposmod(anim*(19+i%3)+i*165,900)
		var p:=Vector2.from_angle(angle)*shift
		draw_circle(p,1.4+i%2,Color(1.0,0.36,0.16,0.29*(1.0-shift/1100.0)))

func _gate()->void:
	var hp:float=game.hp/game.hp_max
	for r in [101,85,72,61,51]:
		draw_circle(Vector2.ZERO,float(r),Color(0.97,0.28,0.09,0.057))
	draw_circle(Vector2.ZERO,62,Color("25171e"))
	draw_arc(Vector2.ZERO,60,0,TAU,48,Color("ae6343"),4,true)
	draw_arc(Vector2.ZERO,55,-PI*0.5,-PI*0.5+TAU*hp,80,GOLD if hp>0.42 else Color("ff6159"),5,true)
	for i in 8:
		var d:=Vector2.from_angle(i*TAU/8.0)
		_diamond(d*61,6.5,GOLD if i%2==0 else Color("bd7358"))
	if gate_texture!=null:
		draw_texture_rect(gate_texture,Rect2(-63,-66,126,126),false,Color(1.17,1.10,1.04))
		return
	draw_rect(Rect2(-30,-31,60,62),Color("563344"))
	draw_colored_polygon(PackedVector2Array([Vector2(-30,-18),Vector2(-16,-37),Vector2(16,-37),Vector2(30,-18),Vector2(30,26),Vector2(-30,26)]),Color("7e4547"))
	draw_rect(Rect2(-20,-17,40,47),Color("240b1d"))
	draw_circle(Vector2(0,-5),20,Color("280a1f"))
	var glow:=lerpf(0.2,0.6,sin(anim*2.7)*0.5+0.5)
	draw_rect(Rect2(-16,-14,32,41),Color(0.96,0.26,0.08,glow))
	for i in 5:
		draw_line(Vector2(-15+7.5*i,-18),Vector2(-15+7.5*i,27),Color("1e1321"),3.8,true)
	draw_line(Vector2(-25,7),Vector2(25,7),Color("1e1321"),4.4,true)

func _enemy(e:Dictionary)->void:
	if not MAP.grow(112).has_point(_pos(e.pos)): return
	if e.boss:
		for i in 4:
			draw_circle(e.pos,49+14.0*i,Color(1.0,0.2,0.24,0.059))
	var r:=44.0 if e.boss else (18.0 if e.armored else (16.0 if e.ranged else 14.0))
	var dir:Vector2=e.vel
	var perp:=Vector2(-dir.y,dir.x)
	var co:=Color("ffc7a6") if e.boss else (Color("c4a4dc") if e.ranged else (Color("abafd1") if e.armored else Color("e78b6f")))
	if e.flash>0.0: co=co.lightened(0.50)
	draw_circle(e.pos+Vector2(0,4),r*1.13,Color(0.03,0.01,0.04,0.79))
	draw_circle(e.pos-dir*r*0.17,r,Color("352730"))
	draw_colored_polygon(PackedVector2Array([e.pos+dir*r*1.07,e.pos-dir*r*0.58+perp*r,e.pos-dir*r*0.59-perp*r]),co)
	draw_circle(e.pos+dir*r*0.18,r*0.43,Color("362139"))
	for side in [-1,1]:
		draw_circle(e.pos+dir*r*0.48+perp*r*0.33*side,r*0.13,Color("fff1ba"))
	if e.ranged:
		draw_arc(e.pos+dir*11.0,9.0,dir.angle()-1.0,dir.angle()+1.0,9,co,2.4,true)
	if e.hp<e.max or e.boss:
		var top:Vector2=e.pos+Vector2(-r,-r-9)
		draw_rect(Rect2(top,Vector2(r*2,4 if e.boss else 2.5)),Color("241018"))
		draw_rect(Rect2(top,Vector2(r*2*e.hp/e.max,4 if e.boss else 2.5)),Color("ff6a54"))

func _troop(u:Dictionary)->void:
	if not MAP.grow(70).has_point(_pos(u.pos)): return
	var d:Array=M.UNITS[u.unit]
	var c:=Color(d[2])
	if u.flash>0.0:c=c.lerp(Color("ff716f"),0.62)
	var v:Vector2=u.pos+Vector2(0,sin(anim*6+u.pos.x)*2.0)
	draw_circle(v,18.3,Color("160e1b"))
	draw_arc(v,18.0,0,TAU,18,GOLD if u.foil else c,3.3,true)
	match String(d[6]):
		"bolt":
			draw_colored_polygon(PackedVector2Array([v+Vector2(-14,0),v+Vector2(-7,-8),v+Vector2(7,-8),v+Vector2(14,0),v+Vector2(7,8),v+Vector2(-7,8)]),c)
			draw_circle(v,4,DARK)
		"tar":
			draw_circle(v,10,c)
			draw_circle(v+Vector2(2,-3),4,DARK)
		"claw":
			draw_arc(v,10,-0.66,PI*1.35,13,c,5.0,true)
			_diamond(v+Vector2(6,-3),6,c)
		"fire":
			_diamond(v,14,c)
			_diamond(v,6,GOLD)
		"chain":
			draw_polyline(PackedVector2Array([v+Vector2(-8,10),v+Vector2(3,0),v+Vector2(-2,0),v+Vector2(8,-10)]),c,4.7,true)
		"sweep":
			draw_arc(v,12,-2.8,-0.36,11,c,5.8,true)
	if u.foil:
		_diamond(v+Vector2(0,-21),4.5,GOLD)
	if u.hp<u.max:
		draw_rect(Rect2(v.x-16,v.y+19,32,3.8),Color("2a1c29"))
		draw_rect(Rect2(v.x-16,v.y+19,32*u.hp/u.max,3.8),Color("93e2b9"))

func _world_fx()->void:
	for item in fx:
		var d:Dictionary=item.d
		var t:float=item.age/item.ttl
		var c:=Color(d.color,1.0-t)
		if d.target!=Vector2.INF:
			if String(d.type)!="cursor":
				draw_line(d.p,d.target,Color(c,0.21*(1-t)),7.0,true)
			draw_line(d.p,d.target,c,1.9,true)
			draw_circle(d.target,8.0*(1.0-t),c)
		else:
			draw_arc(d.p,lerpf(d.r*0.24,d.r,t),0,TAU,29,c,2 if d.type=="kill" else 4,true)
			if d.type!="kill":draw_circle(d.p,d.r*(0.6+t*0.4),Color(c,0.11*(1.0-t)))

func _pack_texture(p:Vector2,x:float,y:float)->void:
	draw_texture_rect(PACK_ART,Rect2(p-Vector2(x,y)*0.5,Vector2(x,y)),false)

func _portrait(key:String,r:Rect2,c:Color)->void:
	var t:Texture2D=PORTRAITS.get(key)
	if t!=null:
		var ratio:=minf(r.size.x/t.get_width(),r.size.y/t.get_height())
		var size:=t.get_size()*ratio
		draw_texture_rect(t,Rect2(r.get_center()-size*0.5,size),false,c)
	elif key=="tomo":
		var book:=Rect2(r.get_center()-Vector2(23,16),Vector2(46,32))
		draw_rect(book,Color("3c2036"))
		draw_rect(book,Color("fe9555"),false,2)
		draw_line(book.get_center()-Vector2(0,16),book.get_center()+Vector2(0,16),Color("bf684a"),3,true)
		for j in 3:
			draw_line(book.position+Vector2(5,7+8*j),book.position+Vector2(17,7+8*j),Color("d89b6a"),1.8,true)
		_diamond(book.get_center()+Vector2(10,0),7,Color("fb9a65"))

func _playfield()->void:
	draw_rect(MAP,Color("140e1b"))
	draw_set_transform(CENTER-camera*zoom_world,0,Vector2.ONE*zoom_world)
	_land()
	_gate()
	for u in game.troops:_troop(u)
	for e in game.enemies:_enemy(e)
	for pk in game.dropped:
		draw_circle(pk.pos,49,Color(0.94,0.42,0.12,0.13))
		draw_arc(pk.pos,46,0,TAU,55,Color("ce8355"),2,true)
		_pack_texture(pk.pos,72,93)
		draw_arc(pk.pos,49+5*sin(anim*3.0),0,TAU,55,Color(1.0,0.65,0.22,0.55),2.3,true)
	for pk in game.packs:
		draw_arc(pk.pos,53,0,TAU,48,Color("ff7956"),3,true)
		_pack_texture(pk.pos,67,86)
	for tome in game.spells:
		draw_circle(tome.pos,45,Color(0.94,0.42,0.12,0.2))
		_diamond(tome.pos,22,Color("fc7138"))
		_diamond(tome.pos,17,Color("722831"))
		for j in tome.pulse: _diamond(tome.pos+Vector2(-13.0+j*13.0,-29),4,GOLD)
	_world_fx()
	if game.status=="going" and not game.paused and aimable():
		var p:=_world(mouse)
		if game.opener>0:
			var c:=GOLD if game.can_plant(p) else Color("f27d82")
			draw_circle(p,92,Color(c,0.13))
			draw_arc(p,92,0,TAU,39,c,2.2,true)
			_pack_texture(p,68,88)
		else:
			var r:float=game.cursor_range()
			draw_circle(p,r,Color(0.96,0.48,0.21,0.093))
			draw_arc(p,r,0,TAU,47,Color("eca66d"),2.5,true)
			draw_circle(p,3.8,GOLD)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func _mini_pos(p:Vector2)->Vector2:
	return MINI.position+(p-M.FIELD.position)/M.FIELD.size*MINI.size

func _navigation()->void:
	draw_rect(Rect2(18,527,171,178),Color("1f1822"))
	draw_rect(Rect2(18,527,171,178),LINE,false,1.0)
	_btn(Z_OUT,"−")
	_btn(Z_IN,"+")
	_btn(HOME,"Centro")
	_text("MAPA   %d %%" % roundi(zoom_world*100),MINI.position+Vector2(0,-8),10,MUTED)
	draw_rect(MINI,Color("351e31"))
	draw_rect(MINI,LINE,false,1.2)
	for e in game.enemies:
		draw_circle(_mini_pos(e.pos),3.7 if e.boss else 1.65,Color("ff7c68"))
	for u in game.troops:draw_circle(_mini_pos(u.pos),2.1,BLUE)
	_diamond(_mini_pos(Vector2.ZERO),5.0,GOLD)
	var p:=_world(Vector2.ZERO).clamp(M.FIELD.position,M.FIELD.end)
	var en:=_world(MAP.end).clamp(M.FIELD.position,M.FIELD.end)
	draw_rect(Rect2(_mini_pos(p),_mini_pos(en)-_mini_pos(p)),Color("d6aeb6"),false,1)

func _booster(r:Rect2,tier:int,caption:String,subtitle:String)->void:
	var have:int=game.stock[str(tier)]
	var can:bool = game.coin>=M.PACKS[tier] and tier<=game.tier
	draw_rect(r,Color("362331") if game.opener!=tier else Color("5e312e"))
	draw_rect(r,GOLD if game.opener==tier else LINE,false,1.3)
	_pack_texture(r.position+Vector2(32,45),65,84)
	if tier==2:draw_circle(r.position+Vector2(32,45),25,Color(0.79,0.42,0.95,0.11))
	_text(caption,r.position+Vector2(62,23),19,FG,195)
	_text(subtitle,r.position+Vector2(62,44),13,MUTED,195)
	var cost: String = "  %d moneda%s" % [M.PACKS[tier],"s" if M.PACKS[tier]!=1 else ""]
	_text("Comprar"+cost if tier<=game.tier else "Derrota al Guardián",r.position+Vector2(62,71),15,GOLD if can else MUTED,195)
	if have>0:
		draw_rect(Rect2(r.position+Vector2(8,67),Vector2(51,21)),Color("2d1f29"))
		_label("Abrir ×%d"%have,Rect2(r.position+Vector2(8,67),Vector2(51,21)),11,BLUE)

func _sidebar()->void:
	draw_rect(SIDE,PANEL)
	draw_line(Vector2(974,0),Vector2(974,720),BOUNDS,2.0)
	_text("LA ÚLTIMA PUERTA",Vector2(994,28),12,GOLD)
	_btn(MUTE,"♫" if not mute else "×")
	_text("Umbral sin fin",Vector2(992,64),30)
	_text("Mapa abierto  •  prototipo",Vector2(995,89),14,MUTED)
	draw_line(Vector2(994,108),Vector2(1259,108),LINE)
	_text("MONEDAS",Vector2(997,136),12,GOLD)
	_text("MAESTRÍA",Vector2(1140,136),12,VIOLET)
	_text(str(game.coin),Vector2(997,171),31,GOLD)
	_text(str(game.mastery),Vector2(1140,171),31,VIOLET)
	draw_rect(Rect2(993,188,268,37),Color("2e202a"))
	_text("Puerta     %d / %d" % [ceili(game.hp),roundi(game.hp_max)],Vector2(1002,206),14)
	draw_rect(Rect2(1002,212,248,5),Color("543040"))
	draw_rect(Rect2(1002,212,248*game.hp/game.hp_max,5),Color("f38061"))
	_text("FORJA   ·   Compra sobres",Vector2(995,241),12,MUTED)
	_booster(PACK_1,1,"Sobre de ceniza","3 bestias de guardia")
	_booster(PACK_2,2,"Sobre del Abismo","2 bestias + Tomo de Brasa")
	var vow: Array = M.VOWS[game.claimed] if game.claimed<M.VOWS.size() else []
	_text("ENCARGOS         RÉCORD  %ss" % roundi(game.best),Vector2(995,478),12,MUTED)
	_text(String(vow[0]) if vow.size() else "Todos cumplidos",Vector2(995,506),19)
	if vow.size():
		var progress := mini(int(vow[1]),game.kills_total+game.kills) if game.status=="going" else mini(int(vow[1]),game.kills_total)
		_text("%d/%d bajas  ·  renta +%d" % [progress,vow[1],game.claimed],Vector2(995,535),14,BLUE)
	draw_line(Vector2(994,552),Vector2(1259,552),LINE)
	if game.status=="going":
		_label("Bestias %d/%d  ·  %d reservadas" % [game.troops.size(),M.MAX_ALLIES,game.pending_slots()],TREE,15,BLUE)
		_btn(START,"Cerrar y cobrar" if game.boss_down else "Pausa  ·  Esc")
	else:
		_btn(TREE,"Árbol de Maestría  ·  T")
		_btn(START,"Otra defensa" if game.attempts else "Defender la Puerta",true)

func _edge_signals()->void:
	if game.status!="going":return
	var safe:=Rect2(45,115,888,391)
	var marked: Array=[]
	for e in game.enemies:
		var p:=_pos(e.pos)
		if MAP.grow(-5.0).has_point(p):
			continue
		var m:=p.clamp(safe.position,safe.end)
		if not e.boss and marked.any(func(at): return m.distance_to(at)<39.0):
			continue
		if marked.size()>=10 and not e.boss:
			continue
		marked.append(m)
		var d:=m.direction_to(p)
		var r:=12.5 if e.boss else 7.5
		var side:=Vector2(-d.y,d.x)
		draw_colored_polygon(PackedVector2Array([m+d*r,m-d*r*0.7+side*r*0.7,m-d*r*0.7-side*r*0.7]),Color("ff7c68") if e.boss else Color("b07b85"))

func _hud()->void:
	_edge_signals()
	draw_rect(Rect2(17,17,326,77),Color("1f1822"))
	draw_rect(Rect2(17,17,326,77),LINE,false,1)
	var cap:="DEFENDER LA PUERTA" if game.status=="idle" else "BAJAS   %d         DURACIÓN   %ds" % [game.kills,int(game.time)]
	_text(cap,Vector2(31,42),16,GOLD,300)
	var note_line:="Garra: mueve el ratón sobre los invasores."
	if not game.dropped.is_empty():
		note_line="Haz clic sobre un sello para romperlo."
	elif game.opener:
		note_line="Clic en el suelo: colocar. Derecho: cancelar."
	elif game.status=="going" and game.boss_started and not game.boss_down:
		note_line="¡Hay un Guardián en camino!"
	elif game.status=="going" and game.boss_down:
		note_line="¡Abismo abierto! Sigue o cierra para cobrar."
	_text(note_line,Vector2(31,71),14,MUTED,298)
	if msg_time>0.0:
		draw_rect(Rect2(215,649,745,50),Color("2e242c"))
		_label(msg,Rect2(215,649,745,50),18,GOLD)
	if reveal_time>0.0 and reveal.size():
		var elapsed:=REVEAL_DURATION-reveal_time
		for i in reveal.size():
			var card:Dictionary=reveal[i]
			var key:String=card.unit
			var d:Array=M.UNITS[key]
			if elapsed<i*0.15:continue
			var p:=clampf((elapsed-i*0.15)/0.28,0.0,1.0)
			var lb:=Rect2(411+i*181,19+pow(1.0-p,2.0)*46,171,122)
			var c:=GOLD if card.foil else Color(d[2])
			draw_rect(Rect2(lb.position+Vector2(3,5),lb.size),Color(0,0,0,0.43))
			draw_rect(lb,Color("302333").lerp(c,0.106))
			draw_rect(lb,c,false,2.0 if card.foil else 1.4)
			draw_rect(lb.grow(-5),Color(c,0.29),false,1)
			draw_circle(lb.position+Vector2(86,45),35,Color(c,0.10))
			_portrait(key,Rect2(lb.position+Vector2(17,8),Vector2(137,69)),Color.WHITE)
			_label(String(d[0]),Rect2(lb.position+Vector2(7,74),Vector2(157,27)),17,FG)
			_label("LUSTRE" if card.foil else ("HECHIZO" if key=="tomo" else "INVOCADA"),Rect2(lb.position+Vector2(5,99),Vector2(161,16)),11,c)
			if p<1.0:
				draw_rect(lb,Color(c,(1.0-p)*0.46))
	if game.status=="idle":
		_text("Rueda: zoom   ·   WASD: mover cámara",Vector2(37,513),13,MUTED)
	if game.save_error:
		_text("Sin guardado",Vector2(247,92),13,Color("ff948c"))
	_navigation()
	if _augment_ready():
		_text("ELIGE UN DON PARA ESTE INTENTO",Vector2(218,591),12,GOLD)
		for i in M.RUN_AUGMENTS.size():
			var d:Array=M.RUN_AUGMENTS[M.RUN_AUGMENTS.keys()[i]]
			_btn(_augment_rect(i),d[0])

func _tree()->void:
	draw_rect(Rect2(0,0,1280,720),Color(0.067,0.043,0.078,0.94))
	draw_rect(Rect2(152,106,980,473),Color("271b28"))
	draw_rect(Rect2(152,106,980,473),LINE,false,2)
	_text("Árbol de Maestría",Vector2(179,151),34)
	_text("%d maestría" % game.mastery,Vector2(680,150),21,VIOLET)
	_btn(Rect2(936,122,135,40),"Volver  ·  Esc")
	for i in 3:
		_btn(Rect2(180+i*163,168,155,39),["Defensa","Bestias","Álbum"][i],study_tab==i)
	if study_tab==2:
		_btn(_album_toggle(),"Siguiente →" if album_page==0 else "← Anterior")
		for i in mini(6,M.UNITS.size()-album_page*6):
			var key:String=M.UNITS.keys()[i+album_page*6]
			var d:Array=M.UNITS[key]
			var r:=_study_rect(i)
			var n:=int(game.col.get(key,0))
			_btn(r,"",false,n>0)
			_portrait(key,Rect2(r.position+Vector2(191,14),Vector2(92,112)),Color.WHITE if n>0 else Color(0.13,0.11,0.16,0.62))
			_text(d[0] if n>0 else "Por descubrir",r.position+Vector2(17,46),24,FG,163)
			_text(String(d[1]) if n>0 else "Abre más sobres",r.position+Vector2(17,79),14,MUTED,171)
			_text("%d cartas abiertas"%n if n else "Paquete de nivel %d"%d[7],r.position+Vector2(17,116),16,Color(d[2]),r.size.x-34)
	else:
		var ids:=_study_keys()
		for i in ids.size():
			var key: String=ids[i]
			var d:Array=M.STUDIES[key]
			var r:=_study_rect(i)
			var price:int=game.cost_of(key)
			var req:String=d[3]
			var eligible:bool=(req=="" or game.rank(req)>0) and price>0
			var text:="Mejorar: %d maestría"%price if eligible else ("Completo" if price==0 else "Pide: %s"%M.STUDIES[req][0])
			_btn(r,"",false,eligible)
			_text(d[0],r.position+Vector2(17,40),25,FG,r.size.x-34)
			_text(d[1],r.position+Vector2(17,71),15,MUTED,r.size.x-34)
			_text(text,r.position+Vector2(17,111),16,GOLD if eligible and game.mastery>=price else MUTED,r.size.x-34)
			_text("%d / %d" % [game.rank(key),d[2].size()],r.position+Vector2(219,111),14,VIOLET)
	if msg_time>0.0:
		_label(msg,Rect2(179,597,922,48),18,GOLD)

func _cast_pause()->void:
	draw_rect(MAP,Color(0.07,0.03,0.07,0.81))
	_label("Pausa",Rect2(0,198,974,80),44)
	_btn(Rect2(316,326,342,59),"Continuar",true)
	_btn(Rect2(316,394,342,50),"Cerrar este intento")

func _result()->void:
	var panel:=Rect2(216,188,562,345)
	draw_rect(panel,Color("211623"))
	draw_rect(panel,BOUNDS,false,2.2)
	_label("La Puerta cae" if game.hp==0 else "El intento termina",Rect2(216,209,562,71),41,GOLD)
	_label("%ss  •  %d bajas enemigas  •  %d bestias caídas"%[int(game.time),game.kills,game.units_fallen],Rect2(216,279,562,48),23)
	_label("+%d monedas     +%d maestría" % [game.coins_earned,game.mastery_earned],Rect2(216,333,562,59),23,VIOLET)
	_label("Compra un sobre, sube Garra o Anillo y vuelve.",Rect2(216,416,562,59),17,MUTED)
	_label("El árbol y la forja están a la derecha.",Rect2(216,464,562,41),15,MUTED)

func _draw()->void:
	if game==null:return
	_playfield()
	_sidebar()
	_hud()
	if game.status=="result": _result()
	if game.status=="going" and game.paused: _cast_pause()
	if game.tree_open: _tree()
