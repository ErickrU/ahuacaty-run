@tool
extends StaticBody3D
# Plataforma frágil: en cuanto el jugador la pisa empieza a temblar y poco
# después se desmorona (cae y desaparece). Un rato más tarde vuelve a su sitio.
# Obliga a no quedarse quieto.
#
# En el Inspector:
#   tamano     ancho × grosor × profundidad
#   retardo    segundos entre pisarla y caer
#   reaparece  segundos hasta que vuelve

const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")
const Plataforma := preload("res://escenas/plataforma.gd")

@export var tamano: Vector3 = Vector3(3, 0.6, 3):
	set(v):
		tamano = v.max(Vector3(0.2, 0.1, 0.2))
		_construir()
@export var color: Color = Color(1.0, 0.62, 0.3):
	set(v):
		color = v
		_construir()
@export var retardo: float = 0.65
@export var reaparece: float = 2.6

@onready var zona: Area3D = $Zona

var _malla: MeshInstance3D
var _forma: CollisionShape3D
var _material: StandardMaterial3D
var _material_grietas: StandardMaterial3D
var _grietas: MeshInstance3D
var activada := false
var origen: Vector3


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	origen = position
	zona.body_entered.connect(_on_zona_body_entered)


func _construir() -> void:
	if not is_inside_tree() or zona == null:
		return
	if _malla == null:
		_malla = MeshInstance3D.new()
		_malla.name = "Malla"
		add_child(_malla)
		_grietas = MeshInstance3D.new()
		_grietas.name = "Grietas"
		_malla.add_child(_grietas)
		_forma = CollisionShape3D.new()
		_forma.name = "Forma"
		add_child(_forma)
		var forma_zona := CollisionShape3D.new()
		forma_zona.name = "FormaZona"
		zona.add_child(forma_zona)
	# Material propio: la transparencia se anima al caer
	_material = StandardMaterial3D.new()
	_material.albedo_color = color
	_material.roughness = 0.85
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_malla.mesh = Plataforma.malla_para(tamano, 0.22)
	_malla.set_surface_override_material(0, _material)
	# Rombo oscuro en el centro: aviso de que es frágil
	_material_grietas = StandardMaterial3D.new()
	_material_grietas.albedo_color = color.darkened(0.45)
	_material_grietas.roughness = 0.9
	_material_grietas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grietas.mesh = Plataforma.malla_para(Vector3(tamano.x * 0.5, tamano.y + 0.03, tamano.z * 0.5), 0.1)
	_grietas.set_surface_override_material(0, _material_grietas)
	_grietas.rotation.y = PI / 4.0
	var forma := BoxShape3D.new()
	forma.size = tamano
	_forma.shape = forma
	var zona_forma := BoxShape3D.new()
	zona_forma.size = Vector3(tamano.x, 0.6, tamano.z)
	(zona.get_node("FormaZona") as CollisionShape3D).shape = zona_forma
	zona.position.y = tamano.y / 2.0 + 0.3


func _on_zona_body_entered(body: Node3D) -> void:
	if activada or not body.is_in_group("jugador"):
		return
	activada = true
	_desmoronar()


func _desmoronar() -> void:
	Sfx.tocar("fragil", -8.0)
	# Tiembla
	var temblor := create_tween()
	var pasos := int(retardo / 0.05)
	for i in pasos:
		var fuerza := 0.04 + 0.08 * (float(i) / pasos)
		temblor.tween_property(self, "position", origen + Vector3(randf_range(-fuerza, fuerza), 0, randf_range(-fuerza, fuerza)), 0.05)
	await temblor.finished
	# Cae y se desvanece
	Efectos.polvo(get_parent(), global_position + Vector3(0, tamano.y / 2.0, 0), 12, Color(0.9, 0.7, 0.5, 0.9))
	collision_layer = 0
	var caida := create_tween().set_parallel(true)
	caida.tween_property(self, "position:y", origen.y - 3.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	caida.tween_property(self, "rotation:x", randf_range(-0.5, 0.5), 0.6)
	caida.tween_property(_material, "albedo_color:a", 0.0, 0.5).set_delay(0.1)
	caida.tween_property(_material_grietas, "albedo_color:a", 0.0, 0.5).set_delay(0.1)
	await caida.finished
	visible = false
	await get_tree().create_timer(reaparece).timeout
	# Vuelve a su sitio con un "pop"
	position = origen
	rotation = Vector3.ZERO
	_material.albedo_color.a = 1.0
	_material_grietas.albedo_color.a = 1.0
	visible = true
	collision_layer = 1
	scale = Vector3(0.1, 0.1, 0.1)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	activada = false
