extends SceneTree
const M = preload("res://defense.gd")
var bad:=0
var checks:=0

func _init()->void:
	call_deferred("_run")

func check(yes:bool,what:String)->void:
	checks+=1
	if not yes:
		bad+=1
		push_error(what)

func aim(g) -> Vector2:
	var optimal:=Vector2.INF
	var best:=-1.0
	for e in g.enemies:
		var sc:= 0.0
		for e2 in g.enemies:
			if e2.pos.distance_squared_to(e.pos)<g.cursor_range()*g.cursor_range():
				sc+=1.0
		sc+=1.0-e.pos.length()/1100.0
		if e.boss:
			sc+=1.6
		if sc>best:
			best=sc
			optimal=e.pos
	return optimal

func bot(g, seconds:int, play:bool, target_mode:String="centre") -> void:
	for i in seconds*30:
		if g.status!="going": break
		if not g.upgrade_chosen and g.time>=18.0:
			g.pick_upgrade("garra" if play else "reparar")
		if play and target_mode=="centre" and g.troops.size()+g.packs.size()*3<12 and g.coin>=8:
			if g.stock["1"]==0: g.buy(1)
			if g.open_choose(1):
				for p in [Vector2(160,0),Vector2(-160,0),Vector2(0,164),Vector2(0,-164)]:
					if g.can_plant(p):
						g.plant(p)
						g.break_pack_at(p)
						break
		g.step(aim(g) if play else Vector2.INF)
		g.events.clear()
		if g.boss_down:
			break

