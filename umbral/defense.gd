extends RefCounted
## Simulación 2D determinista. No depende de cámara, input, árbol de nodos ni de la campaña.
const FIELD := Rect2(-1440,-1040,2880,2080)
const STEP := 1.0/30.0
const MAX_ALLIES := 12
const FIRST_BOSS := 38.0
const UNITS := {
	"ojo": ["Ojo", "Vigía de largo alcance", "58dbe3", 259.0, 0.68, 11.0, "bolt", 1],
	"sapo": ["Sapo", "Frena alrededor del impacto", "98d777", 193.0, 1.45, 10.0, "tar", 1],
	"alacran": ["Alacrán", "Remata enemigos cerca", "ffcc91", 116.0, 0.62, 18.0, "claw", 1],
	"horno": ["Horno", "Quema a varios a la vez", "ff784f", 205.0, 1.45, 24.0, "fire", 2],
	"trueno": ["Trueno", "Descarga en cadena", "cba5fc", 259.0, 0.92, 23.0, "chain", 2],
	"manta": ["Manta", "Barrido amplio + aturdimiento", "f9be70", 230.0, 1.38, 21.0, "sweep", 2],
	"tomo": ["Tomo de Brasa", "Hechizo: tres pulsos de fuego", "fb8955", 142.0, 1.25, 30.0, "spell", 2],
}
const UNIT_HP := {"alacran":172.0,"sapo":99.0,"ojo":81.0,"horno":152.0,"trueno":116.0,"manta":105.0}
const STUDIES := {
	"garra": ["Garra", "Daño del cursor +32 %", [2,4,7], ""],
	"anillo": ["Anillo", "Radio del cursor +12 px", [2,4,6], ""],
	"umbral": ["Umbral", "Vida de la Puerta +18", [2,4,7], ""],
	"pulsar": ["Pulsar", "Daño de bestias +22 %", [3,5,8], "garra"],
	"eco": ["Eco", "Recarga de bestias −12 %", [3,5,8], "anillo"],
	"brasa": ["Brasa", "La Garra prende al blanco", [5], "pulsar"],
	"caparazon": ["Caparazón", "Alacrán: 55 de vida y más aguante", [4], "umbral"],
	"faro": ["Faro de Latón", "Ojo: alcance +22 %", [4], "anillo"],
	"brasero": ["Brasero", "Horno: la quemadura dura más", [5], "pulsar"],
}
const VOWS := [["Primeras bajas", 8],["Defensa de hierro", 30],["Fosa insomne", 85]]
const PACKS := {1:8, 2:19}
const MOBILITY := {
	"alacran": [135.0,265.0], "manta": [160.0,272.0], "trueno": [168.0,282.0],
	"sapo": [42.0,165.0], "horno": [73.0,213.0], "ojo": [0.0,0.0],
}
const RUN_AUGMENTS := {
	"garra": ["Garra del Umbral", "Solo este intento: daño del cursor +25 %"],
	"pulso": ["Pulso de la Fosa", "Solo este intento: toda bestia dispara antes"],
	"reparar": ["Rito de la Piedra", "Repara 28 de vida ahora y aumenta el máximo en 12"],
}

var write_file: String
var save_error := false
var coin := 0
var mastery := 0
var tier := 1
var stock := {"1":1,"2":0}
var col := {}
var studies := {}
var claimed := 0
var kills_total := 0
var attempts := 0
var best := 0.0
var rng := RandomNumberGenerator.new()
var fixed_seed := -1

var status := "idle" # idle | going | result
var tree_open := false
var paused := false
var time := 0.0
var units_fallen := 0
var hp := 0.0
var hp_max := 0.0
var kills := 0
var coins_earned := 0
var mastery_earned := 0
var gain_coin := 0
var gain_mastery := 0
var next_spawn := 0.0
var boss_started := false
var boss_down := false
var upgrade_run := ""
var upgrade_chosen := false
var opener := 0
var enemies := []
var troops := []
var events := []
var packs := []
var dropped := []
var spells := []
var run_coin_bank := 0
var cursor_recharge := 0.0

func _init(path: String = "", seed_value: int = -1) -> void:
	write_file = path
	fixed_seed = seed_value
	if fixed_seed < 0:
		rng.randomize()
	else:
		rng.seed = fixed_seed
	_load()
	hp_max = 72.0 + 18.0 * rank("umbral")
	hp = hp_max

