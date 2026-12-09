@tool
extends Node3D
# Bumper: una píldora inflable que rebota a Ahuacaty con fuerza en cuanto lo
# toca, como los topes de un pinball. No mata, pero en un campo de bumpers es
# fácil salir despedido hacia la baba. Colócalo con la base sobre el suelo.
#
# En el Inspector: radio, alto, fuerza del rebote y color.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

@export var radio: float = 1.0:
	set(v):
		radio = maxf(v, 0.3)
		_construir()
@export var alto: float = 2.3:
	set(v):
		alto = maxf(v, 0.5)
		_construir()
@export var fuerza: float = 14.0
@export var fuerza_vertical: float = 6.0
@export var color: Color = Color(1.0, 0.4, 0.5):
	set(v):
		color = v
		_construir()

@onready var zona: Area3D = $Zona
@onready var cuerpo: StaticBody3D = $Cuerpo

var _pildora: MeshInstance3D
var _material: StandardMaterial3D
var _tween: Tween


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	zona.body_entered.connect(_on_zona_body_entered)


func _construir() -> void:
	if not is_inside_tree() or zona == null or cuerpo == null:
		return
	for hijo in zona.get_children() + cuerpo.get_children():
		hijo.queue_free()
	_material = StandardMaterial3D.new()
	_material.albedo_color = color
	_material.roughness = 0.55
	_material.emission_enabled = true
	_material.emission = color
	_material.emission_energy_multiplier = 0.0
	_pildora = MeshInstance3D.new()
	_pildora.name = "Pildora"
	_pildora.mesh = Mallas.cilindro_redondeado(radio, alto, radio * 0.75)
	_pildora.set_surface_override_material(0, _material)
	_pildora.position.y = alto / 2.0
	cuerpo.add_child(_pildora)
	var banda := MeshInstance3D.new()
	banda.name = "Banda"
	banda.mesh = Mallas.cilindro_redondeado(radio * 1.04, 0.4, 0.17)
	banda.set_surface_override_material(0, Plataforma.material_para(Color(1.0, 0.85, 0.3), Plataforma.Patron.LISO))
	banda.position.y = alto * 0.5
	_pildora.add_child(banda)
	banda.position = Vector3(0, 0, 0)
	var estrella := MeshInstance3D.new()
	estrella.name = "Estrella"
	estrella.mesh = Mallas.extrusion(Mallas.contorno_estrella(radio * 0.42, radio * 0.19), 0.1, 0.03, 3, "estrella_bumper|%.2f" % radio)
	estrella.set_surface_override_material(0, Plataforma.material_para(Color(0.97, 0.97, 0.99), Plataforma.Patron.LISO))
	estrella.position = Vector3(0, alto * 0.3, radio + 0.02)
	cuerpo.add_child(estrella)
	var forma := CollisionShape3D.new()
	forma.name = "Forma"
	var cil := CylinderShape3D.new()
	cil.radius = radio
	cil.height = alto
	forma.shape = cil
	forma.position.y = alto / 2.0
	cuerpo.add_child(forma)
	var forma_zona := CollisionShape3D.new()
	forma_zona.name = "FormaZona"
	var cil_zona := CylinderShape3D.new()
	cil_zona.radius = radio + 0.4
	cil_zona.height = alto + 0.6
	forma_zona.shape = cil_zona
	forma_zona.position.y = alto / 2.0
	zona.add_child(forma_zona)


func _on_zona_body_entered(body: Node3D) -> void:
	if not body.is_in_group("jugador") or not body.has_method("empujar"):
		return
	var dir := body.global_position - global_position
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = -body.global_transform.basis.z
	body.empujar(dir.normalized() * fuerza + Vector3.UP * fuerza_vertical, 0.35, "bumper")
	Efectos.chispas(get_parent(), body.global_position + Vector3(0, 1.0, 0), color.lightened(0.3), 10, 3.0, 0.8)
	# Se aplasta, brilla y vuelve
	if _tween:
		_tween.kill()
	_pildora.scale = Vector3(1.25, 0.78, 1.25)
	_material.emission_energy_multiplier = 1.4
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_pildora, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_material, "emission_energy_multiplier", 0.0, 0.4)
