extends RefCounted
## Modo independiente. La campaña nunca se pasa por aquí: cada incursión crea su propio Sim.
## Los únicos datos duraderos son el álbum, sus dos puestos y el mejor sello del personaje.

const Sim = preload("res://scripts/sim.gd")
const CARDS := {
	"alacran": ["Alacrán", "Agarra y bloquea", "GUARDIÁN", "e99f57"],
	"ojo": ["Ojo de Latón", "Dispara a distancia", "VIGÍA", "53d4c2"],
	"sapo": ["Sapo de Brea", "Frena con brea", "CONTROL", "9ecd6a"],
	"manta": ["Manta", "Barre la multitud", "ASALTO", "b19aeb"],
	"horno": ["Horno", "Agrupa y quema", "INFERNAL", "ff7044"],
	"trueno": ["Trueno", "Caza a los tiradores", "TEMPESTAD", "74b3fc"],
}
const THRESHOLDS := [1, 2, 4, 7, 11]
const LEVELS := [1.0, 1.20, 1.45, 1.75, 2.1]
const LAST_SEAL := 3

var file: String
var save_error := false
var rng := RandomNumberGenerator.new()
var copies := {}
var team := []
var seals := 0
var runs := 0
var packs := 1
var pack := []
var stage := "pack" # pack → reveal → roster → battle → result
var seal := 1
var won := false
var reward := 0
var fight
var elapsed := 0.0
var focus := Vector2.INF

func _init(path: String = "", seed_value: int = -1) -> void:
	file = path
	if seed_value == -1:
		rng.randomize()
	else:
		rng.seed = seed_value
	if file == "" or not FileAccess.file_exists(file):
		return
	var f := FileAccess.open(file, FileAccess.READ)
	var parser := JSON.new()
	var d: Variant = parser.data if f and parser.parse(f.get_as_text()) == OK else null
	# No sustituir un archivo ilegible o de una futura versión por el estado inicial.
	if not (d is Dictionary and d.get("v") == 1 and d.get("cartas") is Dictionary and d.get("equipo") is Array):
		save_error = true
		file = ""
		return
	for k in CARDS:
		var n: Variant = d.cartas.get(k, 0)
		if (n is float or n is int) and n > 0:
			copies[k] = mini(int(n), THRESHOLDS.back())
	for k in d.equipo:
		if k is String and copies.has(k) and team.size() < 2 and not team.has(k):
			team.append(k)
	seals = clampi(int(str(d.get("sellos", 0))), 0, LAST_SEAL)
	runs = maxi(0, int(str(d.get("partidas", 0))))
	packs = clampi(int(str(d.get("sobres", 0))), 0, 2)
	if copies.size() < 3:
		packs = maxi(packs, 1)
	seal = max_seal()
	stage = "pack" if packs else "roster"

func _save() -> void:
	if file == "":
		return
	var tmp := file + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if not f:
		save_error = true
		return
	f.store_string(JSON.stringify({"v":1, "cartas":copies, "equipo":team, "sobres":packs, "partidas":runs, "sellos":seals}))
	f.flush()
	save_error = f.get_error() != OK
	f.close()
	if not save_error:
		save_error = DirAccess.rename_absolute(tmp, file) != OK

func max_seal() -> int:
	return mini(seals + 1, LAST_SEAL)

func level(k: String) -> int:
	var lv := 0
	for n in THRESHOLDS:
		if count(k) >= n:
			lv += 1
	return lv

func count(k: String) -> int:
	return int(copies.get(k, 0))

func open_pack() -> bool:
	if stage != "pack" or packs <= 0:
		return false
	var pool := CARDS.keys()
	pack = []
	for i in 3:
		var fresh := pool.filter(func(key): return not copies.has(key))
		var useful := pool.filter(func(key): return level(key) < LEVELS.size())
		# La primera reserva siempre da a elegir; luego se garantiza un descubrimiento por sobre.
		var choices: Array = fresh if i == 0 and not fresh.is_empty() else useful if not useful.is_empty() else pool
		var k: String = choices[rng.randi_range(0, choices.size() - 1)]
		pool.erase(k)
		var prev := level(k)
		copies[k] = mini(count(k) + 1, THRESHOLDS.back())
		pack.append({"key":k, "prev":prev})
	packs -= 1
	stage = "reveal"
	_save()
	return true

