@tool
extends Node3D
# Trampolín: una cama elástica redonda que lanza a Ahuacaty hacia arriba al
# pisarla (y le devuelve el doble salto). Sirve para subir a plataformas altas
# o para cruzar huecos grandes. Colócalo con la base sobre el suelo.
#
# En el Inspector: radio, impulso (velocidad vertical que da) y color.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

@export var radio: float = 1.4:
	set(v):
		radio = maxf(v, 0.4)
		_construir()
@export var impulso: float = 15.5
@export var color: Color = Color(1.0, 0.45, 0.7):
	set(v):
		color = v
		_construir()

const ALTO := 0.55

@onready var zona: Area3D = $Zona
@onready var cuerpo: StaticBody3D = $Cuerpo

var _base: MeshInstance3D
var _lona: MeshInstance3D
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
	_base = MeshInstance3D.new()
	_base.name = "Base"
	_base.mesh = Mallas.cilindro_redondeado(radio, ALTO, 0.2)
	_base.set_surface_override_material(0, Plataforma.material_para(color, Plataforma.Patron.LISO))
	_base.position.y = ALTO / 2.0
	cuerpo.add_child(_base)
	# Lona amarilla, un poco hundida, con un aro blanco
	_lona = MeshInstance3D.new()
	_lona.name = "Lona"
	_lona.mesh = Mallas.cilindro_redondeado(radio * 0.78, 0.16, 0.07)
	_lona.set_surface_override_material(0, Plataforma.material_para(Color(1.0, 0.85, 0.3), Plataforma.Patron.LISO))
	_lona.position.y = ALTO
	cuerpo.add_child(_lona)
	var aro := MeshInstance3D.new()
	aro.name = "Aro"
	var toro := TorusMesh.new()
	toro.inner_radius = radio * 0.78
	toro.outer_radius = radio * 0.92
	toro.rings = 32
	toro.ring_segments = 10
	toro.material = Plataforma.material_para(Color(0.97, 0.97, 0.99), Plataforma.Patron.LISO)
	aro.mesh = toro
	aro.position.y = ALTO
	cuerpo.add_child(aro)
	var forma := CollisionShape3D.new()
	forma.name = "Forma"
	var cil := CylinderShape3D.new()
	cil.radius = radio
	cil.height = ALTO + 0.1
	forma.shape = cil
	forma.position.y = (ALTO + 0.1) / 2.0
	cuerpo.add_child(forma)
	var forma_zona := CollisionShape3D.new()
	forma_zona.name = "FormaZona"
	var cil_zona := CylinderShape3D.new()
	cil_zona.radius = radio * 0.95
	cil_zona.height = 0.9
	forma_zona.shape = cil_zona
	forma_zona.position.y = ALTO + 0.45
	zona.add_child(forma_zona)


func _on_zona_body_entered(body: Node3D) -> void:
	if not body.is_in_group("jugador") or not body.has_method("lanzar"):
		return
	body.lanzar(impulso)
	Sfx.tocar("trampolin", -4.0)
	Efectos.onda(get_parent(), global_position + Vector3(0, ALTO + 0.05, 0), Color(1.0, 0.9, 0.5, 0.8))
	# La lona se hunde y rebota
	if _tween:
		_tween.kill()
	_lona.scale = Vector3(1.1, 0.35, 1.1)
	_base.scale = Vector3(1.08, 0.8, 1.08)
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_lona, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_base, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
