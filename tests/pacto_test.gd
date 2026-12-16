extends SceneTree
## godot --headless --path . --script res://tests/pacto_test.gd
const Pact = preload("res://scripts/pacto_model.gd")
var failures := 0
var checks := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func click(target, p: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.position = p
	target._input(ev)

func _run() -> void:
	var path := "user://pacto_test_%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(path)
	var file := path + "prueba.json"
	var p = Pact.new(file, 77)
	check(not p.start() and not p.choose("ojo"), "No iniciar con un equipo incompleto")
	check(p.open_pack() and not p.open_pack(), "No abrir dos veces")
	check(p.copies.size() == 3 and p.packs == 0, "Tres cartas distintas sin gastar recursos de campaña")
	p.collect()
	var keys: Array = p.copies.keys()
	check(p.choose(keys[0]) and p.choose(keys[1]) and not p.choose(keys[2]), "Solo dos puestos")
	check(not p.choose("inexistente"), "Nada ajeno al álbum")
	var q = Pact.new(file)
	check(q.copies == p.copies and q.team == p.team and q.stage == "roster", "Recuperar cartas y puestos")
	check(q.choose(keys[0]) and q.choose(keys[2]) and q.team[1] == keys[2], "Cambiar la pareja")
	check(q.start(), "Nueva defensa")
	q.fight.door_hp = 0.0
	q.step()
	for i in 200:
		q.step()
	check(q.stage == "result" and q.runs == 1 and q.packs == 1 and not q.won, "Derrota: exactamente un sobre")
	q = Pact.new(file, 6)
	check(q.stage == "pack" and q.packs == 1 and q.open_pack(), "Recuperar un premio pendiente")
	check(q.copies.size() >= 4, "Al menos un descubrimiento mientras falten cartas")
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string("no es un álbum")
	f.close()
	q = Pact.new(file)
	check(q.save_error and q.open_pack() and FileAccess.get_file_as_string(file) == "no es un álbum","No sobrescribir un álbum dañado")
	DirAccess.remove_absolute(file)

	var wins := 0
	var losses := 0
	for a in Pact.CARDS:
		for b in Pact.CARDS:
			if a == b:
				continue
			var model = Pact.new("",99)
			model.team = [a,b]
			model.copies = {a:1,b:1}
			model.packs = 0
			model.stage = "roster"
			model.start()
			for i in 5400:
				model.step()
				model.fight.events.clear()
				if model.stage == "result":
					break
			check(model.stage == "result" and model.runs == 1, "%s + %s: termina automáticamente" % [a,b])
			if model.won:
				wins += 1
				check(model.max_seal() == 2 and model.packs == 2, "Victoria: dos sobres y sello II")
			else:
				losses += 1
	print("Sello I, semilla 99, todas las parejas ordenadas: %d victorias y %d derrotas" % [wins,losses])
	check(wins > 0 and losses > 0, "Existe una diferencia entre parejas o puestos")
	var ranked = Pact.new("",5)
	ranked.copies = {"sapo":2, "manta":4}
	ranked.team = ["sapo","manta"]
	ranked.packs = 0
	ranked.stage = "roster"
	ranked.seal = 2
	check(not ranked.start(), "Sello bloqueado")
	ranked.seal = 1
	ranked.start()
	check(ranked.level("manta")==3 and ranked.fight.creatures[2].max_hp > ranked.fight.B.manta.hp, "El nivel aumenta la vida real")
	check(is_equal_approx(ranked.fight._stats("manta").swoop_cd,4.9), "Pareja activa")
	var fire = Pact.new("",81)
	fire.copies = {"ojo":1, "horno":1}
	fire.team = ["ojo","horno"]
	fire.stage = "roster"
	fire.packs = 0
	fire.start()
	for n in 2:
		fire.fight._spawn_enemy("campesino",2)
		fire.fight.enemies[n].x = 682 + 60*n
		fire.fight.enemies[n].burn_t = 3.0
	fire.fight._ai_ojo(fire.fight.creatures[1])
	check(fire.fight.events.any(func(e): return e.t=="ojo_chain"), "Cadena ígnea entre flancos opuestos")
	# Mismo acceso que usa el jugador, sin escribir en su perfil.
	Engine.set_meta("perfiles_root",path)
	var host = load("res://scenes/main.tscn").instantiate()
	root.add_child(host)
	await process_frame
	click(host,Vector2(640,419))
	await process_frame
	check(host.menu.panel == "main","Crear el perfil y entrar al menú")
	var original = host.sim
	host.save_run()
	var snapshot := FileAccess.get_file_as_string(host._pfile("partida.txt"))
	var meta := FileAccess.get_file_as_string(host._pfile("meta.json"))
	click(host,Vector2(1045,469))
	await process_frame
	var mode = host.get_child(-1)
	if not mode.has_method("_card_rect"):
		push_error("No se abrió Pacto de ceniza desde el menú")
		quit(1)
		return
	check(not host.is_processing_input() and mode.pact.stage == "pack", "El menú cede el ratón al modo")
	mode.pact.rng.seed = 49
	click(mode,Vector2(640,618))
	await process_frame
	for i in 7:
		mode._process(0.1)
	click(mode,Vector2(640,618))
	await process_frame
	check(mode.pact.stage=="roster", "Pasar de revelación al equipo")
	for k in mode.pact.copies.keys().slice(0,2):
		click(mode,mode._card_rect(Pact.CARDS.keys().find(k)).get_center())
	click(mode,Vector2(988,628))
	await process_frame
	check(mode.pact.stage=="battle" and mode.sim.creatures.size()==3, "Tizón y dos bestias")
	click(mode,Vector2(1002,42))
	check(mode.speed==3 and mode.sim.brasa_cd<=0.0,"El HUD no activa Brasa")
	click(mode,Vector2(800,350))
	click(mode,Vector2(800,400),MOUSE_BUTTON_RIGHT)
	check(mode.sim.brasa_cd>0.0 and mode.pact.focus==Vector2(800,400), "Brasa y prioridad de Rayo")
	click(mode,Vector2(1175,45))
	var before: float = mode.pact.elapsed
	mode._process(0.1)
	check(mode.paused and mode.pact.elapsed == before, "Pausa")
	click(mode,Vector2(640,369))
	for i in 750:
		mode._process(0.1)
		if i % 23 == 0:
			await process_frame
		if mode.pact.stage=="result":
			break
	check(mode.pact.stage=="result","Resultado desde la interfaz")
	await process_frame
	mode.since = 1.0
	click(mode,Vector2(640,630))
	check(mode.pact.stage=="pack" and mode.pact.packs>0,"Cobrar y repetir")
	click(mode,Vector2(100,50))
	await process_frame
	await process_frame
	check(host.is_processing_input() and host.sim==original and host.menu.open,"Regreso sin perder la campaña")
	check(FileAccess.get_file_as_string(host._pfile("partida.txt"))==snapshot and FileAccess.get_file_as_string(host._pfile("meta.json"))==meta, "Partida y árbol intactos")
	check(FileAccess.file_exists(host._pfile("pacto.json")), "Archivo separado")
	check(host.create_character("Otro") and not FileAccess.file_exists(host._pfile("pacto.json")), "Álbum por personaje")
	for item in host.perfiles.list.duplicate():
		host.perfiles.remove(item.id)
	host.queue_free()
	await process_frame
	Engine.remove_meta("perfiles_root")
	for filename in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + filename)
	DirAccess.remove_absolute(path + "personajes")
	DirAccess.remove_absolute(path)
	print("FIN_PACTO pruebas=%d fallos=%d" % [checks,failures])
	quit(1 if failures else 0)
