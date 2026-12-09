@tool
extends Node3D
# Carámbano: un pincho de hielo que cuelga de un arco sobre el camino. Cuando
# el jugador pasa por debajo (zona de aviso), tiembla un instante y cae. Si le
# da, cuenta como muerte; si no, se hace añicos en el suelo y al rato vuelve a
# crecer. Colócalo con la base del arco sobre el suelo; el camino pasa debajo.
#
# En el Inspector: altura del arco, ancho (lo que abarca a lo ancho del camino),
# retardo del aviso y segundos hasta que vuelve a crecer.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

@export var altura: float = 6.0:
	set(v):
		altura = maxf(v, 3.0)
		_construir()
@export var ancho: float = 6.0:
	set(v):
		ancho = maxf(v, 2.0)
		_construir()
@export var retardo: float = 0.35
@export var velocidad_caida: float = 22.0
@export var reaparece: float = 3.5

const LARGO_PINCHO := 2.2

@onready var zona: Area3D = $Zona

var _pincho: Node3D
var _material: StandardMaterial3D
var _golpe: Area3D
var _cayendo := false
var _activo := false
var _y_suelo := 0.0


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	zona.body_entered.connect(_on_zona_body_entered)
	_golpe.body_entered.connect(_on_golpe_body_entered)


func _construir() -> void:
	if not is_inside_tree() or zona == null:
		return
	for hijo in get_children():
		if hijo != zona:
			hijo.queue_free()
	for hijo in zona.get_children():
		hijo.queue_free()
	var hielo := Plataforma.material_hielo()
	var blanco := Plataforma.material_para(Color(0.95, 0.97, 1.0), Plataforma.Patron.LISO)
	# Arco: dos postes y un travesaño, sin colisión (se puede pasar por los lados)
	var arco := Node3D.new()
	arco.name = "Arco"
	add_child(arco)
	for lado in [-1.0, 1.0]:
		var poste := MeshInstance3D.new()
		poste.mesh = Mallas.cilindro_redondeado(0.3, altura, 0.25)
		poste.set_surface_override_material(0, blanco)
		poste.position = Vector3(0, altura / 2.0, lado * (ancho / 2.0 + 0.3))
		arco.add_child(poste)
		var nieve := MeshInstance3D.new()
		var esfera := SphereMesh.new()
		esfera.radius = 0.45
		esfera.height = 0.6
		esfera.material = blanco
		nieve.mesh = esfera
		nieve.position = Vector3(0, altura + 0.2, lado * (ancho / 2.0 + 0.3))
		arco.add_child(nieve)
	var viga := MeshInstance3D.new()
	viga.mesh = Mallas.caja_redondeada(Vector3(0.7, 0.6, ancho + 1.2), 0.25)
	viga.set_surface_override_material(0, hielo)
	viga.position = Vector3(0, altura, 0)
	arco.add_child(viga)
	# El carámbano
	_pincho = Node3D.new()
	_pincho.name = "Pincho"
	_pincho.position = Vector3(0, altura - 0.3, 0)
	add_child(_pincho)
	var cono := MeshInstance3D.new()
	cono.name = "Cono"
	cono.mesh = Mallas.cono_redondeado(0.45, LARGO_PINCHO, 0.06, 16)
	_material = Plataforma.material_hielo().duplicate() as StandardMaterial3D
	cono.set_surface_override_material(0, _material)
	cono.rotation.x = PI # punta hacia abajo
	cono.position.y = -LARGO_PINCHO / 2.0
	_pincho.add_child(cono)
	for k in 2:
		var mini := MeshInstance3D.new()
		mini.mesh = Mallas.cono_redondeado(0.2, 0.9, 0.04, 10)
		mini.set_surface_override_material(0, _material)
		mini.rotation.x = PI
		mini.position = Vector3(0, -0.45, (k * 2 - 1) * 0.55)
		_pincho.add_child(mini)
	_golpe = Area3D.new()
	_golpe.name = "Golpe"
	_golpe.collision_layer = 0
	_golpe.collision_mask = 2
	var forma_golpe := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(1.1, LARGO_PINCHO, 1.6)
	forma_golpe.shape = caja
	forma_golpe.position.y = -LARGO_PINCHO / 2.0
	_golpe.add_child(forma_golpe)
	_golpe.monitoring = false
	_pincho.add_child(_golpe)
	# Zona de aviso: a ras de suelo, debajo del carámbano y un poco antes
	var forma_zona := CollisionShape3D.new()
	var caja_zona := BoxShape3D.new()
	caja_zona.size = Vector3(4.5, 3.0, 2.2)
	forma_zona.shape = caja_zona
	forma_zona.position = Vector3(-0.8, 1.5, 0)
	zona.add_child(forma_zona)
	_y_suelo = 0.0


func _on_zona_body_entered(body: Node3D) -> void:
	if _activo or not body.is_in_group("jugador"):
		return
	_activo = true
	_caer()


func _caer() -> void:
	Sfx.tocar("hielo", -6.0)
	# Tiembla
	var temblor := create_tween()
	var pasos := int(retardo / 0.04)
	for i in pasos:
		temblor.tween_property(_pincho, "position:x", randf_range(-0.08, 0.08), 0.04)
	await temblor.finished
	_pincho.position.x = 0.0
	_cayendo = true
	_golpe.monitoring = true
	var distancia := (altura - 0.3) - _y_suelo
	var tiempo := distancia / velocidad_caida
	var caida := create_tween()
	caida.tween_property(_pincho, "position:y", _y_suelo + LARGO_PINCHO * 0.25, tiempo).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await caida.finished
	_romper()


func _romper() -> void:
	_cayendo = false
	_golpe.monitoring = false
	Sfx.tocar("fragil", -6.0, 1.4)
	Efectos.chispas(get_parent(), _pincho.global_position, Color(0.8, 0.93, 1.0), 18, 5.0, 1.1)
	_pincho.visible = false
	await get_tree().create_timer(reaparece).timeout
	# Vuelve a crecer desde la viga
	_pincho.position = Vector3(0, altura - 0.3, 0)
	_pincho.scale = Vector3(1.0, 0.05, 1.0)
	_pincho.visible = true
	var tween := create_tween()
	tween.tween_property(_pincho, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	_activo = false


func _on_golpe_body_entered(body: Node3D) -> void:
	if not _cayendo or not body.is_in_group("jugador"):
		return
	var nivel := get_tree().current_scene
	if nivel != null and nivel.has_method("perder"):
		nivel.perder("¡Hielazo!") # te cayó el pico de hielo encima
