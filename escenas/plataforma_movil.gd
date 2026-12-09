@tool
extends AnimatableBody3D
# Plataforma que va y viene entre su posición y posición + desplazamiento.
# El jugador se sube y viaja con ella (sync_to_physics está activado en la
# escena y el tween se mueve en el paso de física).
#
# En el Inspector:
#   tamano          ancho × grosor × profundidad
#   desplazamiento  hasta dónde se mueve, relativo a donde la colocas
#                   (p. ej. (8, 0, 0) = 8 unidades hacia +X; (0, 4, 0) = 4 hacia arriba)
#   duracion        segundos de ida (la vuelta tarda lo mismo)
#   espera          segundos que se detiene en cada extremo

const Plataforma := preload("res://escenas/plataforma.gd")

@export var tamano: Vector3 = Vector3(4, 0.6, 4):
	set(v):
		tamano = v.max(Vector3(0.2, 0.1, 0.2))
		_construir()
@export var color: Color = Color(0.4, 0.75, 1.0):
	set(v):
		color = v
		_construir()
@export var desplazamiento: Vector3 = Vector3(8, 0, 0)
@export var duracion: float = 2.6
@export var espera: float = 0.5

var origen: Vector3
var _malla: MeshInstance3D
var _forma: CollisionShape3D


func _ready() -> void:
	_construir()
	if Engine.is_editor_hint():
		return
	origen = position
	var tween := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "position", origen + desplazamiento, duracion) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(espera)
	tween.tween_property(self, "position", origen, duracion) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(espera)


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
		# Flechas amarillas en los bordes para que se note que se mueve
		var detalle := MeshInstance3D.new()
		detalle.name = "Detalle"
		_malla.add_child(detalle)
	_malla.mesh = Plataforma.malla_para(tamano, 0.22)
	_malla.set_surface_override_material(0, Plataforma.material_para(color, Plataforma.Patron.LISO))
	# Franja amarilla redondeada por el canto: se nota que es una pieza aparte, móvil
	var detalle := _malla.get_node("Detalle") as MeshInstance3D
	detalle.mesh = Plataforma.malla_para(Vector3(tamano.x + 0.14, tamano.y * 0.38, tamano.z + 0.14), 0.12)
	detalle.set_surface_override_material(0, Plataforma.material_para(Color(1.0, 0.85, 0.3), Plataforma.Patron.LISO))
	detalle.position.y = -tamano.y * 0.18
	var forma := BoxShape3D.new()
	forma.size = tamano
	_forma.shape = forma
