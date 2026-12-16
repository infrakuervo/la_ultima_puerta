extends "res://scripts/main.gd"
## Vista aislada que reaprovecha arena, animaciones, sonidos y efectos de la campaña.
## El nodo padre se queda en el menú, sin cambiar su Sim, tutorial, perfiles ni progreso.
const Pact = preload("res://scripts/pacto_model.gd")
const GOLD := Color("ffc279")
const IVORY := Color("fff3db")
const MUTED := Color("c4b5ad")
const COAL := Color("170f18")
const TEAL := Color("75e4c4")
const PALE := Color("c6daf9")
const HOME := Rect2(36, 27, 128, 45)
const NEXT := Rect2(465, 594, 350, 68)
const SEAL := Rect2(500, 177, 280, 365)
const START := Rect2(862, 590, 362, 70)
const SPEED := Rect2(993, 22, 111, 46)
const PAUSE := Rect2(1117, 22, 128, 46)
const RESUME := Rect2(470, 340, 340, 62)
const ABANDON := Rect2(470, 419, 340, 54)

var pact
var paused := false
var since := 0.0
var warning := 0.0
var shown_cards := 0

func _ready() -> void:
	var host = get_parent()
	pact = Pact.new(host._pfile("pacto.json"))
	font = host.font
	juice.shake_scale = host.juice.shake_scale
	speed = 2
	menu.open = false
	fx_layer = FxLayer.new()
	fx_layer.main = self
	add_child(fx_layer)
	host.set_process_input(false)

func _play(cue: String, gap: float = 0.0) -> void:
	get_parent()._play(cue, gap)

func _close() -> void:
	get_parent().call_deferred("set_process_input", true)
	get_viewport().set_input_as_handled()
	queue_free()

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	mouse_pos = get_global_mouse_position()
	if not paused:
		clock += delta
		since += delta
		warning = maxf(0.0, warning - delta)
		if pact.stage == "reveal" and shown_cards < 3 and since >= 0.16 * shown_cards:
			_play("buy" if shown_cards < 2 else "level")
			shown_cards += 1
		if pact.stage == "battle":
			_sim_dt = 0.0
			if juice.hitstop <= 0.0:
				accum += delta * speed
				while accum >= Sim.TICK and pact.stage == "battle":
					pact.step()
					accum -= Sim.TICK
					_sim_dt += Sim.TICK
			_handle_events()
			_update_fx(delta)
			_update_fx_loops()
			if pact.stage == "result":
				since = 0.0
		else:
			demon_anim.update(delta)
			juice.update(delta)
	fx_layer.visible = pact.stage == "battle" and not paused
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE:
			if pact.stage == "battle":
				paused = not paused
			else:
				_close()
		elif ev.keycode == KEY_F and pact.stage == "battle" and not paused:
			speed = speed % 3 + 1
		elif ev.keycode in [KEY_SPACE, KEY_ENTER]:
			if pact.stage == "battle":
				paused = not paused
			else:
				_click(START.get_center() if pact.stage == "roster" else NEXT.get_center())
		return
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_click(ev.position)
		elif ev.button_index == MOUSE_BUTTON_RIGHT and not paused and pact.stage == "battle" and _in_arena(ev.position):
			pact.focus = ev.position
			_play("click")

func _click(p: Vector2) -> void:
	if pact.stage != "battle" and HOME.has_point(p):
		_close()
		return
	match pact.stage:
		"pack":
			if (SEAL.has_point(p) or NEXT.has_point(p)) and pact.open_pack():
				since = 0.0
				shown_cards = 0
				_play("mutate")
				juice.burst(SEAL.get_center(), 42, GOLD, 380, 0.67, 3.2)
		"reveal":
			if NEXT.has_point(p) and since >= 0.55:
				pact.collect()
				_play("click")
				since = 0.0
		"roster":
			for i in Pact.CARDS.size():
				if _card_rect(i).grow_individual(0,7,0,0).has_point(p):
					var k: String = Pact.CARDS.keys()[i]
					if pact.choose(k):
						_play("click")
						warning = 0.0
					elif pact.copies.has(k):
						warning = 2.4
					return
			for i in pact.max_seal():
				if _seal_rect(i).has_point(p):
					pact.seal = i + 1
					_play("click")
					return
			if START.has_point(p) and pact.start():
				sim = pact.fight
				fx.clear()
				warns.clear()
				fx_layer.items.clear()
				fx_layer.clear_loops()
				poses.reset()
				demon_anim = Anim.new("demonio")
				juice = Juice.new()
				juice.shake_scale = get_parent().juice.shake_scale
				toasts.clear()
				paused = false
				accum = 0.0
				since = 0.0
		"battle":
			if paused:
				if RESUME.has_point(p):
					paused = false
				elif ABANDON.has_point(p):
					_close()
			elif PAUSE.has_point(p):
				paused = true
			elif SPEED.has_point(p):
				speed = speed % 3 + 1
			elif _in_arena(p):
				sim.cast_brasa(p)
		"result":
			if NEXT.has_point(p) and since >= 0.35:
				pact.claim()
				sim = null
				_play("click")
				since = 0.0

