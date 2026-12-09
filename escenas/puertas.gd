extends Node3D
# Muro de puertas (como «Door Dash» de Fall Guys): una pared cruza el camino con
# varias puertas de colores. Solo algunas son de verdad (de cartón, se rompen
# al correr contra ellas); las demás son sólidas y te frenan. Cuáles son cuáles
# cambia en cada intento, así que hay que probar o fijarse en lo que pasa.
#
# En el Inspector:
#   puertas        cuántas puertas tiene el muro (a lo ancho, eje Z)
#   falsas         cuántas se rompen (las demás son sólidas)
#   ancho_puerta   ancho de cada puerta; alto, el alto total del muro
#   semilla        0 = al azar en cada intento; otro valor fija el reparto

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

@export var puertas: int = 5
@export var falsas: int = 2
@export var ancho_puerta: float = 2.2
@export var alto: float = 4.8
@export var alto_puerta: float = 3.0
@export var semilla: int = 0
@export var color_muro: Color = Color(0.96, 0.96, 0.98)
@export var colores: Array[Color] = [Color(1.0, 0.45, 0.7), Color(0.4, 0.75, 1.0), Color(1.0, 0.85, 0.3),
	Color(0.45, 0.9, 0.65), Color(0.7, 0.55, 1.0), Color(1.0, 0.6, 0.3)]

const PILAR := 0.7
const GROSOR := 0.6

var _falsas: Array[int] = []


func ancho_total() -> float:
	return puertas * ancho_puerta + (puertas + 1) * PILAR


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	if semilla != 0:
		rng.seed = semilla
	else:
		rng.randomize()
	var disponibles := range(puertas)
	for k in mini(falsas, puertas):
		_falsas.append(disponibles.pop_at(rng.randi_range(0, disponibles.size() - 1)))
	_construir()


func _construir() -> void:
	var blanco := Plataforma.material_para(color_muro, Plataforma.Patron.LISO)
	var muro := StaticBody3D.new()
	muro.name = "Muro"
	muro.collision_layer = 1
	muro.collision_mask = 0
	add_child(muro)
	var total := ancho_total()
	var z0 := -total / 2.0
	# Pilares
	for i in puertas + 1:
		var z := z0 + PILAR / 2.0 + i * (ancho_puerta + PILAR)
		_bloque(muro, Vector3(GROSOR, alto, PILAR), Vector3(0, alto / 2.0, z), blanco, 0.2)
	# Dintel por encima de las puertas
	_bloque(muro, Vector3(GROSOR, alto - alto_puerta, total), Vector3(0, alto_puerta + (alto - alto_puerta) / 2.0, 0), blanco, 0.2)
	# Remate rojo arriba
	var rojo := Plataforma.material_para(Color(0.96, 0.25, 0.34), Plataforma.Patron.LISO)
	var remate := MeshInstance3D.new()
	remate.mesh = Mallas.caja_redondeada(Vector3(GROSOR + 0.2, 0.45, total + 0.2), 0.18)
	remate.set_surface_override_material(0, rojo)
	remate.position = Vector3(0, alto + 0.1, 0)
	muro.add_child(remate)
	# Puertas
	for i in puertas:
		var z := z0 + PILAR + ancho_puerta / 2.0 + i * (ancho_puerta + PILAR)
		var color: Color = colores[i % colores.size()]
		var puerta := Node3D.new()
		puerta.name = "Puerta%d" % i
		puerta.position = Vector3(0, 0, z)
		add_child(puerta)
		var hoja := MeshInstance3D.new()
		hoja.name = "Hoja"
		hoja.mesh = Mallas.caja_redondeada(Vector3(0.22, alto_puerta - 0.1, ancho_puerta - 0.1), 0.08)
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.6
		hoja.set_surface_override_material(0, material)
		hoja.position.y = (alto_puerta - 0.1) / 2.0
		puerta.add_child(hoja)
		# Marco amarillo y pomo
		var marco := MeshInstance3D.new()
		marco.mesh = Mallas.caja_redondeada(Vector3(0.12, alto_puerta - 0.5, ancho_puerta - 0.6), 0.05)
		marco.set_surface_override_material(0, Plataforma.material_para(color.lightened(0.35), Plataforma.Patron.LISO))
		marco.position = Vector3(0.12, (alto_puerta - 0.1) / 2.0, 0)
		hoja.add_child(marco)
		var pomo := MeshInstance3D.new()
		var esfera := SphereMesh.new()
		esfera.radius = 0.1
		esfera.height = 0.2
		esfera.material = Plataforma.material_para(Color(1.0, 0.85, 0.3), Plataforma.Patron.LISO)
		pomo.mesh = esfera
		pomo.position = Vector3(0.2, 0.0, ancho_puerta * 0.3)
		hoja.add_child(pomo)
		var zona := Area3D.new()
		zona.name = "Zona"
		zona.collision_layer = 0
		zona.collision_mask = 2
		var forma := CollisionShape3D.new()
		var caja := BoxShape3D.new()
		caja.size = Vector3(0.9, alto_puerta - 0.1, ancho_puerta - 0.2)
		forma.shape = caja
		forma.position.y = alto_puerta / 2.0
		zona.add_child(forma)
		puerta.add_child(zona)
		if i in _falsas:
			zona.body_entered.connect(_romper.bind(puerta, hoja, material, color, zona))
		else:
			# Sólida: colisión propia y un empujoncito hacia atrás al chocar corriendo
			var solida := StaticBody3D.new()
			solida.name = "Solida"
			solida.collision_layer = 1
			solida.collision_mask = 0
			var forma_s := CollisionShape3D.new()
			var caja_s := BoxShape3D.new()
			caja_s.size = Vector3(0.22, alto_puerta - 0.1, ancho_puerta - 0.1)
			forma_s.shape = caja_s
			forma_s.position.y = (alto_puerta - 0.1) / 2.0
			solida.add_child(forma_s)
			puerta.add_child(solida)
			zona.body_entered.connect(_rebotar.bind(hoja))