func _load() -> void:
	if write_file == "" or not FileAccess.file_exists(write_file):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(write_file)) != OK or not parser.data is Dictionary:
		save_error = true
		write_file = ""
		return
	var d: Dictionary = parser.data
	if d.get("v") != 1:
		save_error = true
		write_file = ""
		return
	coin = _count(d,"coin")
	mastery = _count(d,"mastery")
	kills_total = _count(d,"kills")
	claimed = mini(_count(d,"claimed"),VOWS.size())
	attempts = _count(d,"attempts")
	best = float(d.get("best",0)) if d.get("best",0) is float else 0.0
	tier = clampi(_count(d,"tier"),1,2)
	if d.get("stock") is Dictionary:
		for k in stock:
			stock[k] = mini(_count(d.stock,k),12)
	if d.get("col") is Dictionary:
		for k in UNITS:
			var n := _count(d.col,k)
			if n > 0:
				col[k] = n
	if d.get("studies") is Dictionary:
		for k in STUDIES:
			studies[k] = mini(_count(d.studies,k), STUDIES[k][2].size())

func _count(d: Dictionary, k: String) -> int:
	var n: Variant = d.get(k,0)
	return clampi(int(n),0,100000000) if n is int or (n is float and is_finite(n)) else 0

func save() -> void:
	if write_file == "":
		return
	var tmp := write_file + ".tmp"
	var f := FileAccess.open(tmp,FileAccess.WRITE)
	if not f:
		save_error = true
		return
	f.store_string(JSON.stringify({"v":1,"coin":coin,"mastery":mastery,"tier":tier,"stock":stock,"col":col,
		"studies":studies,"best":best,"kills":kills_total,"claimed":claimed,"attempts":attempts}))
	f.flush()
	save_error = f.get_error() != OK
	f.close()
	if not save_error:
		save_error = DirAccess.rename_absolute(tmp,write_file) != OK

func rank(k: String) -> int:
	return int(studies.get(k,0))

func cost_of(k: String) -> int:
	if not STUDIES.has(k):
		return 0
	var costs: Array = STUDIES[k][2]
	return int(costs[rank(k)]) if rank(k) < costs.size() else 0

func learn(k: String) -> bool:
	if status == "going" or not STUDIES.has(k):
		return false
	var need: String = STUDIES[k][3]
	var cost := cost_of(k)
	if cost <= 0 or mastery < cost or (need != "" and rank(need) < 1):
		return false
	mastery -= cost
	studies[k] = rank(k)+1
	hp_max = 72.0 + 18.0 * rank("umbral")
	if status == "idle":
		hp = hp_max
	save()
	return true

func cursor_range() -> float:
	return 75.0 + float(rank("anillo"))*12.0

func damage_per_pulse() -> float:
	return 3.2 * (1.0+0.32*rank("garra")) * (1.25 if upgrade_run=="garra" else 1.0)

func buy(k: int) -> bool:
	if not PACKS.has(k) or k > tier or coin < int(PACKS[k]) or int(stock[str(k)])>=12:
		return false
	coin -= int(PACKS[k])
	stock[str(k)] += 1
	save()
	return true

func open_choose(k: int) -> bool:
	if status != "going" or k > tier or int(stock.get(str(k),0))<=_reserved(k):
		return false
	opener = k
	return true

func _reserved(k: int) -> int:
	return dropped.filter(func(p): return p.tier==k).size()

func pending_slots() -> int:
	var n: int = 0
	for p in dropped+packs:
		n+=2 if int(p.tier)==2 else 3
	return n

func can_plant(at: Vector2) -> bool:
	if opener < 1 or status != "going" or paused or not FIELD.grow(-75).has_point(at):
		return false
	if at.length() < 74.0 or troops.size()+pending_slots()+(2 if opener==2 else 3)>MAX_ALLIES:
		return false
	for u in troops + packs + dropped:
		if at.distance_to(u.pos) < 87.0:
			return false
	return true

func _draw_cards(k: int) -> Array:
	var pool: Array = ["ojo","sapo","alacran"] if k==1 else ["horno","trueno","manta","ojo"]
	var cards := []
	for i in (3 if k==1 else 2):
		var j := rng.randi_range(0,pool.size()-1)
		var unit: String = pool[j]
		cards.append({"unit":unit,"foil":rng.randf() < (0.25 if k==2 else 0.12)})
		pool.remove_at(j)
	if k==2:
		cards.append({"unit":"tomo","foil":rng.randf()<0.25})
	return cards

func plant(at: Vector2) -> bool:
	if not can_plant(at):
		return false
	dropped.append({"pos":at,"tier":opener})
	opener = 0
	emit_fx("summon",at,42.0,Color("d89b74"))
	return true