func _over_button(_point: Vector2) -> bool:
	return paused

func _card_rect(i: int) -> Rect2:
	return Rect2(49 + 199 * i, 166, 187, 300)

func _seal_rect(i: int) -> Rect2:
	return Rect2(56 + 108 * i, 609, 96, 48)

func _draw() -> void:
	if pact == null:
		return
	if pact.stage == "battle":
		_battle()
		return
	draw_rect(Rect2(0,0,1280,720), COAL)
	var bg: Texture2D = Art.background()
	if bg:
		draw_texture_rect(bg, Rect2(0,0,1280,720), false, Color(0.39,0.28,0.32))
	draw_rect(Rect2(0,0,1280,720), Color(0.04,0.01,0.06,0.5))
	juice.draw_back(self)
	_button(HOME, "Menú")
	_center("%d / 6 BESTIAS" % pact.copies.size(), 54, 15, GOLD, 1052, 185)
	match pact.stage:
		"pack":
			_pack()
		"reveal":
			_reveal()
		"roster":
			_roster()
		"result":
			_result()
	if pact.save_error:
		_center("No se pudo guardar el álbum. El progreso solo durará esta sesión.", 703, 16, Color("ffa18a"))

func _center(s: String, y: float, sz: int, color: Color, x: float = 0, w: float = 1280) -> void:
	while sz > 11 and font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w - 4.0:
		sz -= 1
	_txt(s, Vector2(x, y), sz, color, HORIZONTAL_ALIGNMENT_CENTER, w)

func _title(s: String, sub: String) -> void:
	_center("L A   Ú L T I M A   P U E R T A", 43, 14, GOLD)
	_center(s, 99, 44, IVORY)
	_center(sub, 133, 18, MUTED)

func _button(r: Rect2, s: String, primary: bool = false, enabled: bool = true) -> void:
	var hot := r.has_point(mouse_pos) and enabled
	var fill := Color("a2391d") if primary else Color("33212a")
	if hot:
		fill = fill.lightened(0.14)
	if not enabled:
		fill = Color("251d23")
	draw_rect(r, fill)
	draw_rect(r, GOLD if primary or hot else Color("805041"), false, 2.0 if primary else 1.0)
	if primary and enabled:
		draw_rect(r.grow(-5), Color(1.0,0.72,0.39,0.36), false, 1)
	_center(s, r.get_center().y + (8 if primary else 6), 23 if primary else 17,
		IVORY if enabled else Color("988d8b"), r.position.x + 5, r.size.x - 10)

func _diamond_at(c: Vector2, radius: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c+Vector2.UP*radius,c+Vector2.RIGHT*radius,c+Vector2.DOWN*radius,c+Vector2.LEFT*radius]), tint)

func _pack() -> void:
	_title("Pacto de ceniza", "Tres bestias por sobre. Las cartas repetidas suben de nivel.")
	var r := SEAL
	r.position.y += 4.0 * sin(clock * 2.0)
	var c := r.get_center()
	var hot := SEAL.has_point(mouse_pos) or NEXT.has_point(mouse_pos)
	for i in 12:
		draw_circle(c, 177.0 + 11*i, Color(1.0,0.31,0.08,0.015 if hot else 0.009))
	var tx: Texture2D = Art.tex("sobre_ceniza")
	if tx:
		# La ilustración lleva un margen alfa para su halo. Mantener el área clicable estable.
		var size := Vector2(351,468) * (1.025 if hot else 1.0)
		draw_texture_rect(tx, Rect2(c-size*0.5,size), false, Color(1.14,1.08,1.01) if hot else Color.WHITE)
	else:
		_fallback_pack(r,c,hot)
	_center("1 sobre pendiente" if pact.packs == 1 else "%d sobres pendientes" % pact.packs,563,16,IVORY)
	_button(NEXT, "Romper el sello", true)