func _bloque(padre: Node, tam: Vector3, pos: Vector3, material: Material, radio: float) -> void:
	var malla := MeshInstance3D.new()
	malla.mesh = Mallas.caja_redondeada(tam, radio)
	malla.set_surface_override_material(0, material)
	malla.position = pos
	padre.add_child(malla)
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = tam
	forma.shape = caja
	forma.position = pos
	padre.add_child(forma)


# Puerta falsa: se rompe hacia donde iba el jugador y desaparece
func _romper(body: Node3D, puerta: Node3D, hoja: MeshInstance3D, material: StandardMaterial3D, color: Color, zona: Area3D) -> void:
	if not body.is_in_group("jugador"):
		return
	zona.set_deferred("monitoring", false)
	var hacia := signf(body.velocity.x) if absf(body.velocity.x) > 0.3 else 1.0
	Sfx.tocar("puerta_rota", -4.0)
	Efectos.chispas(get_parent(), puerta.global_position + Vector3(0, alto_puerta * 0.6, 0), color, 16, 5.0, 1.2)
	Efectos.polvo(get_parent(), puerta.global_position + Vector3(hacia * 0.8, 0.1, 0), 10, Color(1, 1, 1, 0.8))
	body.sacudir_camara(0.12, 0.25)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA # solo ahora, para desvanecerla
	var tween := create_tween().set_parallel(true)
	tween.tween_property(puerta, "rotation:z", -hacia * deg_to_rad(84.0), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.3).set_delay(0.5)
	tween.chain().tween_callback(hoja.hide)


# Puerta sólida: si llega corriendo, pequeño rebote y sonido de golpe
func _rebotar(body: Node3D, hoja: MeshInstance3D) -> void:
	if not body.is_in_group("jugador") or not body.has_method("empujar"):
		return
	var v: Vector3 = body.velocity
	if absf(v.x) < 2.5:
		return
	body.empujar(Vector3(-signf(v.x) * 5.0, 3.5, 0), 0.25, "golpe")
	var tween := create_tween()
	tween.tween_property(hoja, "scale", Vector3(1.0, 0.94, 1.06), 0.08)
	tween.tween_property(hoja, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