func break_pack_at(at: Vector2) -> bool:
	for i in dropped.size():
		if at.distance_to(dropped[i].pos) <= 43.0:
			_open_on_ground(dropped.pop_at(i))
			return true
	return false

func _open_on_ground(pk: Dictionary) -> void:
	var cards := _draw_cards(int(pk.tier))
	stock[str(pk.tier)] -= 1
	packs.append({"pos":pk.pos,"left":0.65,"cards":cards,"tier":pk.tier})
	events.append({"type":"reveal","cards":cards})
	emit_fx("open",pk.pos,70.0,Color("ffb44d"))
	for c in cards:
		var unit: String = c.unit
		col[unit] = int(col.get(unit,0))+1
	save()

func emit_fx(kind: String, p: Vector2, r: float, color: Color, target: Vector2 = Vector2.INF) -> void:
	events.append({"type":kind,"p":p,"r":r,"color":color,"target":target})

func begin() -> bool:
	if status=="going":
		return false
	if fixed_seed >= 0:
		rng.seed = fixed_seed
	status = "going"
	tree_open = false
	paused = false
	enemies.clear()
	troops.clear()
	packs.clear()
	dropped.clear()
	spells.clear()
	events.clear()
	opener = 0
	time = 0.0
	units_fallen = 0
	next_spawn = 0.4
	hp_max = 72.0 + 18.0*rank("umbral")
	hp = hp_max
	kills = 0
	gain_coin = 0
	gain_mastery = 0
	run_coin_bank = 0
	coins_earned = 0
	mastery_earned = 0
	boss_started = false
	boss_down = false
	upgrade_run = ""
	upgrade_chosen = false
	cursor_recharge = 0.0
	if attempts==0 and int(stock["1"])>0:
		dropped.append({"pos":Vector2(185,65),"tier":1})
	return true

func _spawn() -> void:
	var age := time
	var angle := rng.randf()*TAU
	var r := rng.randf_range(250.0,330.0)+minf(age*6.4,650)
	var pt := Vector2.from_angle(angle)*r
	pt = pt.clamp(FIELD.position+Vector2(45,45),FIELD.end-Vector2(45,45))
	var big := boss_started and not boss_down and not enemies.any(func(e): return e.boss)
	var draw := rng.randf() if age>17.0 else 0.99
	var armored := draw < 0.25
	var ranged := age>28.0 and draw>=0.25 and draw<0.44
	var life := (258.0 + maxf(0.0,age-60)*2.1) if big else (28.0+age*0.68 if armored else 12.0+age*0.38)
	var pace := 44.0 if big else (65.0 if ranged else 76.0)+minf(32.0,age*0.65)+rng.randf_range(-6,6)
	enemies.append({"pos":pt,"hp":life,"max":life,"spd":pace,"boss":big,"armored":armored,"ranged":ranged,
		"attack":0.0,"slow":0.0,"burn":0.0,"flash":0.0,"vel":Vector2.ZERO})
	if big:
		emit_fx("boss",pt,144.0,Color("ff5548"))

func _hurt(e: Dictionary, dmg: float) -> void:
	if e.hp <= 0:
		return
	e.hp -= dmg
	e.flash = 0.095
	if e.hp <= 0:
		kills += 1
		run_coin_bank += 3 if e.armored else 1
		if run_coin_bank >= 3:
			gain_coin += floori(run_coin_bank / 3.0)
			run_coin_bank %= 3
			_credit()
		emit_fx("kill",e.pos,26.0,Color("d99cea" if e.armored else "ff9675"))
		if e.boss:
			boss_down = true
			tier = 2
			gain_coin += 20
			gain_mastery += 4
			_credit()
			emit_fx("victory",e.pos,150.0,Color("ffd582"))

func _credit(persist: bool = true) -> void:
	# Los premios ganados en campo se pueden gastar en el mismo intento.
	coin += gain_coin
	mastery += gain_mastery
	coins_earned += gain_coin
	mastery_earned += gain_mastery
	gain_coin = 0
	gain_mastery = 0
	if persist:
		save()

