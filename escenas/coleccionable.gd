extends Area3D
# Coleccionable (nacho o corona). Gira y flota; al tocarlo suma puntos, hace
# "pop", suelta chispas, muestra un "+10" flotante y suena. Avisa al nivel
# (recoger_coleccionable) para que lleve la cuenta y lo recuerde en los
# checkpoints.
#
# nacho.tscn y corona.tscn usan este mismo script con distinto modelo, valor,
# tipo y sonido.

const Sfx := preload("res://escenas/sfx.gd")
const Efectos := preload("res://escenas/efectos.gd")

enum Tipo { NACHO, CORONA }

@export var tipo: Tipo = Tipo.NACHO
@export var valor: int = 10
@export var sonido: String = "nacho"
@export var color_chispas: Color = Color(1.0, 0.85, 0.3)
@export var velocidad_giro: float = 1.6     # vueltas por segundo (en radianes/s · TAU)
@export var amplitud_flote: float = 0.18

@onready var modelo: Node3D = $Modelo

var recogido := false
var tiempo := randf() * TAU
var altura_base := 0.0


func _ready() -> void:
	add_to_group("coleccionables")
	altura_base = modelo.position.y
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if recogido:
		return
	tiempo += delta
	modelo.rotation.y += velocidad_giro * delta
	modelo.position.y = altura_base + sin(tiempo * 2.2) * amplitud_flote


func _on_body_entered(body: Node3D) -> void:
	if recogido or not body.is_in_group("jugador"):
		return
	recogido = true
	set_deferred("monitoring", false)
	var nivel := get_tree().current_scene
	if nivel and nivel.has_method("recoger_coleccionable"):
		nivel.recoger_coleccionable(self)
	elif nivel and nivel.has_method("add_score"):
		nivel.add_score(valor)
	Sfx.tocar(sonido, -6.0 if tipo == Tipo.NACHO else -3.0)
	_efecto()


func _efecto() -> void:
	var nivel := get_parent()
	var centro := modelo.global_position
	Efectos.texto_flotante(nivel, centro + Vector3(0, 0.6, 0), "+%d" % valor,
		Color(1.0, 0.92, 0.35) if tipo == Tipo.NACHO else Color(1.0, 0.75, 0.2), 96 if tipo == Tipo.NACHO else 128)
	Efectos.chispas(nivel, centro, color_chispas, 14 if tipo == Tipo.NACHO else 28, 4.0 if tipo == Tipo.NACHO else 6.0)
	# Crece, gira rápido y desaparece; al terminar se borra el nodo
	var tween := create_tween().set_parallel(true)
	tween.tween_property(modelo, "scale", modelo.scale * 1.8, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(modelo, "rotation:y", modelo.rotation.y + TAU, 0.25)
	tween.tween_property(modelo, "position:y", modelo.position.y + 0.8, 0.25)
	tween.chain().tween_property(modelo, "scale", Vector3.ZERO, 0.1)
	tween.chain().tween_callback(queue_free)