func _run()->void:
	var path:="user://test_umbral_%d.json"%Time.get_ticks_usec()
	var g=M.new(path,99)
	check(g.stock["1"]==1 and g.coin==0 and g.mastery==0,"Primer equipo gratis, no saldo ficticio")
	check(not g.buy(1) and not g.learn("garra") and not g.open_choose(1),"Precio, estudio entre intentos y colocación")
	check(g.begin() and not g.begin(),"No duplicar intento")
	check(g.dropped.size()==1,"Sobre inicial aparece desde el primer fotograma")
	check(not g.break_pack_at(Vector2(-450,200)) and g.dropped.size()==1,"El paquete no se abre desde fuera")
	check(g.break_pack_at(g.dropped[0].pos) and g.packs.size()==1,"Abrir un sello real en el campo")
	check(g.stock["1"]==0 and g.col.size()==3,"Un solo sobre, tres cartas distintas")
	for i in 26: g.step()
	check(g.troops.size()==3 and g.packs.is_empty(),"Tres invocaciones activas")
	check(M.new(path).col==g.col,"Álbum tras reiniciar")
	check(g.hp==g.hp_max,"Integridad de Puerta antes de enemigos")
	g.enemies.clear()
	g._spawn()
	var roaming: Dictionary=g.troops.filter(func(u): return u.unit=="alacran")[0]
	roaming.pos=roaming.home
	g.enemies[0].pos=roaming.home+Vector2(0,200)
	for i in 8:g.step()
	print("Alacrán persigue ", roaming.pos.distance_to(roaming.home), " px")
	check(roaming.pos.distance_to(roaming.home)>10.0, "Alacrán persigue y no es una torreta")
	g.enemies.clear()
	bot(g,100,false)
	check(g.status=="result" and g.time<110.0,"Un intento inicial acaba sin movimiento de ratón")
	check(g.mastery>=2,"Incluso derrota: Maestría para una mejora")
	check(g.coin>=8,"Incluso derrota: moneda para un sobre")
	check(g.kills>0,"Las invocaciones defienden de forma autónoma")
	check(g.best>=g.time and g.attempts==1,"Récord e intento en guardado")
	print("Inicio sin ratón, abre regalo: %.1fs, %d bajas, %d monedas, %d maestría"%[g.time,g.kills,g.coin,g.mastery])
	var base:float=g.damage_per_pulse()
	check(g.learn("garra") and g.damage_per_pulse()>base,"Daño real comprado en árbol")
	check(M.new(path).rank("garra")==1,"Garra persistente")
	check(g.buy(1) and g.stock["1"]>0,"Compra siguiente")
	g.begin()
	check(g.open_choose(1) and not g.can_plant(Vector2.ZERO),"Colocar lejos de la Puerta")
	check(not g.can_plant(Vector2(1600,0)), "Limitar el mapa")
	check(g.plant(Vector2(120,-100)) and g.dropped.size()==1 and not g.open_choose(1),"Reserva un sobre concreto")
	check(g.break_pack_at(Vector2(120,-100)),"Abrir segundo intento")
	for i in 541:g.step(Vector2.INF)
	check(not g.paused and not g.upgrade_chosen and g.pick_upgrade("reparar"),"Don temporal sin detener combate")
	check(not g.pick_upgrade("reparar"),"Don no acumulable")
	g._end()
	var fresh=M.new("",71)
	fresh.stock["1"]=0
	fresh.begin()
	bot(fresh,75,false)
	print("Saldo de derrota sin abrir nada: %.1fs, %d bajas, %d monedas, %d maestría"%[fresh.time,fresh.kills,fresh.coin,fresh.mastery])
	check(fresh.coin>=8 and fresh.mastery>=2,"Recuperación sin saber abrir el sobre")
	fresh.begin()
	for i in 1170:
		if fresh.time>=18.0 and not fresh.upgrade_chosen:
			fresh.pick_upgrade("reparar")
		fresh.hp=maxf(fresh.hp,40.0)
		fresh.step()
		fresh.events.clear()
	var boss:Dictionary={}
	for e in fresh.enemies:
		if e.boss: boss=e
	check(not boss.is_empty(),"Guardián real después de 38s")
	fresh._hurt(boss,1000.0)
	check(fresh.boss_down and fresh.tier==2 and fresh.buy(2),"Cae Guardián, desbloquea y se puede comprar nivel II")
	check(fresh.open_choose(2) and fresh.plant(Vector2(255,60)) and fresh.break_pack_at(Vector2(255,60)),"Nivel II dentro del mapa")
	check(fresh.col.has("manta") or fresh.col.has("horno") or fresh.col.has("trueno"),"Invocación de bestias del nuevo nivel")
	check(fresh.col.has("tomo"),"El sobre II incluye un Tomo y no una tercera plaza")
	fresh.enemies.clear()
	fresh._spawn()
	fresh.enemies[0].pos=Vector2(256,61)
	var foe: Dictionary=fresh.enemies[0]
	var life: float=foe.hp
	for i in 25:
		fresh._placements(M.STEP)
		fresh._tomes(M.STEP)
	check(fresh.troops.size()==2 and fresh.spells.size()==1 and foe.hp < life, "El Tomo hace daño real sin usar una plaza")
	var one:Dictionary=fresh.troops[0]
	fresh.enemies.clear()
	var guardian:=({"pos":one.pos+Vector2(48,0),"hp":1000.0,"max":1000.0,"spd":0.0,"boss":true,"armored":false,"ranged":false,"attack":0.0,"slow":0.0,"burn":0.0,"flash":0.0,"vel":Vector2.ZERO})
	fresh.enemies.append(guardian)
	var before:float=one.hp
	fresh.step()
	check(one.hp < before,"Guardián puede herir a una bestia desplegada cerca")
	# Verifica que la progresión gana al primer Guardián con reglas normales.
	var achieved:=0
	var minutes:=0.0
	for seed in [11,21,31,41,51]:
		var practice=M.new("",seed)
		for trial in 4:
			for lesson in ["garra","anillo","umbral","pulsar","garra"]:
				practice.learn(lesson)
			if practice.stock["1"]==0:
				practice.buy(1)
			practice.begin()
			var pack_point:=Vector2(185,65)
			if practice.dropped.size()==0 and practice.open_choose(1):
				practice.plant(pack_point)
			practice.break_pack_at(pack_point)
			bot(practice,115,true)
			minutes+=practice.time
			if practice.boss_down:
				achieved+=1
				break
			if practice.status=="going":
				practice._end()
	print("Guardián legítimo antes del quinto intento: %d / 5 semillas con bot apuntando y comprando (%.1fs juego simulado)"%[achieved,minutes])
	check(achieved>=3,"El Guardián es alcanzable sin alterar estadísticas")
	# Mismo scene + entradas que usa el usuario.
	Engine.set_meta("remake_ephemeral",true)
	var node=load("res://main.tscn").instantiate()
	root.add_child(node)
	await process_frame
	node.click(Vector2(1115,674))
	check(node.game.status=="going","Comenzar desde interfaz")
	node.click(node._pos(Vector2(185,65)))
	await process_frame
	check(node.game.packs.size()+node.game.troops.size()>=1,"Abrir paquete visible desde interfaz")
	var camera_before:Vector2=node.camera
	node.zoom_by(0.52,node.CENTER)
	check(node.zoom_world < 0.4 and node.camera.distance_to(camera_before)<1.0,"Zoom para toda la arena")
	node.click(Vector2(1120,668))
	check(node.game.paused,"Pausar por botón")
	node.click(Vector2(486,420))
	check(node.game.status=="result","Resultado al retirarse")
	node.click(Vector2(1120,615))
	check(node.game.tree_open,"Árbol accesible desde resultado")
	node.click(Vector2(568,187))
	check(node.study_tab==2,"Álbum accesible desde el árbol")
	node.click(Vector2(1001,188))
	check(node.album_page==1,"Página de Tomo accesible")
	node.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	Engine.remove_meta("remake_ephemeral")
	print("FIN_UMBRAL pruebas=%d fallos=%d"%[checks,bad])
	quit(1 if bad else 0)