func _turrets(dt: float) -> void:
	for u in troops:
		u.cd -= dt
		u.flash=maxf(0.0,u.flash-dt)
		var d: Array = UNITS[u.unit]
		var range_px: float = float(d[3])*(1.22 if u.unit=="ojo" and rank("faro")>0 else 1.0)
		var target := {}
		var dist := INF
		var motion: Array = MOBILITY[u.unit]
		var stride := float(motion[0])*dt
		var leash: float = motion[1]
		var seek_px := range_px + leash*0.68
		for e in enemies:
			if e.hp <= 0:
				continue
			var ds: float = e.pos.distance_squared_to(u.pos)
			if ds < dist and ds <= seek_px*seek_px and (leash<=0.0 or e.pos.distance_to(u.home)<=leash+range_px*0.68):
				dist = ds
				target = e
		if target.is_empty():
			if stride>0.0:
				u.pos=u.pos.move_toward(u.home,stride*0.78)
			continue
		var preferred:=range_px*(0.62 if u.unit in ["alacran","trueno","manta"] else 0.83)
		if stride>0.0 and dist>preferred*preferred:
			var dest: Vector2 = target.pos+target.pos.direction_to(u.pos)*preferred
			if dest.distance_to(u.home)>leash:
				dest=u.home+u.home.direction_to(dest)*leash
			u.pos=u.pos.move_toward(dest,stride).clamp(FIELD.position+Vector2(45,45),FIELD.end-Vector2(45,45))
			dist=u.pos.distance_squared_to(target.pos)
		if u.cd>0.0 or dist>range_px*range_px:
			continue
		u.cd = float(d[4]) * pow(0.88,rank("eco")) * (0.76 if upgrade_run=="pulso" else 1.0)
		var dmg: float = d[5] * (1.0 + 0.22 * rank("pulsar")) * (1.34 if u.foil else 1.0)
		var role: String = d[6]
		_hurt(target,dmg)
		emit_fx(role,u.pos,range_px,Color(d[2]),target.pos)
		if role in ["fire","tar","chain","sweep"]:
			var extra := 0
			for e in enemies:
				if e == target or e.hp <= 0 or e.pos.distance_to(target.pos) > (94.0 if role=="sweep" else 66.0):
					continue
				_hurt(e,dmg*0.55)
				if role=="fire":
					e.burn=maxf(e.burn,2.4 if rank("brasero")>0 else 1.5)
				if role in ["tar","sweep"]:
					e.slow=maxf(e.slow,1.1)
				if role=="chain":
					emit_fx(role,target.pos,range_px,Color(d[2]),e.pos)
				extra+=1
				if extra>=3:
					break
			if role=="tar":
				target.slow=maxf(target.slow,2.1)

func _cursor(dt: float, at: Vector2) -> void:
	cursor_recharge = maxf(0.0,cursor_recharge-dt)
	if at == Vector2.INF or cursor_recharge > 0.0:
		return
	cursor_recharge = 0.18
	var r := cursor_range()
	var hit := 0
	for e in enemies:
		if e.hp <= 0 or e.pos.distance_squared_to(at) > r*r:
			continue
		_hurt(e,damage_per_pulse())
		if rank("brasa") > 0:
			e.burn=maxf(e.burn,1.1)
		if hit % 4 == 0:
			emit_fx("cursor",at,r,Color("ffe7b0"),e.pos)
		hit+=1

func _placements(dt: float) -> void:
	for i in range(packs.size()-1,-1,-1):
		var pk: Dictionary = packs[i]
		pk.left -= dt
		if pk.left > 0.0:
			continue
		for j in 3:
			var p: Vector2 = pk.pos+Vector2.from_angle(float(j)*TAU/3.0-PI/2.0)*28.0
			var c: Dictionary = pk.cards[j]
			if c.unit=="tomo":
				spells.append({"pos":pk.pos,"pulse":3,"cd":0.0,"foil":c.foil})
				emit_fx("tome",pk.pos,142.0,Color("f48d4e"))
				continue
			var maximum: float = (float(UNIT_HP[c.unit]) + (55.0 if c.unit=="alacran" and rank("caparazon")>0 else 0.0)) * (1.34 if c.foil else 1.0)
			troops.append({"pos":p,"home":p,"unit":c.unit,"foil":c.foil,"hp":maximum,"max":maximum,"flash":0.0,"cd":0.2+0.1*j})
			emit_fx("summon",p,55.0,Color(UNITS[c.unit][2]))
		packs.remove_at(i)

func _tomes(dt:float)->void:
	for i in range(spells.size()-1,-1,-1):
		var tome:Dictionary=spells[i]
		var d:Array=UNITS["tomo"]
		tome.cd-=dt
		if tome.cd<=0.0:
			tome.cd=float(d[4])
			var power:=float(d[5])*(1.34 if tome.foil else 1.0)
			for e in enemies:
				if e.hp>0.0 and e.pos.distance_to(tome.pos)<float(d[3]):
					_hurt(e,power)
					e.burn=maxf(e.burn,1.4)
			emit_fx("tome",tome.pos,float(d[3]),Color("ff732f"))
			tome.pulse-=1
			if tome.pulse<=0:
				spells.remove_at(i)

