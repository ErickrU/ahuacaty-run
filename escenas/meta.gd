extends Area3D
# Meta del nivel: la portería con el letrero META. Cuando el jugador la cruza,
# llueve confeti, Ahuacaty celebra con saltitos mientras la cámara da una
# vuelta, y se avisa al nivel con dos señales: al cruzar (se para el reloj) y
# al terminar la animación (aparece el menú final con las estadísticas).

const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

signal nivel_completado
signal animacion_terminada

@export var duracion_animacion: float = 2.6

var terminado := false
var confeti: CPUParticles3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if terminado or not body.is_in_group("jugador"):
		return
	terminado = true
	Sfx.tocar("puerta", -6.0)
	nivel_completado.emit()
	await _celebrar(body)
	animacion_terminada.emit()


func _celebrar(jugador: Node3D) -> void:
	confeti = Efectos.confeti(get_parent(), global_position + Vector3(0, 5.5, 0), 90, true)
	Efectos.fuente(get_parent(), global_position + Vector3(0, 1.0, 0), Color(1.0, 0.9, 0.3), 30)
	# El jugador se queda en el sitio celebrando mientras la cámara lo rodea
	if jugador.has_method("celebrar"):
		jugador.celebrar(duracion_animacion)
	var pivote := jugador.get_node_or_null("PivoteCamara") as Node3D
	if pivote:
		var tween := create_tween().set_parallel(true)
		tween.tween_property(pivote, "rotation:y", pivote.rotation.y + TAU, duracion_animacion) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(pivote, "rotation:x", deg_to_rad(-18.0), duracion_animacion * 0.5)
	await get_tree().create_timer(duracion_animacion).timeout