func _fallback_pack(r: Rect2, c: Vector2, hot: bool) -> void:
	for side in [-1,1]:
		var a := Rect2(c.x + side*78 - 117, c.y-151,234,302)
		draw_rect(a, Color("29161c"))
		draw_rect(a, Color("925130"),false,2.0)
		draw_rect(a.grow(-9), Color("713d2d"),false,1.0)
	draw_rect(r, Color("4d211e") if hot else Color("391a1c"))
	draw_rect(r,GOLD,false,3)
	draw_rect(r.grow(-9),Color("ab5e34"),false,1)
	for side in [-1,1]:
		for i in 26:
			var x := r.position.x + 16 + 9.9*i
			draw_line(Vector2(x,c.y+side*164),Vector2(x,c.y+side*154),Color("ad6037"),3)
	_diamond_at(c, 133, Color("9f4420"))
	_diamond_at(c, 128, Color("220e18"))
	draw_arc(c, 89.0, 0, TAU, 60, Color("e78e45"),2,true)
	for j in 8:
		_diamond_at(c + Vector2.RIGHT.rotated(j * TAU / 8) * 89, 5, GOLD)
	_portrait("demonio", Rect2(c.x-80,c.y-79,160,157), false)
	_center("S E L L O   D E   L A   F O S A", c.y+148, 13, GOLD, r.position.x, r.size.x)

func _portrait(k: String, r: Rect2, locked: bool) -> void:
	var tx: Texture2D = Art.tex(k)
	if tx == null:
		return
	var ratio := minf(r.size.x / tx.get_width(), r.size.y / tx.get_height())
	var size := tx.get_size() * ratio
	var p := r.get_center() - size*0.5
	if not locked:
		p.y += sin(clock * 2.2 + k.length())*2.0
	draw_texture_rect(tx, Rect2(p,size),false,Color(0.12,0.11,0.16,0.85) if locked else Color.WHITE)

func _card(r: Rect2, k: String, big: bool = false, prev: int = -1) -> void:
	var info: Array = Pact.CARDS[k]
	var lv: int = pact.level(k)
	var locked := lv == 0
	var slot: int = pact.team.find(k)
	var active := slot >= 0 and not big
	var hovered := not locked and not big and r.grow_individual(0,7,0,0).has_point(mouse_pos)
	if hovered or active:
		r.position.y -= 7
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	var tint := Color("6c5960") if locked else Color(info[3])
	draw_rect(Rect2(r.position+Vector2(2,7),r.size),Color(0,0,0,0.4))
	draw_rect(r, Color("16131c").lerp(tint, 0.17 if active or hovered else 0.065))
	draw_rect(r,GOLD if active else tint,false,3.0 if active else 1.6)
	draw_rect(r.grow(-6),Color(tint,0.3),false,1)
	var art := Rect2(x+13,y+47,w-26,h-190)
	for i in 7:
		draw_circle(art.get_center(),art.size.y*(0.24+i*0.046),Color(tint,0.038))
	_portrait(k,art,locked)
	_center(info[2] if not locked else "SIN DESCUBRIR", y+30,14,tint if not locked else MUTED,x,w)
	_center(info[0] if not locked else "¿?",y+h-104,26 if big else 21,IVORY,x,w)
	_center(info[1] if not locked else "Abre más sobres", y+h-78,17 if big else 14,MUTED,x+6,w-12)
	if locked:
		return
	var progress := "MÁX." if lv == Pact.THRESHOLDS.size() else "%d/%d" % [pact.count(k), Pact.THRESHOLDS[lv]]
	_center("Nv. %d  ·  %s  ·  +%d %%" % [lv,progress,roundi((Pact.LEVELS[lv-1]-1.0)*100)], y+h-49, 15,tint,x,w)
	var tag := "Elegir"
	if big:
		tag = "NUEVA" if prev == 0 else "SUBE DE NIVEL" if lv > prev else "NIVEL MÁXIMO" if lv == 5 else "+1 COPIA"
	elif active:
		tag = "I   ·   ARRIBA" if slot == 0 else "II   ·   ABAJO"
	var tag_bg := GOLD if active else tint
	draw_rect(Rect2(x+7,y+h-36,w-14,29),tag_bg if active else Color(tag_bg,0.16))
	_center(tag,y+h-15,15,COAL if active else IVORY,x,w)

func _reveal() -> void:
	_title("El sello se rompe", "El porcentaje indica la mejora de vida y daño de cada bestia.")
	for i in 3:
		if since < i*0.16:
			continue
		var t := minf(1, (since-i*0.16)/0.28)
		var r := Rect2(178+i*314, 164+65.0*(1.0-t)*(1.0-t), 296,381)
		var card: Dictionary = pact.pack[i]
		_card(r, card.key,true, card.prev)
		draw_rect(r, Color(1.0,0.71,0.36,(1.0-t)*0.45))
	juice.draw_front(self,font)
	_button(NEXT,"Siguiente sobre" if pact.packs else "Formar la guardia",true,since>=0.55)