func _end() -> void:
	if status != "going":
		return
	status = "result"
	opener = 0
	dropped.clear()
	packs.clear()
	# La primera defensa enseña ambas monedas, incluso si no aciertas o dejas el regalo sin abrir.
	if attempts==0 and time>=8.0:
		gain_coin+=6
		gain_mastery+=1
	attempts += 1
	best = maxf(best,time)
	kills_total += kills
	gain_coin += maxi(0,int(time/5.0)) + int(kills/7.0) + claimed*int(time/12.0)
	gain_mastery += maxi(0,int(time/9.0)) + int(kills/12.0)
	_credit(false)
	while claimed<VOWS.size() and kills_total>=int(VOWS[claimed][1]):
		coin+=5+3*claimed
		mastery+=1
		coins_earned+=5+3*claimed
		mastery_earned+=1
		claimed+=1
	save()

func pick_upgrade(k: String) -> bool:
	if status!="going" or paused or upgrade_chosen or time<18.0 or not RUN_AUGMENTS.has(k):
		return false
	upgrade_run = k
	upgrade_chosen = true
	if k=="reparar":
		hp_max+=12.0
		hp=minf(hp_max,hp+28.0)
	return true

func step(at: Vector2=Vector2.INF) -> void:
	if status!="going" or paused:
		return
	time += STEP
	if not boss_started and time>=FIRST_BOSS:
		boss_started=true
		_spawn()
	if time >= next_spawn:
		if enemies.size() < 225:
			_spawn()
			if time>26.0 and rng.randf()<0.46:
				_spawn()
		next_spawn = time + maxf(0.30,1.55-time*0.028)
	_placements(STEP)
	_cursor(STEP,at)
	_turrets(STEP)
	_tomes(STEP)
	for e in enemies:
		if e.hp<=0:
			continue
		e.flash=maxf(0.0,e.flash-STEP)
		if e.burn>0:
			e.burn-=STEP
			_hurt(e,STEP*6.0)
			if e.hp<=0:
				continue
		e.slow=maxf(0.0,e.slow-STEP)
		e.vel=-e.pos.normalized()
		# La turba normal se dirige a la Puerta; vigías, escudos y Guardián castigan
		# desplegar en su trayectoria. Se puede cerrar un frente, con coste.
		var intercept := {}
		if e.armored or e.boss:
			var reach := 81.0 if e.boss else 51.0
			for buddy in troops:
				if buddy.hp > 0.0 and e.pos.distance_squared_to(buddy.pos) < reach*reach:
					intercept=buddy
					break
		if not intercept.is_empty():
			e.attack-=STEP
			if e.attack<=0.0:
				e.attack=1.42 if e.boss else 1.75
				var damage := 34.0 if e.boss else 15.0
				intercept.hp-=damage*(0.78 if intercept.unit=="alacran" and rank("caparazon")>0 else 1.0)
				intercept.flash=0.16
				emit_fx("counter",e.pos,40.0,Color("f48d88"),intercept.pos)
			continue
		if e.pos.length()>(64.0 if e.boss else (122.0 if e.ranged else 41.0)):
			var swell := Vector2(-e.vel.y,e.vel.x)*sin(e.pos.x*0.018+e.pos.y*0.012+time)*0.20
			e.pos+=(e.vel+swell)*float(e.spd)*STEP*(0.43 if e.slow>0 else 1.0)
		else:
			e.attack-=STEP
			if e.attack<=0:
				e.attack=1.2 if e.boss else (2.1 if e.ranged else 1.6)
				hp-=9.5 if e.boss else (3.4 if e.armored else (1.55 if e.ranged else 2.45))
				if e.ranged: emit_fx("arrow",e.pos,12.0,Color("d4b8ff"),Vector2.ZERO)
				emit_fx("gate",Vector2.ZERO,62.0,Color("ff5246"))
	for i in range(troops.size()-1,-1,-1):
		if troops[i].hp<=0.0:
			units_fallen+=1
			emit_fx("fall",troops[i].pos,57.0,Color("b57783"))
			troops.remove_at(i)
	for i in range(enemies.size()-1,-1,-1):
		if enemies[i].hp<=0:
			enemies.remove_at(i)
	if hp<=0.0:
		hp=0.0
		_end()