func collect() -> void:
	if stage == "reveal":
		stage = "pack" if packs else "roster"

func choose(k: String) -> bool:
	if stage != "roster" or not copies.has(k):
		return false
	if team.has(k):
		team.erase(k)
	elif team.size() == 2:
		return false
	else:
		team.append(k)
	_save()
	return true

func bond() -> String:
	if team.has("ojo") and team.has("horno"):
		return "Cadena ígnea  ·  El Ojo encadena disparos entre enemigos ardiendo."
	if team.has("trueno") and team.has("ojo"):
		return "Cacería  ·  El Ojo marca la presa del Trueno."
	if team.has("sapo") and team.has("manta"):
		return "Vendaval  ·  La Manta tarda un 30 % menos en volver."
	if team.has("alacran") and team.has("sapo"):
		return "Bastión  ·  La Puerta gana 35 de vida."
	return ""

func start() -> bool:
	if stage != "roster" or packs != 0 or team.size() != 2 or seal < 1 or seal > max_seal():
		return false
	fight = Sim.new(rng.randi())
	fight.WAVES = Sim.load_json("res://data/pacto.json")
	fight.B.economy.merge_mult = LEVELS
	# Ritmo propio de este modo, sin modificar balance.json ni el Sim de la partida abierta.
	for st in fight.B.enemies.values():
		st.speed *= 1.95
	for w in fight.WAVES:
		w.hp_mult = 1.0 + 0.23 * (seal - 1)
		w.dmg_mult = 1.0 + 0.11 * (seal - 1)
	fight.B.spells.rayo.cd = 1.8
	fight.B.spells.brasa.delay = 0.78
	fight.B.spells.brasa.radius = 102
	if team.has("ojo") and team.has("horno"):
		fight.B.ojo.lane_reach = 2 # De flanco a flanco, para aprovechar el fuego del Horno.
	if team.has("sapo") and team.has("manta"):
		fight.B.manta.swoop_cd *= 0.7
	if team.has("alacran") and team.has("sapo"):
		fight.door_max += 35
	fight.door_hp = fight.door_max
	fight._invalidate()
	fight.events.clear()
	won = false
	reward = 0
	elapsed = 0.0
	stage = "battle"
	_start_wave()
	return true

func _start_wave() -> void:
	focus = Vector2.INF
	# Los aliados vuelven al empezar cada frente. La Puerta NO recupera sus puntos.
	var tizon: Dictionary = fight.named_creature()
	fight.creatures = [tizon]
	for i in 2:
		var k: String = team[i]
		var rear := k in ["sapo", "ojo", "manta"]
		var unit: Dictionary = fight._new_creature(k, {"x":390.0 if rear else 560.0, "lane":i * 2})
		unit.level = level(k)
		unit.max_hp = fight.calc_max_hp(unit)
		fight.creatures.append(unit)
	fight.start_wave()

func step() -> void:
	if stage != "battle":
		return
	elapsed += Sim.TICK
	if fight.phase == "prep":
		_start_wave()
	if fight.phase == "combat":
		_autocast()
		fight.step(Sim.TICK)
	if fight.phase == "defeat" or fight.phase == "victory":
		stage = "result"
		runs += 1
		won = fight.phase == "victory"
		if won:
			seals = maxi(seals, seal)
		reward = 2 if won else 1
		packs += reward
		_save()

func claim() -> void:
	if stage == "result":
		fight = null
		stage = "pack"
		seal = max_seal()

func _autocast() -> void:
	# Los clics pueden dirigir una descarga antes de que decida la IA.
	if fight.rayo_cd > 0.0 or fight.enemies.is_empty():
		return
	var first := {}
	var best := INF
	for e in fight.enemies:
		if e.dead or fight.epos(e).distance_to(fight.demon_pos()) > float(fight.B.spells.rayo.range):
			continue
		var prio: float = e.x
		if focus != Vector2.INF:
			prio = fight.epos(e).distance_to(focus)
		if prio < best:
			best = prio
			first = e
	if not first.is_empty() and fight.cast_rayo(fight.epos(first)):
		focus = Vector2.INF
