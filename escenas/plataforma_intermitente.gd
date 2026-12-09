@tool
extends StaticBody3D
# Plataforma intermitente: aparece y desaparece por ciclos. Antes de
# desaparecer parpadea medio segundo para avisar; mientras no está, no hay
# colisión (se cae). Varias con fases distintas forman un puente que hay que
# cruzar al ritmo.
#
# En el Inspector: tamano, color, periodo, fase y fraccion_visible (qué parte
# del ciclo está sólida).

const Plataforma := preload("res://escenas/plataforma.gd")
const Sfx := preload("res://escenas/sfx.gd")

@export var tamano: Vector3 = Vector3(3, 0.6, 3):
	set(v):
		tamano = v.max(Vector3(0.2, 0.1, 0.2))
		_construir()
@export var color: Color = Color(0.55, 0.9, 1.0):
	set(v):
		color = v
		_construir()
@export var periodo: float = 4.0
@export var fase: float = 0.0
@export var fraccion_visible: float = 0.6

const AVISO := 0.6

var _malla: MeshInstance3D
var _material: StandardMaterial3D
var _forma: CollisionShape3D
var _tiempo := 0.0
var _solida := true


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	_tiempo = fase


func _construir() -> void:
	if not is_inside_tree():
		return
	if _malla == null:
		_malla = MeshInstance3D.new()
		_malla.name = "Malla"
		add_child(_malla)
		_forma = CollisionShape3D.new()
		_forma.name = "Forma"
		add_child(_forma)
	_material = StandardMaterial3D.new()
	_material.albedo_color = color
	_material.roughness = 0.5
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.emission_enabled = true
	_material.emission = color
	_material.emission_energy_multiplier = 0.35
	_malla.mesh = Plataforma.malla_para(tamano, 0.22)
	_malla.set_surface_override_material(0, _material)
	var caja := BoxShape3D.new()
	caja.size = tamano
	_forma.shape = caja


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_tiempo += delta
	var t := fmod(_tiempo, periodo)
	var limite := periodo * fraccion_visible
	var solida := t < limite
	var avisando := solida and t > limite - AVISO
	if avisando:
		var parpadeo := 0.55 + 0.45 * sin(_tiempo * 28.0)
		_material.albedo_color.a = parpadeo
		_material.emission_energy_multiplier = 0.35 + 0.8 * parpadeo
	elif solida:
		_material.albedo_color.a = move_toward(_material.albedo_color.a, 1.0, 6.0 * delta)
		_material.emission_energy_multiplier = 0.35
	else:
		_material.albedo_color.a = move_toward(_material.albedo_color.a, 0.08, 6.0 * delta)
		_material.emission_energy_multiplier = 0.1
	if solida != _solida:
		_solida = solida
		collision_layer = 1 if solida else 0
		_malla.scale = Vector3(1.08, 1.08, 1.08) if solida else Vector3.ONE
		if solida:
			create_tween().tween_property(_malla, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Sfx.tocar("tic", -16.0, 1.3)
		else:
			Sfx.tocar("tic", -16.0, 0.8)