func _roster() -> void:
	_title("Elige dos bestias", "La primera cubre arriba; la segunda, abajo. Tizón defiende el centro.")
	for i in Pact.CARDS.size():
		_card(_card_rect(i),Pact.CARDS.keys()[i])
	var pair: String = pact.bond()
	if warning > 0.0:
		_center("Quita una carta elegida antes de añadir otra.",506,20,GOLD)
	elif pair != "":
		_center(pair,506,20,TEAL)
	elif pact.team.size() == 2:
		_center("Para cambiar la guardia, pulsa una carta elegida y elige su relevo.",506,18,IVORY)
	else:
		_center("Busca parejas: Horno + Ojo, Trueno + Ojo, Sapo + Manta o Alacrán + Sapo.",506,18,IVORY)
	draw_line(Vector2(51,545), Vector2(1229,545),Color("774438"), 1)
	_txt("DIFICULTAD",Vector2(56,590),14,GOLD)
	for i in 3:
		_button(_seal_rect(i),"Sello %d" % (i+1),i+1 == pact.seal,i < pact.max_seal())
	_txt("3 oleadas  ·  El Verdugo",Vector2(416,607),22,IVORY)
	_txt("Gana 2 sobres o conserva 1 si pierdes.",Vector2(416,641),17,MUTED)
	_button(START,"Defender la Puerta" if pact.team.size()==2 else "Guardia  %d / 2" % pact.team.size(),true,pact.team.size()==2)

func _battle() -> void:
	arena_offset = juice.offset()
	draw_set_transform(arena_offset,0.0,Vector2.ONE)
	_draw_arena()
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	if flash_red > 0:
		draw_rect(Rect2(0,0,1280,720), Color(1,0.1,0.05,flash_red*0.35))
	for y in [0,598]:
		draw_rect(Rect2(0,y,1280,90 if y == 0 else 122),Color(0.06,0.035,0.065,0.95))
	_txt("PUERTA    %d / %d" % [ceili(sim.door_hp),int(sim.door_max)],Vector2(40,38),18,IVORY)
	draw_rect(Rect2(40,52,268,12),Color("422330"))
	draw_rect(Rect2(40,52,268*sim.door_hp/sim.door_max,12),Color("e55633"))
	_center("SELLO %d   /   OLEADA %d DE 3" % [pact.seal,mini(3,sim.wave_index+1)],32,15,GOLD)
	_center(sim.current_wave().title,66,26,IVORY)
	_button(SPEED,"×%d  ·  F" % speed)
	_button(PAUSE,"Pausa")
	_txt("BRASA    ·    CLIC",Vector2(45,638),17,GOLD)
	_txt("Lánzala sobre un grupo" if sim.brasa_cd<=0.0 else "Recarga: %.1f s" % sim.brasa_cd,Vector2(45,674),18,IVORY)
	_txt("RAYO    ·    AUTOMÁTICO",Vector2(417,638),17,PALE)
	_txt("Clic derecho: prioriza una zona",Vector2(417,674),18,IVORY)
	if pact.focus != Vector2.INF:
		draw_arc(pact.focus,31,0,TAU,32,PALE,2.5,true)
	_txt("BAJAS    ·    %d" % sim.kills,Vector2(910,638),17,TEAL)
	_txt("Resiste las tres oleadas",Vector2(910,674),18,IVORY)
	if paused:
		draw_rect(Rect2(0,0,1280,720),Color(0.04,0.02,0.05,0.88))
		_center("Pausa",284,45,IVORY)
		_button(RESUME,"Continuar",true)
		_button(ABANDON,"Abandonar sin recompensa")

func _result() -> void:
	_center("S E L L O   %d" % pact.seal,139,17,GOLD)
	_center("La Puerta resiste" if pact.won else "Han cruzado la Puerta",215,48,IVORY)
	_center("%d de 3 oleadas superadas     ·     %d bajas     ·     %d de vida restante" % [sim.wave_index,sim.kills,ceili(sim.door_hp)],267,20,MUTED)
	for i in pact.reward:
		var x := 640+int((i-(pact.reward-1)*0.5)*138)
		_diamond_at(Vector2(x,385),66,GOLD)
		_diamond_at(Vector2(x,385),62,COAL)
		_portrait("demonio",Rect2(x-35,350,70,70),false)
	_center("2 sobres ganados" if pact.won else "1 sobre de resistencia",503,29,GOLD)
	var hint := "Refuerza la guardia y prueba otra pareja."
	if pact.won:
		hint = "Sello %d disponible" % pact.max_seal() if pact.seal < Pact.LAST_SEAL else "Has superado los tres sellos."
	_center(hint,544,19,IVORY)
	_button(NEXT,"Recoger y abrir",true,since>=0.35)
