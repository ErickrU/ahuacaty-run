@tool
extends Node3D
# Ventilador: una turbina en el suelo que sopla hacia arriba. Mientras Ahuacaty
# esté dentro de la columna de aire sube flotando hasta la altura del
# ventilador; desde arriba puede dirigirse a la plataforma que quiera.
# Colócalo con la base sobre el suelo.
#
# En el Inspector: altura de la columna de aire, radio y velocidad_subida.

const Mallas := preload("res://escenas/mallas.gd")
const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")

@export var altura: float = 8.0:
	set(v):
		altura = maxf(v, 1.0)
		_construir()
@export var radio: float = 1.7:
	set(v):
		radio = maxf(v, 0.5)
		_construir()
@export var velocidad_subida: float = 7.5
@export var color: Color = Color(0.45, 0.75, 1.0):
	set(v):
		color = v
		_construir()

const ALTO_BASE := 0.6

@onready var zona: Area3D = $Zona
@onready var cuerpo: StaticBody3D = $Cuerpo

var _aspas: Node3D
var _aire: CPUParticles3D
var _dentro := false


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
	var gris := Plataforma.material_para(Color(0.5, 0.53, 0.62), Plataforma.Patron.LISO)
	var amarillo := Plataforma.material_para(Color(1.0, 0.85, 0.3), Plataforma.Patron.LISO)
	var base := MeshInstance3D.new()
	base.name = "Base"
	base.mesh = Mallas.cilindro_redondeado(radio, ALTO_BASE, 0.18)
	base.set_surface_override_material(0, gris)
	base.position.y = ALTO_BASE / 2.0
	cuerpo.add_child(base)
	var aro := MeshInstance3D.new()
	aro.name = "Aro"
	var toro := TorusMesh.new()
	toro.inner_radius = radio * 0.8
	toro.outer_radius = radio * 0.98
	toro.rings = 32
	toro.ring_segments = 10
	toro.material = amarillo
	aro.mesh = toro
	aro.position.y = ALTO_BASE
	cuerpo.add_child(aro)
	# Aspas (giran en _process)
	_aspas = Node3D.new()
	_aspas.name = "Aspas"
	_aspas.position.y = ALTO_BASE - 0.1
	cuerpo.add_child(_aspas)
	for i in 3:
		var aspa := MeshInstance3D.new()
		aspa.name = "Aspa%d" % i
		aspa.mesh = Mallas.caja_redondeada(Vector3(radio * 1.5, 0.08, radio * 0.42), 0.035)
		aspa.set_surface_override_material(0, Plataforma.material_para(color, Plataforma.Patron.LISO))
		aspa.rotation.y = TAU * i / 3.0
		aspa.rotation.x = 0.35
		_aspas.add_child(aspa)
	var cubo := MeshInstance3D.new()
	cubo.name = "Cubo"
	var esfera := SphereMesh.new()
	esfera.radius = radio * 0.2
	esfera.height = radio * 0.4
	esfera.material = amarillo
	cubo.mesh = esfera
	cubo.position.y = ALTO_BASE
	cuerpo.add_child(cubo)
	var forma := CollisionShape3D.new()
	forma.name = "Forma"
	var cil := CylinderShape3D.new()
	cil.radius = radio
	cil.height = ALTO_BASE
	forma.shape = cil
	forma.position.y = ALTO_BASE / 2.0
	cuerpo.add_child(forma)
	# Columna de aire
	var forma_zona := CollisionShape3D.new()
	forma_zona.name = "FormaZona"
	var cil_zona := CylinderShape3D.new()
	cil_zona.radius = radio
	cil_zona.height = altura
	forma_zona.shape = cil_zona
	forma_zona.position.y = ALTO_BASE + altura / 2.0
	zona.add_child(forma_zona)
	# Partículas de aire que suben
	_aire = CPUParticles3D.new()
	_aire.name = "Aire"
	_aire.amount = 40
	_aire.lifetime = altura / (velocidad_subida * 0.9)
	_aire.preprocess = _aire.lifetime
	_aire.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_aire.emission_ring_axis = Vector3.UP
	_aire.emission_ring_radius = radio * 0.85
	_aire.emission_ring_inner_radius = radio * 0.3
	_aire.emission_ring_height = 0.1
	_aire.direction = Vector3.UP
	_aire.spread = 4.0
	_aire.initial_velocity_min = velocidad_subida * 0.8
	_aire.initial_velocity_max = velocidad_subida * 1.0
	_aire.gravity = Vector3.ZERO
	_aire.scale_amount_min = 0.6
	_aire.scale_amount_max = 1.0
	var malla := SphereMesh.new()
	malla.radius = 0.09
	malla.height = 0.18
	malla.radial_segments = 8
	malla.rings = 4
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.55)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	malla.material = mat
	_aire.mesh = malla
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.0))
	curva.add_point(Vector2(0.2, 1.0))
	curva.add_point(Vector2(1.0, 0.0))
	_aire.scale_amount_curve = curva
	_aire.position.y = ALTO_BASE
	_aire.emitting = true
	cuerpo.add_child(_aire)


func _process(delta: float) -> void:
	if _aspas:
		_aspas.rotate_y(12.0 * delta)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var alguien := false
	for body in zona.get_overlapping_bodies():
		if body.is_in_group("jugador"):
			body.viento = velocidad_subida
			alguien = true
	_dentro = alguien


func _on_zona_body_entered(body: Node3D) -> void:
	if body.is_in_group("jugador"):
		Sfx.tocar("viento", -8.0)
